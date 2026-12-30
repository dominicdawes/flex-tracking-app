import Foundation

/// One phase of a running block. With no length it lasts until the user taps Done.
public struct RunPhase: Codable, Hashable, Sendable {
    public var kind: TimelinePhase.Kind
    public var seconds: Int?
    public var round: Int?
    /// The planned sets this phase finishes. EMOM finishes one of each exercise.
    public var targetIds: [UUID]

    public init(kind: TimelinePhase.Kind, seconds: Int?, round: Int? = nil, targetIds: [UUID] = []) {
        self.kind = kind
        self.seconds = seconds
        self.round = round
        self.targetIds = targetIds
    }
}

/// Runs an interval block: circuits, HIIT, Tabata, sprints, EMOM, AMRAP and
/// Hyrox. It holds dates, never ticks. Ask it what to show at any time, and call
/// `advance` to collect the phases that have ended, however long ago.
public struct IntervalRun: Codable, Equatable, Sendable {
    public struct Ended: Equatable, Sendable {
        public var phase: RunPhase
        public var date: Date
        public var seconds: Int
        /// Skipped work does not count as done.
        public var isDone: Bool
    }

    public let blockId: UUID
    public let type: BlockType
    public private(set) var phases: [RunPhase]
    public private(set) var index = 0
    /// Moves later by the length of each pause.
    public private(set) var phaseStart: Date
    public private(set) var pausedAt: Date?

    public init(blockId: UUID, type: BlockType, phases: [RunPhase], at start: Date) {
        self.blockId = blockId
        self.type = type
        self.phases = phases
        phaseStart = start
    }

    public var isPaused: Bool { pausedAt != nil }
    public var isFinished: Bool { index >= phases.count }
    public var current: RunPhase? { isFinished ? nil : phases[index] }

    /// The next work, for "Then".
    public var nextWork: RunPhase? {
        phases.dropFirst(index + 1).first { $0.kind == .work }
    }

    /// The work that a rest follows.
    public var lastWork: RunPhase? { phases.prefix(index).last { $0.kind == .work } }

    public var rounds: Int { phases.compactMap(\.round).max() ?? 1 }

    /// The round to show. A rest belongs to the work after it.
    public var round: Int? {
        phases.dropFirst(index).first { $0.round != nil }?.round ?? phases.last { $0.round != nil }?.round
    }

    public func elapsed(at now: Date) -> TimeInterval {
        guard let phase = current else { return 0 }
        let passed = max(0, (pausedAt ?? now).timeIntervalSince(phaseStart))
        // Nothing else stops a station that waits for the user.
        return phase.seconds == nil ? min(passed, Double(EffortTimer.longest)) : passed
    }

    /// Nil when the phase waits for the user.
    public func remaining(at now: Date) -> TimeInterval? {
        current?.seconds.map { max(0, Double($0) - elapsed(at: now)) }
    }

    /// Moves past every timed phase that has ended by `now`.
    public mutating func advance(to now: Date) -> [Ended] {
        var ended: [Ended] = []
        while !isPaused, let phase = current, let seconds = phase.seconds {
            let end = phaseStart.addingTimeInterval(Double(seconds))
            guard end <= now else { break }
            ended.append(Ended(phase: phase, date: end, seconds: seconds, isDone: true))
            index += 1
            phaseStart = end
        }
        return ended
    }

    /// Done ends a station early, or finishes one that waits for the user.
    public mutating func done(at now: Date) -> [Ended] { end(at: now, isDone: true) }

    public mutating func skip(at now: Date) -> [Ended] { end(at: now, isDone: false) }

    private mutating func end(at now: Date, isDone: Bool) -> [Ended] {
        // The phase on the screen ran out just before the tap. The tap was meant
        // for it, so the rest or work after it must not end too.
        let ended = advance(to: now)
        guard ended.isEmpty, let phase = current else { return ended }
        defer { startNext(at: now) }
        return [Ended(phase: phase, date: now, seconds: Int(elapsed(at: now).rounded()), isDone: isDone)]
    }

    private mutating func startNext(at now: Date) {
        index += 1
        phaseStart = now
        if pausedAt != nil { pausedAt = now }
    }

    mutating func shift(by seconds: TimeInterval) {
        phaseStart += seconds
        pausedAt? += seconds
    }

    public mutating func pause(at now: Date) {
        if pausedAt == nil, !isFinished { pausedAt = max(now, phaseStart) }
    }

    public mutating func resume(at now: Date) {
        guard let pausedAt else { return }
        phaseStart.addTimeInterval(max(0, now.timeIntervalSince(pausedAt)))
        self.pausedAt = nil
    }

    /// When each coming phase starts, up to the first one that waits for the
    /// user. For alerts while the phone is locked.
    public func upcoming() -> [(date: Date, phase: RunPhase?)] {
        guard !isPaused else { return [] }
        var date = phaseStart
        var changes: [(Date, RunPhase?)] = []
        for place in phases.indices.dropFirst(index) {
            guard let seconds = phases[place].seconds else { break }
            date.addTimeInterval(Double(seconds))
            changes.append((date, place + 1 < phases.count ? phases[place + 1] : nil))
        }
        return changes
    }
}

extension SessionBlock {
    /// The block as a plan, so that live and planned blocks share one timeline.
    var plan: Block {
        Block(
            id: id, type: type, rounds: rounds, workSeconds: workSeconds, restSeconds: restSeconds, options: options,
            exercises: exercises.map { BlockExercise(id: $0.id, exerciseId: $0.exerciseId ?? $0.id, goal: $0.goal, targets: $0.targets) }
        )
    }

    /// Starts the block. Shuffling happens here, once, and is saved with the run.
    public func run(at start: Date, using random: inout some RandomNumberGenerator) -> IntervalRun {
        let phases = plan.timeline(using: &random).map { phase in
            let targets: [UUID] = if let target = phase.targetId {
                [target]
            } else if type == .emom, phase.kind == .work, let round = phase.round {
                exercises.compactMap { $0.targets.indices.contains(round - 1) ? $0.targets[round - 1].id : nil }
            } else {
                []
            }
            return RunPhase(kind: phase.kind, seconds: phase.isEstimate ? nil : phase.seconds, round: phase.round, targetIds: targets)
        }
        return IntervalRun(blockId: id, type: type, phases: phases, at: start)
    }
}
