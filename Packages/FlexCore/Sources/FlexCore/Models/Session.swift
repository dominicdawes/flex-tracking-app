import Foundation

public enum Device: String, Codable, Sendable {
    case iPhone, watch
}

/// One completed set.
public struct SetLog: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var type: SetType
    public var load: Load?
    /// Both sides together, for work done one side at a time.
    public var reps: Int?
    /// Nil when both sides worked at once. The right side did the rest of `reps`.
    public var leftReps: Int?
    /// Whole seconds. A new number clears `tenths`, which belonged to the old one.
    public var seconds: Int? { didSet { tenths = nil } }
    /// 0 to 9, after `seconds`. Nil when nobody measured that closely.
    public var tenths: Int?
    public var meters: Double?
    /// From the machine's screen, typed by the user.
    public var calories: Int?
    /// The average, also from the machine's screen.
    public var watts: Int?
    public var rpe: Double?
    public var restSeconds: Int?
    public var completedAt: Date
    public var note: String
    public var revision: Int

    public init(
        id: UUID = UUID(), type: SetType = .working, load: Load? = nil, reps: Int? = nil, leftReps: Int? = nil,
        seconds: Int? = nil, tenths: Int? = nil, meters: Double? = nil, calories: Int? = nil, watts: Int? = nil,
        rpe: Double? = nil, restSeconds: Int? = nil,
        completedAt: Date, note: String = "", revision: Int = 1
    ) {
        self.id = id
        self.type = type
        self.load = load
        self.reps = reps
        self.leftReps = leftReps
        self.seconds = seconds
        self.tenths = tenths
        self.meters = meters
        self.calories = calories
        self.watts = watts
        self.rpe = rpe
        self.restSeconds = restSeconds
        self.completedAt = completedAt
        self.note = note
        self.revision = revision
    }
}

/// An exercise as it was on the day. Names, muscles, machine weight and targets
/// are copies, so later edits to the library or a template never change history.
public struct SessionExercise: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var exerciseId: UUID?
    public var name: String
    public var muscles: [MuscleUse]
    /// Finds earlier work on the same machine. The name and weight are copies.
    public var equipmentId: UUID?
    public var equipmentName: String?
    public var equipmentBaseWeight: Weight?
    public var backupExerciseId: UUID?
    public var goal: String
    /// Why today's targets are what they are (S39). Nil without a rule.
    public var reason: String?
    public var targets: [SetTarget]
    public var note: String
    public var sets: [SetLog]

    public init(
        id: UUID = UUID(), exerciseId: UUID? = nil, name: String, muscles: [MuscleUse] = [],
        equipmentId: UUID? = nil, equipmentName: String? = nil, equipmentBaseWeight: Weight? = nil,
        backupExerciseId: UUID? = nil, goal: String = "", reason: String? = nil, targets: [SetTarget] = [], note: String = "", sets: [SetLog] = []
    ) {
        self.id = id
        self.exerciseId = exerciseId
        self.name = name
        self.muscles = muscles
        self.equipmentId = equipmentId
        self.equipmentName = equipmentName
        self.equipmentBaseWeight = equipmentBaseWeight
        self.backupExerciseId = backupExerciseId
        self.goal = goal
        self.reason = reason
        self.targets = targets
        self.note = note
        self.sets = sets
    }
}

