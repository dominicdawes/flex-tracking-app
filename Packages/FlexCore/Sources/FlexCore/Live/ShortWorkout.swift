import Foundation

/// What to do with a workout that ends right after it started, which is almost
/// always a mistake.
public enum ShortWorkout: Equatable, Sendable {
    /// Nothing was logged and hardly any time went by. It goes away without a question.
    case drop
    /// "Would you like to discard it?"
    case ask

    public static let dropBefore: TimeInterval = 15
    public static let askBefore: TimeInterval = 60
}

extension LiveWorkout {
    /// Nil for a normal workout. A logged set is never thrown away without a question.
    public func short(at now: Date) -> ShortWorkout? {
        let seconds = now.timeIntervalSince(session.start)
        // A clock that was set back says nothing about the workout.
        guard seconds >= 0, seconds < ShortWorkout.askBefore else { return nil }
        return seconds < ShortWorkout.dropBefore && progress.done == 0 ? .drop : .ask
    }

    /// "You started 40 seconds ago." For the question.
    public func shortText(at now: Date) -> String {
        let seconds = max(1, Int(now.timeIntervalSince(session.start))), done = progress.done
        let start = "You started \(seconds) \(seconds == 1 ? "second" : "seconds") ago"
        return done == 0 ? "\(start) and logged nothing." : "\(start) and logged \(done) \(done == 1 ? "set" : "sets")."
    }
}
