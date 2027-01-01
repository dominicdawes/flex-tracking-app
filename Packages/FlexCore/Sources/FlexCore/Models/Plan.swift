import Foundation

public enum BlockType: String, Codable, CaseIterable, Sendable {
    case straight, pyramid, superset, triSet, giantSet, circuit
    case hiit, tabata, tempoSprint, emom, amrap, hyrox, fct
}

public enum SetType: String, Codable, CaseIterable, Sendable {
    case warmUp, working, drop, restPause
}

public struct SetTarget: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var type: SetType
    public var reps: Int?
    public var load: Weight?
    public var rpe: Double?
    public var seconds: Int?
    public var meters: Double?
    /// What a bike or rower should show at the end.
    public var calories: Int?
    /// The power to hold, and the one for the easy part after it.
    public var watts: Int?
    public var easyWatts: Int?
    /// 2 for a time on the left side, then the same on the right.
    public var sides: Int?
    /// Rest after this set. Nil uses the block's rest.
    public var restSeconds: Int?

    public init(
        id: UUID = UUID(), type: SetType = .working, reps: Int? = nil, load: Weight? = nil,
        rpe: Double? = nil, seconds: Int? = nil, meters: Double? = nil, calories: Int? = nil,
        watts: Int? = nil, easyWatts: Int? = nil, sides: Int? = nil, restSeconds: Int? = nil
    ) {
        self.id = id
        self.type = type
        self.reps = reps
        self.load = load
        self.rpe = rpe
        self.seconds = seconds
        self.meters = meters
        self.calories = calories
        self.watts = watts
        self.easyWatts = easyWatts
        self.sides = sides
        self.restSeconds = restSeconds
    }
}

public struct BlockExercise: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var exerciseId: UUID
    public var equipmentId: UUID?
    /// Swapped in when the machine is taken.
    public var backupExerciseId: UUID?
    /// A target in the user's words, such as "350 watts".
    public var goal: String
    public var targets: [SetTarget]

    public init(
        id: UUID = UUID(), exerciseId: UUID, equipmentId: UUID? = nil, backupExerciseId: UUID? = nil,
        goal: String = "", targets: [SetTarget] = []
    ) {
        self.id = id
        self.exerciseId = exerciseId
        self.equipmentId = equipmentId
        self.backupExerciseId = backupExerciseId
        self.goal = goal
        self.targets = targets
    }
}

public enum StationOrder: String, Codable, CaseIterable, Sendable {
    /// One set of each exercise, then repeat.
    case rotating
    /// All sets of one exercise, then the next.
    case grouped
}

public enum Shuffle: String, Codable, CaseIterable, Sendable {
    case off, once, everyRound
}

/// Extra timing for circuits and intervals. Nil times mean none.
public struct BlockOptions: Codable, Hashable, Sendable {
    public var order = StationOrder.rotating
    public var shuffle = Shuffle.off
    /// Replaces the rest between stations at the end of a round.
    public var roundRestSeconds: Int?
    public var warmUpSeconds: Int?
    public var coolDownSeconds: Int?
    public var startDelaySeconds: Int?

    public init() {}
}

/// One or more exercises done together, with their own timing.
public struct Block: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var type: BlockType
    public var rounds: Int
    public var workSeconds: Int?
    /// Nil means no set rest: a clock counts up instead.
    public var restSeconds: Int?
    /// The limit of the break before the next block. Nil counts up, and 0 is none.
    public var breakSeconds: Int?
    public var options: BlockOptions
    public var exercises: [BlockExercise]

    /// Only for guessing how long a workout takes. No timer or log uses it.
    public static let usualBreak = 120

    public init(
        id: UUID = UUID(), type: BlockType = .straight, rounds: Int = 1,
        workSeconds: Int? = nil, restSeconds: Int? = nil, breakSeconds: Int? = nil, options: BlockOptions = .init(),
        exercises: [BlockExercise] = []
    ) {
        self.id = id
        self.type = type
        self.rounds = rounds
        self.workSeconds = workSeconds
        self.restSeconds = restSeconds
        self.breakSeconds = breakSeconds
        self.options = options
        self.exercises = exercises
    }
}

/// Suggests blocks and the timer when a workout is built. Each block still
/// decides how it runs.
public enum WorkoutType: String, Codable, CaseIterable, Sendable {
    case lifting, hybrid, sportSpecific, hiit, sprints, circuit, mobility, pilates, recovery
}

/// The workout type written to Apple Health.
public enum Activity: String, Codable, CaseIterable, Sendable {
    case strength, functionalStrength, core, hiit, mixedCardio, crossTraining
    case running, cycling, rowing, stairClimbing, jumpRope, elliptical
    case flexibility, pilates, recovery
}

