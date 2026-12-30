import Foundation

/// How long nobody has touched a running workout, and what FLEX does about it.
/// A forgotten one must not log a night of training.
public enum Quiet: Equatable, Sendable {
    case active
    /// Ask whether the user is still training.
    case ask
    /// Nobody answered. The workout ends at its last set.
    case forgotten

    public static let askAfter: TimeInterval = 900
    public static let endAfter: TimeInterval = 1_800
    /// With the question turned off, for long workouts. Not endless, so that one
    /// left on overnight still ends.
    public static let endAfterWhenMuted: TimeInterval = 10_800
    /// How long a clock without an end counts as training.
    static let longestClock: TimeInterval = 7_200
}

/// What the user can say to the question.
public enum QuietAnswer: String, CaseIterable, Sendable {
    case keep, end, mute

    public var title: String {
        switch self {
        case .keep: "Keep training"
        case .end: "End workout"
        case .mute: "Don't ask again"
        }
    }
}

extension LiveWorkout {
    /// Since when nothing has happened. A rest or timer with a set end counts as
    /// something until then. One that only the user can stop, such as a long run,
    /// counts for two hours. Nil while the workout is paused.
    public var quietSince: Date? {
        guard !isPaused else { return nil }
        var clockEnd: Date?
        if let run = state.run {
            let last = run.upcoming().last
            clockEnd = last?.phase == nil && last != nil ? last?.date : (last?.date ?? run.phaseStart) + Quiet.longestClock
        }
        if let effort = state.effort {
            clockEnd = effort.end ?? effort.start + Quiet.longestClock
        }
        return [session.start, state.lastTouch, lastDone?.completedAt, session.pauses.last?.end, state.rest?.end, clockEnd].compactMap(\.self).max()
    }

    public var isQuestionMuted: Bool { state.isQuestionMuted ?? false }

    /// When to ask. Nil when it is turned off.
    public var askDate: Date? { isQuestionMuted ? nil : quietSince?.addingTimeInterval(Quiet.askAfter) }

    /// When the workout counts as forgotten.
    public var forgottenDate: Date? {
        quietSince?.addingTimeInterval(isQuestionMuted ? Quiet.endAfterWhenMuted : Quiet.endAfter)
    }

    public func quiet(at now: Date) -> Quiet {
        if let forgottenDate, now >= forgottenDate { return .forgotten }
        if let askDate, now >= askDate { return .ask }
        return .active
    }

    /// The next moment to look again, always later than `now`.
    public func nextQuietCheck(after now: Date) -> Date? {
        [askDate, forgottenDate].compactMap(\.self).filter { $0 > now }.min()
    }

    /// The user did something.
    public mutating func touch(at now: Date) { state.lastTouch = now }

    public mutating func muteQuestion() { state.isQuestionMuted = true }

    /// A forgotten workout without a set has no end to go back to. It waits, paused
    /// since the last thing that happened, so its time stops and nothing is lost.
    public mutating func pauseForgotten() {
        if let since = quietSince { pause(at: since) }
    }
}
