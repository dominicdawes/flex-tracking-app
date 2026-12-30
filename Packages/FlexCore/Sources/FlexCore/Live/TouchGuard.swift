import Foundation

/// Ignores touches on the Watch while watchOS covers the workout, such as with its
/// hint for the Action button. The tap that closes a hint must not finish a set.
public struct TouchGuard: Equatable, Sendable {
    /// After a workout starts, when the hint comes.
    public static let afterStart: TimeInterval = 2
    /// The first time, when it is sure to come.
    public static let afterFirstStart: TimeInterval = 4
    /// After FLEX is in front again, for the end of the same tap.
    public static let afterReturn: TimeInterval = 0.5

    private var isCovered = false
    public private(set) var end: Date?

    public init() {}

    public func blocks(at now: Date) -> Bool { isCovered || end.map { now < $0 } ?? false }

    /// Never makes a longer wait shorter.
    public mutating func hold(for seconds: TimeInterval, from now: Date) {
        end = max(end ?? .distantPast, now + seconds)
    }

    public mutating func cover() { isCovered = true }

    public mutating func uncover(at now: Date) {
        guard isCovered else { return }
        isCovered = false
        hold(for: Self.afterReturn, from: now)
    }
}
