import Foundation

/// "Ready", 3, 2, 1 on the Watch, right after a workout starts. The workout already
/// runs, so it goes on when the wrist drops.
public struct StartCount: Equatable, Sendable {
    public enum Step: Equatable, Sendable {
        case ready, number(Int)

        public var text: String {
            switch self {
            case .ready: "Ready"
            case .number(let number): "\(number)"
            }
        }
    }

    public static let numbers = 3
    /// "Ready" takes one second as well.
    public static let length = TimeInterval(numbers + 1)

    public let start: Date

    public init(at start: Date) { self.start = start }

    public var end: Date { start + Self.length }

    /// Nil when it is over. A clock that was set back shows "Ready" and never a 4.
    public func step(at now: Date) -> Step? {
        guard now < end else { return nil }
        let left = Int(end.timeIntervalSince(now).rounded(.up))
        return left > Self.numbers ? .ready : .number(left)
    }

    /// What is left of the ring, from 1 to 0. It is full during "Ready".
    public func part(at now: Date) -> Double {
        min(max(end.timeIntervalSince(now) / Double(Self.numbers), 0), 1)
    }

    /// Every moment that gets a tap on the wrist: 3, 2, 1 and the start.
    public func taps(after now: Date) -> [Date] {
        (1...Self.numbers + 1).map { start + Double($0) }.filter { $0 > now }
    }
}
