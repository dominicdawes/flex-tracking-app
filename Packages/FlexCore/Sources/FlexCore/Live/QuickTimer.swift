import Foundation

/// The interval timer on the Start tab. It belongs to no workout, and nothing is logged.
public struct QuickIntervals: Codable, Equatable, Sendable {
    public var work: Int
    public var rest: Int
    public var rounds: Int

    public static let workRange = 5...900, restRange = 0...900, roundRange = 1...50
    /// Time to put the phone down.
    public static let getReady = 5

    public init(work: Int = 30, rest: Int = 30, rounds: Int = 8) {
        self.work = min(max(work, Self.workRange.lowerBound), Self.workRange.upperBound)
        self.rest = min(max(rest, Self.restRange.lowerBound), Self.restRange.upperBound)
        self.rounds = min(max(rounds, Self.roundRange.lowerBound), Self.roundRange.upperBound)
    }

    public static let presets: [(name: String, timer: QuickIntervals)] = [
        ("Tabata", QuickIntervals(work: 20, rest: 10, rounds: 8)),
        ("30 / 30", QuickIntervals(work: 30, rest: 30, rounds: 10)),
        ("40 / 20", QuickIntervals(work: 40, rest: 20, rounds: 8)),
    ]

    /// Without the time to get ready. Nothing follows the last round.
    public var seconds: Int { rounds * work + (rounds - 1) * rest }

    public func run(at now: Date) -> IntervalRun {
        var phases = [RunPhase(kind: .startDelay, seconds: Self.getReady)]
        for round in 1...rounds {
            phases.append(RunPhase(kind: .work, seconds: work, round: round))
            if round < rounds, rest > 0 { phases.append(RunPhase(kind: .rest, seconds: rest)) }
        }
        return IntervalRun(blockId: UUID(), type: .hiit, phases: phases, at: now)
    }
}

/// The sprint timer on the Start tab: a stopwatch with a count-in, and the times
/// since it was opened. Nothing is logged.
public struct QuickSprints: Codable, Equatable, Sendable {
    public private(set) var clock: EffortTimer?
    /// Tenths of a second, the first sprint first.
    public private(set) var times: [Int] = []
    public private(set) var lastEnd: Date?

    public init() {}

    public var best: Int? { times.min() }

    public mutating func start(at now: Date) {
        guard clock == nil else { return }
        clock = EffortTimer(for: UUID(), seconds: nil, at: now)
    }

    /// Before "Go" it only cancels.
    public mutating func stop(at now: Date) {
        defer { clock = nil }
        guard let clock, clock.untilStart(at: now) == nil else { return }
        times.append(max(1, Int((clock.elapsed(at: now) * 10).rounded())))
        lastEnd = now
    }

    /// Whether "Go" has to be told now. Only once for each sprint.
    public mutating func isGo(at now: Date) -> Bool { clock?.events(at: now).isEmpty == false }

    public mutating func clear() { self = QuickSprints() }
}
