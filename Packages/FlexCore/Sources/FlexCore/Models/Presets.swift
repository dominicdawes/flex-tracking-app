import Foundation

/// A ready-made plan (N7). It lives in the app, not in the database, so nothing
/// the user changes can ever change it.
public struct PlanPreset: Identifiable, Sendable {
    public struct Plan: Sendable {
        public var name: String
        public var type: WorkoutType
        public var blocks: [BlockPlan]
    }

    public struct BlockPlan: Sendable {
        public var type: BlockType
        public var rounds: Int?
        public var workSeconds: Int?
        public var restSeconds: Int?
        public var exercises: [(name: String, targets: [SetTarget])]
    }

    public let id: String
    public let name: String
    public let details: String
    /// "Good for" in a few words.
    public let suits: String
    public let workouts: [Plan]
    /// 1 is Sunday. The second number is a place in `workouts`.
    public let days: [(weekday: Int, workout: Int)]

    /// Every exercise it needs, by name.
    public var exerciseNames: Set<String> { Set(workouts.flatMap(\.blocks).flatMap(\.exercises).map(\.name)) }

    /// An ordinary routine with its workouts, ready to save. `ids` finds the
    /// library's exercises by name. One that is missing is left out.
    public func made(ids: [String: UUID]) -> (routine: Routine, workouts: [Workout]) {
        let made = workouts.map { plan in
            Workout(name: plan.name, type: plan.type, createdBy: .flex, blocks: plan.blocks.compactMap { $0.made(ids: ids) })
        }
        let days = days.map { RoutineDay(weekday: $0.weekday, workoutId: made[$0.workout].id) }
        return (Routine(name: name, sourcePreset: id, details: details, createdBy: .flex, days: days), made)
    }
}

extension PlanPreset.BlockPlan {
    fileprivate func made(ids: [String: UUID]) -> Block? {
        var block = Block(new: type)
        if let rounds { block.rounds = rounds }
        if let workSeconds { block.workSeconds = workSeconds }
        block.restSeconds = restSeconds ?? block.restSeconds
        block.exercises = exercises.compactMap { exercise in
            ids[exercise.name].map { id in
                BlockExercise(exerciseId: id, targets: exercise.targets.map { target in
                    var copy = target
                    copy.id = UUID()
                    return copy
                })
            }
        }
        return block.exercises.isEmpty ? nil : block
    }
}

// MARK: Adjusted copies

extension Routine {
    /// Straight from a preset, so a change goes into a copy.
    public var isReadyMade: Bool { sourcePreset != nil && !isAdjusted }

    /// "PPL Adjusted", then "PPL Adjusted 2" (S10).
    public static func adjustedName(_ name: String, taken: Set<String>) -> String {
        freeName(name.hasSuffix(" Adjusted") ? name : "\(name) Adjusted", taken: taken)
    }

    public static func freeName(_ base: String, taken: Set<String>) -> String {
        guard taken.contains(base) else { return base }
        var number = 2
        while taken.contains("\(base) \(number)") { number += 1 }
        return "\(base) \(number)"
    }

    /// The user's own copy, with copies of its workouts. The original and its
    /// workouts stay as they are.
    public func adjusted(workouts: [UUID: Workout], taken: Set<String>) -> (routine: Routine, workouts: [Workout]) {
        var copies: [UUID: Workout] = [:]
        for id in workoutIds { copies[id] = workouts[id]?.copied() }
        var routine = self
        routine.id = UUID()
        routine.name = Self.adjustedName(name, taken: taken)
        (routine.isActive, routine.isAdjusted, routine.createdBy, routine.visibility) = (false, true, .user, .onlyMe)
        routine.days = days.map { RoutineDay(weekday: $0.weekday, workoutId: $0.workoutId.map { copies[$0]?.id ?? $0 }) }
        return (routine, workoutIds.compactMap { copies[$0] })
    }
}

extension Workout {
    /// The user's own copy, with new ids all the way down.
    public func copied(name: String? = nil) -> Workout {
        var copy = self
        copy.id = UUID()
        if let name { copy.name = name }
        (copy.createdBy, copy.visibility) = (.user, .onlyMe)
        for block in copy.blocks.indices {
            copy.blocks[block].id = UUID()
            for exercise in copy.blocks[block].exercises.indices {
                copy.blocks[block].exercises[exercise].id = UUID()
                for target in copy.blocks[block].exercises[exercise].targets.indices { copy.blocks[block].exercises[exercise].targets[target].id = UUID() }
            }
        }
        return copy
    }
}

// MARK: The plans

extension PlanPreset {
    private typealias Exercise = (name: String, targets: [SetTarget])

