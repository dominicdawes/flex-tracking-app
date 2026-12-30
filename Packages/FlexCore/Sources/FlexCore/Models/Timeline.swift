import Foundation

/// One stretch of a block, in the order it happens.
public struct TimelinePhase: Hashable, Sendable {
    public enum Kind: String, Codable, CaseIterable, Sendable {
        case startDelay, warmUp, work, rest, roundRest, coolDown
    }

    public var kind: Kind
    public var seconds: Int
    /// The time is a guess, because it depends on reps, distance or the user.
    public var isEstimate = false
    /// From 1. Nil outside the rounds.
    public var round: Int?
    /// Nil when the whole round is one phase, as in EMOM.
    public var exerciseId: UUID?
    /// The planned set.
    public var targetId: UUID?
}

/// Guesses for work without a clock. Starting values, not measurements.
enum WorkEstimate {
    static let secondsPerRep = 3.0
    static let secondsPerMeter = 0.3
    static let secondsPerCalorie = 4.0
    static let unknownSet = 40
    static let restWithoutTimer = 90
}

extension SetTarget {
    /// How long the set takes, and whether that is a guess.
    var duration: (seconds: Int, isEstimate: Bool) {
        if let seconds { return (seconds * (sides ?? 1), false) }
        if let reps { return (Int((Double(reps) * WorkEstimate.secondsPerRep).rounded()), true) }
        if let meters { return (Int((meters * WorkEstimate.secondsPerMeter).rounded()), true) }
        if let calories { return (Int((Double(calories) * WorkEstimate.secondsPerCalorie).rounded()), true) }
        return (WorkEstimate.unknownSet, true)
    }
}

extension BlockType {
    /// Runs on the interval timer. The other types run on the gym timer.
    public var isInterval: Bool {
        isTimed || self == .circuit || self == .hyrox
    }

    /// Whether stations have an order that can be changed or shuffled.
    public var hasStations: Bool {
        isInterval && self != .emom && self != .amrap
    }
}

extension Block {
    /// Every phase in the planned order. Shuffling changes the order on the day,
    /// not the length.
    public var timeline: [TimelinePhase] {
        phases { _ in Array(exercises.indices) }
    }

    /// The order for one run, with stations shuffled if the user asked for it.
    func timeline(using random: inout some RandomNumberGenerator) -> [TimelinePhase] {
        let stations = Array(exercises.indices)
        let first = options.shuffle == .off ? stations : stations.shuffled(using: &random)
        guard options.shuffle == .everyRound, options.order == .rotating else { return phases { _ in first } }
        let orders = (0..<max(1, rounds)).map { _ in stations.shuffled(using: &random) }
        return phases { orders[($0 - 1) % orders.count] }
    }

    /// `order` gives the stations of a round, from 1.
    private func phases(order: (Int) -> [Int]) -> [TimelinePhase] {
        guard !exercises.isEmpty else { return [] }
        var phases: [TimelinePhase] = []
        func add(_ kind: TimelinePhase.Kind, _ seconds: Int?) {
            if let seconds, seconds > 0 { phases.append(TimelinePhase(kind: kind, seconds: seconds)) }
        }
        add(.startDelay, options.startDelaySeconds)
        add(.warmUp, options.warmUpSeconds)
        phases += workAndRest(order: order)
        add(.coolDown, options.coolDownSeconds)
        return phases
    }

