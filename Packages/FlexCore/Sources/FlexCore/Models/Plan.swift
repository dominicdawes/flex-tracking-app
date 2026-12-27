import Foundation

public enum BlockType: String, Codable, CaseIterable, Sendable {
    case straight, pyramid, superset, triSet, giantSet, circuit
    case hiit, tabata, tempoSprint, emom, amrap, hyrox, fct
}

public enum SetType: String, Codable, CaseIterable, Sendable {
    case warmUp, working, drop
}

public struct SetTarget: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var type: SetType
    public var reps: Int?
    public var load: Weight?
    public var rpe: Double?
    public var seconds: Int?
    public var meters: Double?

    public init(
        id: UUID = UUID(), type: SetType = .working, reps: Int? = nil, load: Weight? = nil,
        rpe: Double? = nil, seconds: Int? = nil, meters: Double? = nil
    ) {
        self.id = id
        self.type = type
        self.reps = reps
        self.load = load
        self.rpe = rpe
        self.seconds = seconds
        self.meters = meters
    }
}

public struct BlockExercise: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var exerciseId: UUID
    public var equipmentId: UUID?
    public var targets: [SetTarget]

    public init(id: UUID = UUID(), exerciseId: UUID, equipmentId: UUID? = nil, targets: [SetTarget] = []) {
        self.id = id
        self.exerciseId = exerciseId
        self.equipmentId = equipmentId
        self.targets = targets
    }
}

/// One or more exercises done together, with their own timing.
public struct Block: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var type: BlockType
    public var rounds: Int
    public var workSeconds: Int?
    public var restSeconds: Int?
    public var exercises: [BlockExercise]

    public init(
        id: UUID = UUID(), type: BlockType = .straight, rounds: Int = 1,
        workSeconds: Int? = nil, restSeconds: Int? = nil, exercises: [BlockExercise] = []
    ) {
        self.id = id
        self.type = type
        self.rounds = rounds
        self.workSeconds = workSeconds
        self.restSeconds = restSeconds
        self.exercises = exercises
    }
}

/// A one-day template.
public struct Workout: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var name: String
    public var notes: String
    public var blocks: [Block]

    public init(id: UUID = UUID(), name: String, notes: String = "", blocks: [Block] = []) {
        self.id = id
        self.name = name
        self.notes = notes
        self.blocks = blocks
    }
}

public struct RoutineDay: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    /// 1 is Sunday and 7 is Saturday, as in Foundation's Calendar.
    public var weekday: Int
    public var workoutId: UUID

    public init(id: UUID = UUID(), weekday: Int, workoutId: UUID) {
        self.id = id
        self.weekday = weekday
        self.workoutId = workoutId
    }
}

/// A weekly schedule. Only one is active at a time.
public struct Routine: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var name: String
    public var isActive: Bool
    /// The preset this came from, such as "ppl6".
    public var sourcePreset: String?
    public var isAdjusted: Bool
    public var days: [RoutineDay]

    public init(
        id: UUID = UUID(), name: String, isActive: Bool = false, sourcePreset: String? = nil,
        isAdjusted: Bool = false, days: [RoutineDay] = []
    ) {
        self.id = id
        self.name = name
        self.isActive = isActive
        self.sourcePreset = sourcePreset
        self.isAdjusted = isAdjusted
        self.days = days
    }
}

public enum PhaseType: String, Codable, CaseIterable, Sendable {
    case base, build, peak, taper, recovery
}

public struct ProgramWeek: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var number: Int
    public var routineId: UUID?

    public init(id: UUID = UUID(), number: Int, routineId: UUID? = nil) {
        self.id = id
        self.number = number
        self.routineId = routineId
    }
}

public struct ProgramPhase: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var type: PhaseType
    public var weeks: [ProgramWeek]

    public init(id: UUID = UUID(), type: PhaseType, weeks: [ProgramWeek] = []) {
        self.id = id
        self.type = type
        self.weeks = weeks
    }
}

public struct Program: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var name: String
    public var targetDate: Date?
    public var phases: [ProgramPhase]

    public init(id: UUID = UUID(), name: String, targetDate: Date? = nil, phases: [ProgramPhase] = []) {
        self.id = id
        self.name = name
        self.targetDate = targetDate
        self.phases = phases
    }
}
