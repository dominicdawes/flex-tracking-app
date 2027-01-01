import Foundation

/// The rest after a set. It holds dates, so it is right after a lock, a
/// force-quit, midnight or a new time zone. With no length it counts up.
public struct RestTimer: Codable, Equatable, Sendable {
    /// The set that was just finished. Its log gets the rest that was taken.
    public let setId: UUID
    /// Moves later by the length of each pause.
    public private(set) var start: Date
    public private(set) var seconds: Int?
    public private(set) var pausedAt: Date?
    /// The break before another block. Kept here, so that looking at another
    /// exercise does not change it. Nil in timers from before 0.16.
    public let isBreak: Bool?

    public static let longest = 900
    /// The ruler that sets a limit moves by this many seconds.
    public static let step = 5
    /// A rest without a limit stops counting here. Past half an hour the user has
    /// left, and nothing else would ever stop the clock.
    public static let longestCount = 1_800

    public init(after setId: UUID, seconds: Int?, isBreak: Bool = false, at start: Date) {
        self.isBreak = isBreak
        self.setId = setId
        self.start = start
        self.seconds = seconds.map { min(max($0, 1), Self.longest) }
    }

    public var isPaused: Bool { pausedAt != nil }

    public func elapsed(at now: Date) -> TimeInterval {
        let passed = max(0, (pausedAt ?? now).timeIntervalSince(start))
        return seconds == nil ? min(passed, Double(Self.longestCount)) : passed
    }

    /// Seconds left, never below zero. Nil when counting up.
    public func remaining(at now: Date) -> TimeInterval? {
        seconds.map { max(0, Double($0) - elapsed(at: now)) }
    }

    /// When the alert is due. Nil while paused or counting up.
    public var end: Date? {
        isPaused ? nil : seconds.map { start.addingTimeInterval(Double($0)) }
    }

    public func isOver(at now: Date) -> Bool {
        remaining(at: now).map { $0 <= 0 } ?? false
    }

    public mutating func pause(at now: Date) {
        if pausedAt == nil { pausedAt = max(now, start) }
    }

    public mutating func resume(at now: Date) {
        guard let pausedAt else { return }
        start.addTimeInterval(max(0, now.timeIntervalSince(pausedAt)))
        self.pausedAt = nil
    }

    mutating func shift(by seconds: TimeInterval) {
        start += seconds
        pausedAt? += seconds
    }

    /// Where the ruler starts: at the limit there is, or at a round one that leaves
    /// at least 30 seconds, and never below 1:30.
    public func suggestedLimit(at now: Date) -> Int {
        let wanted = seconds.map { ($0 + Self.step / 2) / Self.step * Self.step } ?? max(90, (Int(elapsed(at: now)) + 59) / 30 * 30)
        return min(max(wanted, Self.step), Self.longest)
    }

    /// Sets or takes away the limit. One that has already passed ends the rest, and
    /// the time that was rested still counts.
    public mutating func limit(to limit: Int?, at now: Date) {
        let elapsed = Int(elapsed(at: now))
        seconds = limit.map { max(min(max($0, 1), Self.longest), elapsed) }
    }

    /// −15 s and +15 s. Taking away more than is left ends the rest.
    public mutating func add(_ change: Int, at now: Date) {
        guard let seconds else { return }
        let elapsed = Int(elapsed(at: now))
        self.seconds = min(max(seconds + change, elapsed), elapsed + Self.longest)
    }
}
