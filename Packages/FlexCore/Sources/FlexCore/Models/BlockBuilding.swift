import Foundation

extension BlockType {
    /// Exercises done in turn, one set each per round. In other types each
    /// exercise has its own list of sets.
    public var usesRounds: Bool {
        self != .straight && self != .pyramid
    }

    /// Runs on a work clock.
    public var isTimed: Bool {
        switch self {
        case .hiit, .tabata, .tempoSprint, .emom, .amrap: true
        default: false
        }
    }

    public var minimumExercises: Int {
        switch self {
        case .superset, .circuit: 2
        case .triSet: 3
        case .giantSet, .fct: 4
        default: 1
        }
    }

    /// Nil means no limit.
    public var maximumExercises: Int? {
        switch self {
        case .superset: 2
        case .triSet: 3
        case .fct: 4
        default: nil
        }
    }
}

extension Block {
    /// A new block with sensible starting values.
    public init(new type: BlockType) {
        self.init(type: type)
        switch type {
        // Lifting counts up from the last set until the user asks for a set rest.
        case .straight, .pyramid: break
        case .superset, .triSet, .giantSet: rounds = 3
        case .circuit: (rounds, restSeconds) = (3, 60)
        case .hiit: (rounds, workSeconds, restSeconds) = (8, 40, 20)
        case .tabata: (rounds, workSeconds, restSeconds) = (8, 20, 10)
        case .tempoSprint: (rounds, workSeconds, restSeconds) = (8, 15, 45)
        case .emom: (rounds, workSeconds) = (10, 60)
        case .amrap: workSeconds = 600
        case .hyrox: rounds = 8
        case .fct: (rounds, restSeconds) = (4, 180)
        }
    }

    public var canAddExercise: Bool {
        type.maximumExercises.map { exercises.count < $0 } ?? true
    }

    public var missingExercises: Int {
        max(0, type.minimumExercises - exercises.count)
    }

    /// Adds an exercise with starting targets that fit this block.
    public mutating func add(_ exerciseId: UUID) {
        let targets: [SetTarget] = switch type {
        case .straight: (0..<3).map { _ in SetTarget(reps: 8) }
        case .pyramid: [12, 10, 8, 6].map { SetTarget(reps: $0) }
        case .hiit, .tabata, .tempoSprint:
            (0..<rounds).map { _ in SetTarget(seconds: workSeconds) }
        default: (0..<rounds).map { _ in SetTarget(reps: 8) }
        }
        exercises.append(BlockExercise(exerciseId: exerciseId, targets: targets))
    }

    /// Changes the rounds and keeps one target per round for every exercise.
    /// New rounds copy the last one.
    public mutating func setRounds(_ count: Int) {
        rounds = max(1, count)
        guard type.usesRounds else { return }
        for index in exercises.indices {
            while exercises[index].targets.count > rounds { exercises[index].targets.removeLast() }
            while exercises[index].targets.count < rounds {
                var target = exercises[index].targets.last ?? SetTarget(reps: 8)
                target.id = UUID()
                exercises[index].targets.append(target)
            }
        }
    }

    /// Changes the work time, and every target that was based on it.
    public mutating func setWorkSeconds(_ seconds: Int) {
        let old = workSeconds
        workSeconds = max(5, seconds)
        for exercise in exercises.indices {
            for target in exercises[exercise].targets.indices
            where exercises[exercise].targets[target].seconds == old && old != nil {
                exercises[exercise].targets[target].seconds = workSeconds
            }
        }
    }
}

extension BlockExercise {
    /// "3 × 8", "12, 10, 8, 6", "5 × 15 cal" or "8 × 20 s at 400 W".
    public var summary: String {
        let parts = targets.map { target in
            if let reps = target.reps { return "\(reps)" }
            if let seconds = target.seconds { return "\(seconds) s" }
            if let meters = target.meters { return "\(Int(meters)) m" }
            if let calories = target.calories { return "\(calories) cal" }
            return "–"
        }
        guard let first = parts.first else { return "No sets" }
        let sides = targets.contains { $0.sides == 2 } ? " each side" : "", watts = targets.first?.watts.map { " at \($0) W" } ?? ""
        return (Set(parts).count == 1 ? "\(parts.count) × \(first)" : parts.joined(separator: ", ")) + sides + watts
    }
}