/// A one-day template.
public struct Workout: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var name: String
    public var notes: String
    public var type: WorkoutType
    /// Nil follows the workout type.
    public var activity: Activity?
    /// Where it is usually done. Decides which machines come up.
    public var gymId: UUID?
    public var createdBy: Creator
    public var visibility: Visibility
    public var blocks: [Block]
    /// When the user made it a favorite. Nil when it is not one (S64).
    public var favoritedAt: Date?
    /// When it came from someone else's file. Nil for the user's own and FLEX's (S65).
    public var receivedAt: Date?

    public init(
        id: UUID = UUID(), name: String, notes: String = "", type: WorkoutType = .lifting, activity: Activity? = nil, gymId: UUID? = nil,
        createdBy: Creator = .user, visibility: Visibility = .onlyMe, blocks: [Block] = [], favoritedAt: Date? = nil, receivedAt: Date? = nil
    ) {
        self.id = id
        self.name = name
        self.notes = notes
        self.type = type
        self.activity = activity
        self.gymId = gymId
        self.createdBy = createdBy
        self.visibility = visibility
        self.blocks = blocks
        self.favoritedAt = favoritedAt
        self.receivedAt = receivedAt
    }
}

public struct RoutineDay: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    /// 1 is Sunday and 7 is Saturday, as in Foundation's Calendar.
    public var weekday: Int
    /// Nil is active rest, such as stretching. Full rest days are not listed.
    public var workoutId: UUID?

    public init(id: UUID = UUID(), weekday: Int, workoutId: UUID?) {
        self.id = id
        self.weekday = weekday
        self.workoutId = workoutId
    }
}

/// A fixed weekly split. Only one routine or program is active at a time.
public struct Routine: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var name: String
    public var isActive: Bool
    /// The preset this came from, such as "ppl6".
    public var sourcePreset: String?
    public var isAdjusted: Bool
    public var details: String
    public var createdBy: Creator
    public var visibility: Visibility
    public var days: [RoutineDay]
    /// Sessions a week to aim for, when the days repeat in order with no
    /// weekdays (S31). Nil for a weekly routine.
    public var rotation: Int?
    /// How targets grow, for every exercise without a rule of its own (S39).
    public var progression: ProgressionRule?
    /// When it came from someone else's file. Nil for the user's own and FLEX's (S65).
    public var receivedAt: Date?

    public init(
        id: UUID = UUID(), name: String, isActive: Bool = false, sourcePreset: String? = nil,
        isAdjusted: Bool = false, details: String = "", createdBy: Creator = .user,
        visibility: Visibility = .onlyMe, days: [RoutineDay] = [], rotation: Int? = nil,
        progression: ProgressionRule? = nil, receivedAt: Date? = nil
    ) {
        self.receivedAt = receivedAt
        self.progression = progression
        self.rotation = rotation
        self.id = id
        self.name = name
        self.isActive = isActive
        self.sourcePreset = sourcePreset
        self.isAdjusted = isAdjusted
        self.details = details
        self.createdBy = createdBy
        self.visibility = visibility
        self.days = days
    }
}

public enum PhaseType: String, Codable, CaseIterable, Sendable {
    case base, build, peak, taper, recovery
    /// The user picked no phase.
    case general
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

/// A longer plan that builds to a peak. Each week uses a routine for its days.
public struct Program: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var name: String
    public var details: String
    public var isActive: Bool
    /// The preset this came from. Nil for the user's own idea.
    public var sourcePreset: String?
    public var createdBy: Creator
    public var visibility: Visibility
    public var startDate: Date?
    public var targetDate: Date?
    public var phases: [ProgramPhase]
    /// When it came from someone else's file. Nil for the user's own and FLEX's (S65).
    public var receivedAt: Date?

    public init(
        id: UUID = UUID(), name: String, details: String = "", isActive: Bool = false, sourcePreset: String? = nil,
        createdBy: Creator = .user, visibility: Visibility = .onlyMe,
        startDate: Date? = nil, targetDate: Date? = nil, phases: [ProgramPhase] = [], receivedAt: Date? = nil
    ) {
        self.receivedAt = receivedAt
        self.id = id
        self.name = name
        self.details = details
        self.isActive = isActive
        self.sourcePreset = sourcePreset
        self.createdBy = createdBy
        self.visibility = visibility
        self.startDate = startDate
        self.targetDate = targetDate
        self.phases = phases
    }

    /// The phase and week that hold `date`. Nil before the start, after the
    /// last week, or with no start date.
    public func stage(on date: Date, calendar: Calendar = .current) -> (phase: ProgramPhase, week: ProgramWeek)? {
        guard let startDate else { return nil }
        let from = calendar.startOfDay(for: startDate), to = calendar.startOfDay(for: date)
        guard let days = calendar.dateComponents([.day], from: from, to: to).day, days >= 0 else { return nil }
        let weeks = phases.flatMap { phase in phase.weeks.map { (phase, $0) } }
        return weeks.indices.contains(days / 7) ? weeks[days / 7] : nil
    }
}
