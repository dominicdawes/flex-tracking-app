import AudioToolbox
import AVFoundation
import FlexCore
import UIKit
@preconcurrency import UserNotifications

/// Settings for every timer, in one place (S49).
enum AlertSetting {
    static let sound = "alertSound"
    static let speech = "alertSpeech"
    static let haptics = "alertHaptics"
    static let warning = "alertWarning"
    static let flash = "restFlash"

    static let defaults: [String: Bool] = [sound: true, speech: false, haptics: true, warning: true, flash: false]
}

struct TimerAlert: Equatable, Sendable {
    let date: Date
    let title: String
    let body: String
}

/// Tells the user that a timer changed. Tests and demo data use the silent one,
/// so a permission question never covers the screen.
@MainActor
protocol WorkoutAlerts {
    /// Replaces every alert that is waiting for a locked phone.
    func schedule(_ alerts: [TimerAlert], isMuted: Bool)
    /// Now, while FLEX is open. `spoken` is read aloud if the user wants that.
    func change(spoken: String, isMuted: Bool)
    func warn(isMuted: Bool)
}

struct SilentAlerts: WorkoutAlerts {
    func schedule(_ alerts: [TimerAlert], isMuted: Bool) {}
    func change(spoken: String, isMuted: Bool) {}
    func warn(isMuted: Bool) {}
}

@MainActor
final class SystemAlerts: WorkoutAlerts {
    private let voice = AVSpeechSynthesizer()
    private let haptics = UINotificationFeedbackGenerator()
    private var work: Task<Void, Never>?
    private nonisolated static let prefix = "timer-"

    private func isOn(_ key: String) -> Bool { UserDefaults.standard.bool(forKey: key) }

    func schedule(_ alerts: [TimerAlert], isMuted: Bool) {
        let earlier = work
        earlier?.cancel()
        work = Task {
            // One at a time, so an old alert is never left behind.
            await earlier?.value
            await Self.replace(with: Array(alerts.prefix(Self.most)), isMuted: isMuted)
        }
    }

    /// iOS keeps at most 64 waiting alerts.
    private nonisolated static let most = 60

    private nonisolated static func replace(with alerts: [TimerAlert], isMuted: Bool) async {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: (0..<most).map { "\(prefix)\($0)" })
        guard !alerts.isEmpty, (try? await center.requestAuthorization(options: [.alert, .sound])) == true else { return }
        for (index, alert) in alerts.enumerated() {
            let seconds = alert.date.timeIntervalSinceNow
            guard !Task.isCancelled else { return }
            guard seconds > 0.5 else { continue }
            let content = UNMutableNotificationContent()
            content.title = alert.title
            content.body = alert.body
            content.sound = isMuted ? nil : .default
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: seconds, repeats: false)
            try? await center.add(UNNotificationRequest(identifier: "\(prefix)\(index)", content: content, trigger: trigger))
        }
    }

    init() {
        // iOS then makes music quieter while FLEX speaks, and brings it back after.
        voice.usesApplicationAudioSession = false
    }

    func change(spoken: String, isMuted: Bool) {
        if !isMuted, isOn(AlertSetting.sound) { AudioServicesPlaySystemSound(1_025) }
        if isOn(AlertSetting.haptics) { haptics.notificationOccurred(.success) }
        if !isMuted, isOn(AlertSetting.speech) {
            voice.stopSpeaking(at: .immediate)
            voice.speak(AVSpeechUtterance(string: spoken))
        }
    }

    func warn(isMuted: Bool) {
        if !isMuted, isOn(AlertSetting.sound) { AudioServicesPlaySystemSound(1_103) }
        if isOn(AlertSetting.haptics) { haptics.notificationOccurred(.warning) }
    }
}
