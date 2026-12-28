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

    public static let longest = 900

    public init(after setId: UUID, seconds: Int?, at start: Date) {
        self.setId = setId
        self.start = start
        self.seconds = seconds.map { min(max($0, 1), Self.longest) }
    }

    public var isPaused: Bool { pausedAt != nil }

    public func elapsed(at now: Date) -> TimeInterval {
        max(0, (pausedAt ?? now).timeIntervalSince(start))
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

    /// −15 s and +15 s. Taking away more than is left ends the rest.
    public mutating func add(_ change: Int, at now: Date) {
        guard let seconds else { return }
        let elapsed = Int(elapsed(at: now))
        self.seconds = min(max(seconds + change, elapsed), elapsed + Self.longest)
    }
}