extension Workout {
    /// Nil when the workout is ready to save, or the first thing to fix.
    public var problem: Problem? {
        if name.allSatisfy(\.isWhitespace) { return .noName }
        if blocks.allSatisfy(\.exercises.isEmpty) { return .noExercises }
        if let block = blocks.first(where: { $0.missingExercises > 0 }) {
            return .needsExercises(block.type, block.missingExercises)
        }
        return nil
    }

    public enum Problem: Equatable, Sendable {
        case noName, noExercises
        case needsExercises(BlockType, Int)
    }
}

extension BlockType {
    /// What a rest is set to when the user first turns it on.
    public var usualRestSeconds: Int {
        switch self {
        case .straight, .pyramid: 120
        case .fct: 180
        case .superset, .triSet, .giantSet: 90
        default: Block(new: self).restSeconds ?? 30
        }
    }
}

extension WorkoutType {
    /// The block types to offer first.
    public var suggestedBlocks: [BlockType] {
        switch self {
        case .lifting: [.straight, .pyramid, .superset, .triSet, .giantSet, .fct]
        // Lifts and hard efforts in one workout, so both kinds of block come first.
        case .hybrid: [.straight, .superset, .hiit, .tempoSprint, .circuit, .emom, .amrap, .hyrox]
        case .sportSpecific: [.straight, .fct, .tempoSprint, .hiit, .circuit]
        case .mobility, .pilates, .recovery: [.straight, .circuit]
        case .hiit: [.hiit, .tabata, .emom, .amrap, .circuit]
        case .sprints: [.tempoSprint, .hiit, .tabata]
        case .circuit: [.circuit, .hyrox, .amrap, .emom, .hiit]
        }
    }

    public var otherBlocks: [BlockType] {
        BlockType.allCases.filter { !suggestedBlocks.contains($0) }
    }

    /// The Apple Health activity when the user picks none.
    public var usualActivity: Activity {
        switch self {
        case .lifting: .strength
        case .hiit: .hiit
        case .sprints: .running
        case .circuit, .sportSpecific: .functionalStrength
        case .hybrid: .crossTraining
        case .mobility: .flexibility
        case .pilates: .pilates
        case .recovery: .recovery
        }
    }
}

/// What a planned set counts.
public enum Measure: String, CaseIterable, Sendable {
    case reps, time, distance, calories
}

extension SetTarget {
    public var measure: Measure {
        if reps != nil { return .reps }
        if seconds != nil { return .time }
        if meters != nil { return .distance }
        return calories != nil ? .calories : .reps
    }
}

extension BlockExercise {
    public var measure: Measure { targets.first?.measure ?? .reps }

    /// Changes what every set counts, and keeps weights, types and rest.
    public mutating func setMeasure(_ measure: Measure, workSeconds: Int? = nil) {
        for index in targets.indices where targets[index].measure != measure {
            targets[index].reps = measure == .reps ? 8 : nil
            targets[index].seconds = measure == .time ? workSeconds ?? 40 : nil
            targets[index].meters = measure == .distance ? 200 : nil
            targets[index].calories = measure == .calories ? 15 : nil
            if measure != .time { targets[index].sides = nil }
            if measure == .reps { (targets[index].watts, targets[index].easyWatts) = (nil, nil) }
        }
    }
}

extension Block {
    /// A straight block for quick add (S47), with last time's sets when there are any.
    public init(quickAdding exerciseId: UUID, last: SessionExercise? = nil) {
        self.init(new: .straight)
        add(exerciseId)
        let done = (last?.sets ?? []).map { set in
            // A sprint has a distance and a time, and only its plan says which one was the goal.
            let planned = last?.targets.first { $0.id == set.id }
            let isDistance = set.meters != nil && planned?.measure != .time, isCalories = planned?.measure == .calories || set.seconds == nil
            return SetTarget(
                type: set.type, reps: set.reps, load: set.load?.selected,
                seconds: isDistance || isCalories ? nil : set.seconds, meters: isDistance ? set.meters : nil,
                calories: isDistance || !isCalories ? nil : set.calories,
                watts: planned?.watts, easyWatts: planned?.easyWatts, sides: planned?.sides, restSeconds: nil
            )
        }
        if !done.isEmpty { exercises[0].targets = done }
        exercises[0].equipmentId = last?.equipmentId
    }
}

extension Load {
    /// What the user reads on the machine, dumbbell or bar, without the machine's
    /// own weight or any bands.
    public var selected: Weight {
        let shown = parts?.perHand ?? total.hundredths - (parts?.base ?? 0) - (parts?.bandResistance ?? 0)
        return Weight(hundredths: shown, unit: total.unit)
    }
}