public struct SessionBlock: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var type: BlockType
    public var rounds: Int
    public var workSeconds: Int?
    public var restSeconds: Int?
    /// The break before the next block, as in `Block`.
    public var breakSeconds: Int?
    public var options: BlockOptions
    public var exercises: [SessionExercise]

    public init(
        id: UUID = UUID(), type: BlockType = .straight, rounds: Int = 1,
        workSeconds: Int? = nil, restSeconds: Int? = nil, breakSeconds: Int? = nil, options: BlockOptions = .init(),
        exercises: [SessionExercise] = []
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

public struct Pause: Codable, Hashable, Sendable {
    public var start: Date
    /// Nil while the workout is still paused.
    public var end: Date?

    public init(start: Date, end: Date? = nil) {
        self.start = start
        self.end = end
    }
}

/// A workout that was done, or is being done now.
public struct Session: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var workoutId: UUID?
    public var name: String
    public var start: Date
    public var end: Date?
    public var pauses: [Pause]
    /// Where the workout happened, so it keeps its calendar day after travel.
    public var timeZone: String
    public var owner: Device
    public var gymId: UUID?
    /// A copy, so renaming a gym leaves history alone.
    public var gymName: String?
    public var rpe: Double?
    /// What Apple Health should call it. A copy, so deleting the workout does not lose it.
    public var activity: Activity?
    public var notes: String
    public var revision: Int
    public var blocks: [SessionBlock]

    public init(
        id: UUID = UUID(), workoutId: UUID? = nil, name: String, start: Date, end: Date? = nil,
        pauses: [Pause] = [], timeZone: String = TimeZone.current.identifier, owner: Device = .iPhone,
        gymId: UUID? = nil, gymName: String? = nil, rpe: Double? = nil, activity: Activity? = nil,
        notes: String = "", revision: Int = 1, blocks: [SessionBlock] = []
    ) {
        self.id = id
        self.workoutId = workoutId
        self.name = name
        self.start = start
        self.end = end
        self.pauses = pauses
        self.timeZone = timeZone
        self.owner = owner
        self.gymId = gymId
        self.gymName = gymName
        self.rpe = rpe
        self.activity = activity
        self.notes = notes
        self.revision = revision
        self.blocks = blocks
    }

    /// Starts a workout by copying its plan. An exercise missing from `exercises`
    /// is left out, because there is no name to copy. The machine used for an
    /// exercise at this gym wins over the one in the plan.
    public init(
        starting workout: Workout, exercises: [UUID: Exercise], equipment: [UUID: Equipment],
        gym: Gym? = nil, machines: [GymMachine] = [], at start: Date, timeZone: String = TimeZone.current.identifier, owner: Device = .iPhone
    ) {
        let machineIds = Dictionary(
            machines.filter { $0.gymId == gym?.id }.map { ($0.exerciseId, $0.equipmentId) },
            uniquingKeysWith: { _, last in last }
        )
        self.init(
            workoutId: workout.id, name: workout.name, start: start, timeZone: timeZone, owner: owner,
            gymId: gym?.id, gymName: gym?.name, activity: workout.activity ?? workout.type.usualActivity,
            blocks: workout.blocks.map { block in
                SessionBlock(
                    type: block.type, rounds: block.rounds,
                    workSeconds: block.workSeconds, restSeconds: block.restSeconds, breakSeconds: block.breakSeconds, options: block.options,
                    exercises: block.exercises.compactMap { planned in
                        guard let exercise = exercises[planned.exerciseId] else { return nil }
                        let machine = machineIds[exercise.id].flatMap { equipment[$0] }
                            ?? [planned.equipmentId, exercise.equipmentId].lazy.compactMap { $0.flatMap { equipment[$0] } }
                                .first { $0.canFillIn(at: gym?.id) }
                        return SessionExercise(
                            exerciseId: exercise.id, name: exercise.name, muscles: exercise.muscles,
                            equipmentId: machine?.id, equipmentName: machine?.fullName, equipmentBaseWeight: machine?.baseWeight,
                            backupExerciseId: planned.backupExerciseId, goal: planned.goal,
                            targets: planned.targets.map { target in
                                var copy = target
                                copy.id = UUID()
                                return copy
                            }
                        )
                    }
                )
            }
        )
    }

    /// Time spent training, without pauses. Nil until the workout ends.
    public var activeSeconds: TimeInterval? {
        guard let end else { return nil }
        let paused = pauses.reduce(0) { total, pause in
            total + max(0, min(pause.end ?? end, end).timeIntervalSince(max(pause.start, start)))
        }
        return max(0, end.timeIntervalSince(start) - paused)
    }

    public var localDay: LocalDay {
        LocalDay(start, in: TimeZone(identifier: timeZone) ?? .gmt)
    }

    public var allSets: [SetLog] {
        blocks.flatMap(\.exercises).flatMap(\.sets)
    }
}

/// What the user did last time, for "previous weight".
public struct LastPerformance: Equatable, Sendable {
    public var date: Date
    public var gymName: String?
    public var exercise: SessionExercise
    /// False when it was on another machine, so the weight may not compare.
    public var isSameMachine: Bool

    public init(date: Date, gymName: String?, exercise: SessionExercise, isSameMachine: Bool) {
        self.date = date
        self.gymName = gymName
        self.exercise = exercise
        self.isSameMachine = isSameMachine
    }
}
