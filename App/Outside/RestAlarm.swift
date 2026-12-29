import AlarmKit
import AppIntents
import FlexCore
import SwiftUI
import UIKit

/// Rings like an alarm when a rest ends, also on silent and in a Focus (S60).
/// Off until the user turns it on. Without permission, the notification stays.
@MainActor
final class RestAlarm {
    static let setting = "restAlarm"

    private struct Info: AlarmMetadata {}

    private var work: Task<Void, Never>?
    private var quiet: Task<Void, Never>?

    static var isReady: Bool {
        UserDefaults.standard.bool(forKey: setting) && AlarmManager.shared.authorizationState == .authorized
    }

    /// Asks iOS once. Returns whether alarms are allowed.
    static func askPermission() async -> Bool {
        (try? await AlarmManager.shared.requestAuthorization()) == .authorized
    }

    /// Only one rest runs at a time, so this takes the place of any alarm before
    /// it. Nil sets none. `failed` runs if iOS did not take the alarm.
    func replace(with alert: TimerAlert?, failed: @escaping @MainActor () -> Void) {
        let earlier = work
        // One that is ringing goes on until the user stops it or opens FLEX.
        let isOpen = UIApplication.shared.applicationState == .active
        work = Task {
            await earlier?.value
            Self.cancel(alsoRinging: isOpen)
            guard let alert, alert.date.timeIntervalSinceNow > 1 else { return }
            if await !Self.set(alert) { failed() }
        }
        quiet?.cancel()
        guard let alert else { return }
        // With FLEX open, its own beeps and ding are enough.
        quiet = Task {
            try? await Task.sleep(for: .seconds(max(0, alert.date.timeIntervalSinceNow - 1.5)))
            guard !Task.isCancelled, UIApplication.shared.applicationState == .active else { return }
            Self.cancel(alsoRinging: false)
        }
    }

    /// The user turned alarms off, maybe in the middle of a rest.
    static func turnOff() { cancel(alsoRinging: true) }

    func settled() async { await work?.value }

    private static func cancel(alsoRinging: Bool) {
        for alarm in (try? AlarmManager.shared.alarms) ?? [] {
            if alarm.state == .alerting {
                if alsoRinging { try? AlarmManager.shared.stop(id: alarm.id) }
            } else {
                try? AlarmManager.shared.cancel(id: alarm.id)
            }
        }
    }

    private static func set(_ alert: TimerAlert) async -> Bool {
        let title = LocalizedStringResource(stringLiteral: "\(alert.title). \(alert.body)")
        let shown: AlarmPresentation.Alert
        if #available(iOS 26.1, *) {
            shown = AlarmPresentation.Alert(title: title)
        } else {
            shown = AlarmPresentation.Alert(title: title, stopButton: AlarmButton(text: "Stop", textColor: .white, systemImageName: "stop.circle"))
        }
        let attributes = AlarmAttributes<Info>(presentation: AlarmPresentation(alert: shown), metadata: Info(), tintColor: Theme.accent)
        do {
            _ = try await AlarmManager.shared.schedule(
                id: UUID(), configuration: .alarm(schedule: .fixed(alert.date), attributes: attributes, stopIntent: nil, secondaryIntent: nil, sound: .default)
            )
            return true
        } catch {
            NSLog("FLEX alarm: not set, %@", String(describing: error))
            return false
        }
    }
}
