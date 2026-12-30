import Foundation

/// Settings for every timer, in one place (S49).
enum AlertSetting {
    static let sound = "alertSound"
    static let speech = "alertSpeech"
    static let haptics = "alertHaptics"
    static let warning = "alertWarning"
    static let flash = "restFlash"
    /// The next sprint starts when the rest ends, on the Watch.
    static let autoStart = "autoStartRounds"

    static let defaults: [String: Bool] = [sound: true, speech: true, haptics: true, warning: true, flash: false, autoStart: false]
}

struct TimerAlert: Equatable, Sendable {
    let date: Date
    let title: String
    let body: String
    var isRest = false
    /// "Still training?", with buttons to answer.
    var isQuestion = false
}

/// Tells the user that a timer changed. Tests and demo data use the silent one,
/// so a permission question never covers the screen.
@MainActor
protocol WorkoutAlerts {
    /// Replaces every alert that is waiting for a locked phone.
    func schedule(_ alerts: [TimerAlert], isMuted: Bool)
    /// Now, while FLEX is open. `spoken` is read aloud if the user wants that.
    func change(spoken: String, isMuted: Bool)
    /// A sprint or stretch starts.
    func go(isMuted: Bool)
    /// The next set is another activity, such as sprints after squats.
    func newActivity(_ name: String, isMuted: Bool)
    /// One of the three beeps before a change.
    func beep(isMuted: Bool)
    /// Waits until the alerts set last are with iOS, which may stop FLEX after that.
    func settled() async
}

extension WorkoutAlerts {
    func go(isMuted: Bool) { change(spoken: "Go", isMuted: isMuted) }
    func newActivity(_ name: String, isMuted: Bool) {}
    func settled() async {}
}

struct SilentAlerts: WorkoutAlerts {
    func schedule(_ alerts: [TimerAlert], isMuted: Bool) {}
    func change(spoken: String, isMuted: Bool) {}
    func beep(isMuted: Bool) {}
}