    /// `sets` × `reps`
    private static func lift(_ name: String, _ sets: Int, _ reps: Int) -> Exercise { (name, (0..<sets).map { _ in SetTarget(reps: reps) }) }
    private static func timed(_ name: String, _ sets: Int, _ seconds: Int) -> Exercise { (name, (0..<sets).map { _ in SetTarget(seconds: seconds) }) }
    private static func distance(_ name: String, _ sets: Int, _ meters: Double) -> Exercise { (name, (0..<sets).map { _ in SetTarget(meters: meters) }) }

    private static func straight(_ exercises: Exercise..., rest: Int = 120) -> [BlockPlan] {
        exercises.map { BlockPlan(type: .straight, restSeconds: rest, exercises: [$0]) }
    }

    private static func superset(_ a: Exercise, _ b: Exercise, rest: Int = 90) -> BlockPlan {
        BlockPlan(type: .superset, rounds: a.targets.count, restSeconds: rest, exercises: [a, b])
    }

    public static let all: [PlanPreset] = [ppl, upperLower, fullBody, fiveByFive, frenchContrast, hiit, hyrox]

    private static let ppl = PlanPreset(
        id: "ppl6", name: "PPL", details: "Push, pull and legs, twice a week each.", suits: "Building muscle with 6 days",
        workouts: [
            Plan(name: "Push", type: .lifting, blocks: straight(
                lift("Barbell Bench Press - Medium Grip", 4, 6), lift("Dumbbell Shoulder Press", 3, 10), lift("Incline Dumbbell Press", 3, 10)
            ) + [superset(lift("Side Lateral Raise", 3, 15), lift("Triceps Pushdown", 3, 12))]),
            Plan(name: "Pull", type: .lifting, blocks: straight(
                lift("Bent Over Barbell Row", 4, 8), lift("Wide-Grip Lat Pulldown", 3, 10), lift("Seated Cable Rows", 3, 10)
            ) + [superset(lift("Face Pull", 3, 15), lift("Barbell Curl", 3, 10))]),
            Plan(name: "Legs", type: .lifting, blocks: straight(
                lift("Barbell Squat", 4, 6), lift("Romanian Deadlift", 3, 8), lift("Leg Press", 3, 12)
            ) + [superset(lift("Leg Extensions", 3, 15), lift("Lying Leg Curls", 3, 12))] + straight(lift("Standing Calf Raises", 4, 12), rest: 60)),
        ],
        days: [(2, 0), (3, 1), (4, 2), (5, 0), (6, 1), (7, 2)]
    )

    private static let upperLower = PlanPreset(
        id: "upperLower4", name: "Upper/Lower", details: "Two upper days and two lower days, one heavy and one lighter of each.",
        suits: "Strength and size with 4 days",
        workouts: [
            Plan(name: "Upper heavy", type: .lifting, blocks: straight(
                lift("Barbell Bench Press - Medium Grip", 4, 5), lift("Bent Over Barbell Row", 4, 6), lift("Barbell Shoulder Press", 3, 8), lift("Pullups", 3, 8), rest: 150
            )),
            Plan(name: "Lower heavy", type: .lifting, blocks: straight(
                lift("Barbell Squat", 4, 5), lift("Romanian Deadlift", 3, 8), lift("Leg Press", 3, 10), lift("Standing Calf Raises", 4, 10), rest: 150
            )),
            Plan(name: "Upper light", type: .lifting, blocks: straight(lift("Incline Dumbbell Press", 3, 10), lift("Seated Cable Rows", 3, 12), rest: 90) + [
                superset(lift("Side Lateral Raise", 3, 15), lift("Face Pull", 3, 15)), superset(lift("Hammer Curls", 3, 12), lift("Triceps Pushdown", 3, 12)),
            ]),
            Plan(name: "Lower light", type: .lifting, blocks: straight(
                lift("Barbell Hip Thrust", 3, 10), lift("Dumbbell Lunges", 3, 12), lift("Lying Leg Curls", 3, 12), lift("Seated Calf Raise", 4, 15), rest: 90
            )),
        ],
        days: [(2, 0), (3, 1), (5, 2), (6, 3)]
    )

    private static let fullBody = PlanPreset(
        id: "fullBody3", name: "Full body", details: "Every main muscle three times a week, with a day of rest in between.", suits: "Starting out, or 3 days",
        workouts: [
            Plan(name: "Full body A", type: .lifting, blocks: straight(
                lift("Barbell Squat", 3, 8), lift("Dumbbell Bench Press", 3, 10), lift("Seated Cable Rows", 3, 10), timed("Plank", 3, 40)
            )),
            Plan(name: "Full body B", type: .lifting, blocks: straight(
                lift("Romanian Deadlift", 3, 8), lift("Dumbbell Shoulder Press", 3, 10), lift("Wide-Grip Lat Pulldown", 3, 10), lift("Hanging Leg Raise", 3, 10)
            )),
            Plan(name: "Full body C", type: .lifting, blocks: straight(
                lift("Leg Press", 3, 12), lift("Incline Dumbbell Press", 3, 10), lift("Bent Over Barbell Row", 3, 8), lift("Side Lateral Raise", 3, 15)
            )),
        ],
        days: [(2, 0), (4, 1), (6, 2)]
    )

