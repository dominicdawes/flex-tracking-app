import FlexCore
import Foundation
import WatchKit

/// Taps on the wrist: one for each of the last three seconds, then a longer one
/// when a timer changes. The iPhone makes the sounds.
@MainActor
final class WatchAlerts: WorkoutAlerts {
    private let waiting = WaitingAlerts()
    private let staysAwake: () -> Bool

    /// `staysAwake` tells whether Apple's workout session keeps FLEX running. If
    /// it does not, notifications take over when the wrist goes down.
    init(staysAwake: @escaping () -> Bool) {
        self.staysAwake = staysAwake
    }

    private var isOn: Bool { UserDefaults.standard.bool(forKey: AlertSetting.haptics) }

    func schedule(_ alerts: [TimerAlert], isMuted: Bool) {
        waiting.replace(with: staysAwake() ? [] : alerts, isMuted: isMuted)
    }

    func change(spoken: String, isMuted: Bool) {
        if isOn { WKInterfaceDevice.current().play(.notification) }
    }

    func go(isMuted: Bool) {
        if isOn { WKInterfaceDevice.current().play(.start) }
    }

    /// Three rising taps, used for nothing else.
    func newActivity(_ name: String, isMuted: Bool) {
        guard isOn else { return }
        Task {
            for _ in 0..<3 {
                WKInterfaceDevice.current().play(.directionUp)
                try? await Task.sleep(for: .milliseconds(350))
            }
        }
    }

    func beep(isMuted: Bool) {
        if isOn { WKInterfaceDevice.current().play(.click) }
    }
}
