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

    func beep(isMuted: Bool) {
        if isOn { WKInterfaceDevice.current().play(.click) }
    }
}
