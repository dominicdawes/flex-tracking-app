import AVFoundation
import FlexCore
import UIKit

/// Plays FLEX's own tones, even when the iPhone is on silent, and lets music
/// play on. iOS silences its system sounds on silent. Not on the main thread,
/// because starting audio can take a moment.
private actor TonePlayer {
    private var players: [Tone: AVAudioPlayer] = [:]

    func prepare() {
        try? AVAudioSession.sharedInstance().setCategory(.playback, options: .mixWithOthers)
        for tone in Tone.allCases where players[tone] == nil {
            players[tone] = try? AVAudioPlayer(data: tone.wav())
            players[tone]?.prepareToPlay()
        }
    }

    func play(_ tone: Tone) {
        if players.isEmpty { prepare() }
        // Again each time, because a phone call stops it.
        try? AVAudioSession.sharedInstance().setActive(true)
        players[tone]?.currentTime = 0
        players[tone]?.play()
    }
}

@MainActor
final class SystemAlerts: WorkoutAlerts {
    private let voice = AVSpeechSynthesizer()
    private let haptics = UINotificationFeedbackGenerator()
    private let tap = UIImpactFeedbackGenerator(style: .medium)
    private let tones = TonePlayer()
    private let waiting = WaitingAlerts()
    private let alarm = RestAlarm()

    private func isOn(_ key: String) -> Bool { UserDefaults.standard.bool(forKey: key) }

    /// FLEX is asleep or behind another app. The notification or alarm makes the sound then.
    private var isHidden: Bool { UIApplication.shared.applicationState == .background }

    /// The end of a rest rings as an alarm if the user wants that. Never both.
    func schedule(_ alerts: [TimerAlert], isMuted: Bool) {
        let rest = !isMuted && RestAlarm.isReady ? alerts.first(where: \.isRest) : nil
        waiting.replace(with: rest == nil ? alerts : alerts.filter { !$0.isRest }, isMuted: isMuted)
        alarm.replace(with: rest) { [waiting] in waiting.replace(with: alerts, isMuted: isMuted) }
    }

    func settled() async {
        await alarm.settled()
        await waiting.settled()
    }

    init() {
        // iOS then makes music quieter while FLEX speaks, and brings it back after.
        voice.usesApplicationAudioSession = false
        Task { [tones] in await tones.prepare() }
    }

    func change(spoken: String, isMuted: Bool) {
        guard !isHidden else { return }
        if !isMuted, isOn(AlertSetting.sound) { play(.ding) }
        if isOn(AlertSetting.haptics) { haptics.notificationOccurred(.success) }
        if !isMuted, isOn(AlertSetting.speech) {
            voice.stopSpeaking(at: .immediate)
            let words = AVSpeechUtterance(string: spoken)
            if isOn(AlertSetting.sound) { words.preUtteranceDelay = 0.5 } // after the ding
            voice.speak(words)
        }
    }

    private func play(_ tone: Tone) {
        Task { [tones] in await tones.play(tone) }
    }

    func beep(isMuted: Bool) {
        guard !isHidden else { return }
        if !isMuted, isOn(AlertSetting.sound) { play(.beep) }
        if isOn(AlertSetting.haptics) { tap.impactOccurred() }
    }
}