    private func workAndRest(order: (Int) -> [Int]) -> [TimelinePhase] {
        switch type {
        case .emom:
            return (1...max(1, rounds)).map { TimelinePhase(kind: .work, seconds: workSeconds ?? 60, round: $0) }
        case .amrap:
            return [TimelinePhase(kind: .work, seconds: workSeconds ?? 600)]
        default: break
        }
        var steps: [(round: Int, exercise: BlockExercise, target: SetTarget, endsGroup: Bool)] = []
        if type.usesRounds, options.order == .rotating {
            for round in 1...max(1, rounds) {
                let stations = order(round).map { exercises[$0] }.filter { $0.targets.count >= round }
                for (index, exercise) in stations.enumerated() {
                    steps.append((round, exercise, exercise.targets[round - 1], index == stations.count - 1))
                }
            }
        } else {
            for exercise in order(1).map({ exercises[$0] }) {
                for (index, target) in exercise.targets.enumerated() {
                    steps.append((index + 1, exercise, target, index == exercise.targets.count - 1))
                }
            }
        }
        var phases: [TimelinePhase] = []
        for (index, step) in steps.enumerated() {
            let work = step.target.duration
            phases.append(TimelinePhase(
                kind: .work, seconds: work.seconds, isEstimate: work.isEstimate,
                round: step.round, exerciseId: step.exercise.exerciseId, targetId: step.target.id
            ))
            if index < steps.count - 1, let rest = rest(after: step.target, endsGroup: step.endsGroup), rest.seconds > 0 {
                phases.append(rest)
            }
        }
        return phases
    }

    private func rest(after target: SetTarget, endsGroup: Bool) -> TimelinePhase? {
        if type.isInterval {
            if endsGroup, let seconds = options.roundRestSeconds { return TimelinePhase(kind: .roundRest, seconds: seconds) }
            return (target.restSeconds ?? restSeconds).map { TimelinePhase(kind: .rest, seconds: $0) }
        }
        // Supersets and their kind only rest after the last exercise.
        if type.usesRounds, !endsGroup { return nil }
        guard let seconds = target.restSeconds ?? restSeconds else {
            return TimelinePhase(kind: .rest, seconds: WorkEstimate.restWithoutTimer, isEstimate: true)
        }
        return TimelinePhase(kind: .rest, seconds: seconds)
    }
}

/// How long something takes. "About" when part of it is a guess.
public struct PlannedLength: Equatable, Sendable {
    public var seconds: Int
    public var isEstimate: Bool

    init(seconds: Int, isEstimate: Bool) {
        self.seconds = seconds
        self.isEstimate = isEstimate
    }

    public init(_ phases: [TimelinePhase]) {
        seconds = phases.reduce(0) { $0 + $1.seconds }
        isEstimate = phases.contains(where: \.isEstimate)
    }

    /// "12 min 30 s" or "about 45 min". Nil when there is nothing to time.
    public var text: String? {
        guard seconds > 0 else { return nil }
        guard isEstimate else { return durationText(seconds) }
        let minutes = Double(seconds) / 60
        return "about \(minutes < 10 ? max(1, Int(minutes.rounded())) : Int((minutes / 5).rounded()) * 5) min"
    }
}

extension Block {
    public var length: PlannedLength { PlannedLength(timeline) }
}

extension Workout {
    /// A guess until there are past sessions to go by.
    public var length: PlannedLength {
        let blocks = blocks.filter { !$0.exercises.isEmpty }
        var length = PlannedLength(blocks.flatMap(\.timeline))
        length.seconds += blocks.dropLast().reduce(0) { $0 + ($1.breakSeconds ?? Block.usualBreak) }
        return length
    }
}

extension Routine {
    /// The average workout of the week, or nil with no workouts. `past` holds the
    /// seconds each workout usually took, which beat a guess from the plan.
    public func usualLength(_ workouts: [UUID: Workout], past: [UUID: Int] = [:]) -> PlannedLength? {
        let lengths = days.compactMap(\.workoutId).compactMap { id in
            past[id].map { PlannedLength(seconds: $0, isEstimate: true) } ?? workouts[id]?.length
        }
        guard !lengths.isEmpty else { return nil }
        return PlannedLength(
            seconds: lengths.reduce(0) { $0 + $1.seconds } / lengths.count,
            isEstimate: Set(lengths.map(\.seconds)).count > 1 || lengths.contains(where: \.isEstimate)
        )
    }
}