    private static let fiveByFive = PlanPreset(
        id: "5x5", name: "5×5", details: "Five sets of five on the big lifts. Add a little weight each time you get every rep.",
        suits: "Getting stronger with 3 days",
        workouts: [
            Plan(name: "5×5 A", type: .lifting, blocks: straight(
                lift("Barbell Squat", 5, 5), lift("Barbell Bench Press - Medium Grip", 5, 5), lift("Bent Over Barbell Row", 5, 5), rest: 180
            )),
            Plan(name: "5×5 B", type: .lifting, blocks: straight(
                lift("Barbell Squat", 5, 5), lift("Barbell Shoulder Press", 5, 5), lift("Barbell Deadlift", 1, 5), rest: 180
            )),
        ],
        days: [(2, 0), (4, 1), (6, 0)]
    )

    private static let frenchContrast = PlanPreset(
        id: "fct2", name: "French Contrast", details: "A heavy lift, a jump, a loaded jump and an assisted jump in a row. Leave two days between sessions.",
        suits: "Jumping and power",
        workouts: [
            Plan(name: "FCT lower", type: .lifting, blocks: [
                BlockPlan(type: .fct, rounds: 4, restSeconds: 240, exercises: [
                    lift("Barbell Squat", 4, 3), lift("Front Box Jump", 4, 3), lift("Weighted Jump Squat", 4, 3), lift("Band-Assisted Jump", 4, 4),
                ]),
            ] + straight(lift("Romanian Deadlift", 3, 6))),
            Plan(name: "FCT hinge", type: .lifting, blocks: [
                BlockPlan(type: .fct, rounds: 4, restSeconds: 240, exercises: [
                    lift("Trap Bar Deadlift", 4, 3), lift("Standing Long Jump", 4, 3), lift("One-Arm Kettlebell Swings", 4, 6), lift("Band-Assisted Jump", 4, 4),
                ]),
            ] + straight(lift("Dumbbell Lunges", 3, 8))),
        ],
        days: [(2, 0), (5, 1)]
    )

    private static let hiit = PlanPreset(
        id: "hiit3", name: "HIIT", details: "Three short sessions of hard work and short rests.", suits: "Conditioning in under 25 minutes",
        workouts: [
            Plan(name: "40/20 intervals", type: .hiit, blocks: [
                BlockPlan(type: .hiit, rounds: 4, workSeconds: 40, restSeconds: 20, exercises: [
                    timed("Burpees", 4, 40), timed("Mountain Climbers", 4, 40), timed("Freehand Jump Squat", 4, 40), timed("Jumping Jacks", 4, 40),
                ]),
            ]),
            Plan(name: "Tabata", type: .hiit, blocks: [
                BlockPlan(type: .tabata, exercises: [timed("Bicycling, Stationary", 8, 20)]),
                BlockPlan(type: .tabata, exercises: [timed("Mountain Climbers", 8, 20)]),
            ]),
            Plan(name: "Tempo sprints", type: .sprints, blocks: [BlockPlan(type: .tempoSprint, rounds: 10, exercises: [timed("Sprints", 10, 15)])]),
        ],
        days: [(2, 0), (4, 1), (6, 2)]
    )

    private static let hyrox = PlanPreset(
        id: "hyrox4", name: "Hyrox", details: "Two runs, one strength day and one day of race stations.", suits: "Preparing for a Hyrox race",
        workouts: [
            Plan(name: "Easy run", type: .sprints, blocks: straight(timed("Running, Outdoor", 1, 2_400))),
            Plan(name: "Hyrox strength", type: .lifting, blocks: straight(
                lift("Barbell Squat", 4, 6), lift("Seated Cable Rows", 3, 10), lift("Barbell Walking Lunge", 3, 20)
            ) + straight(distance("Farmer's Walk", 3, 100), rest: 90)),
            Plan(name: "Run intervals", type: .sprints, blocks: [
                BlockPlan(type: .hiit, rounds: 6, workSeconds: 240, restSeconds: 90, exercises: [timed("Running, Treadmill", 6, 240)]),
            ]),
            Plan(name: "Race stations", type: .circuit, blocks: [
                BlockPlan(type: .circuit, rounds: 2, restSeconds: 60, exercises: [
                    distance("Ski Erg", 2, 500), distance("Sled Push", 2, 25), distance("Sled Pull", 2, 25), distance("Burpee Broad Jump", 2, 40),
                    distance("Rowing, Stationary", 2, 500), distance("Farmer's Walk", 2, 100), distance("Sandbag Lunge", 2, 50), lift("Wall Ball", 2, 30),
                ]),
            ]),
        ],
        days: [(2, 0), (3, 1), (5, 2), (7, 3)]
    )
}
