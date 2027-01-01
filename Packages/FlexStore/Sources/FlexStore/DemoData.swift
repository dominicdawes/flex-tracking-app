import FlexCore
import Foundation

extension FlexStore {
    /// A temporary database with fixed sample data, for screenshots and UI tests.
    public static func demo() throws -> FlexStore {
        let store = try inMemory()
        try store.fillWithDemoData()
        return store
    }

    /// The history ends six days before `now`, so the activity grid always has recent days.
    public func fillWithDemoData(now: Date = .now) throws {
        let store = self
        let library = try store.exercises()
        let names = Dictionary(library.map { ($0.name, $0.id) }, uniquingKeysWith: { first, _ in first })
        func block(_ type: BlockType, _ exercises: String...) throws -> Block {
            var block = Block(new: type)
            for name in exercises {
                guard let id = names[name] else { throw DemoError.missingExercise(name) }
                block.add(id)
            }
            return block
        }

        try store.save(Self.demoExercise)
        let date = Calendar.current.startOfDay(for: now) - 6 * 86_400 + 12 * 3_600
        try store.save(Profile(name: "Alex", height: Height(tenths: 700, unit: .inches), goals: [.getStronger, .buildMuscle],
            weightGoal: BodyWeightGoal(aim: .lose, target: Weight(hundredths: 17_500, unit: .lb), range: Weight(hundredths: 200, unit: .lb)),
            weeklyGoals: [WeeklyGoal(from: LocalDay(date, in: .current) - 400, sessions: 3)], sex: .male
        ))
        for (week, pounds) in [17_850, 17_920, 17_960, 18_040, 18_010, 18_120, 18_190, 18_170, 18_260, 18_300].enumerated() {
            try store.save(BodyWeight(date: date - Double(week) * 7 * 86_400, weight: Weight(hundredths: pounds, unit: .lb)))
        }
        try store.save(BodyFat(date: date, percent: 15))
        try store.fillWithDemoProgress(from: date)
        let gym = Gym(name: "Home Planet Fitness")
        try store.save(gym)
        let rowMachine = Equipment(
            kind: .machine, brand: "Matrix", name: "Seated Row", baseWeight: Weight(hundredths: 1_500, unit: .lb), gymId: gym.id
        )
        try store.save(rowMachine)
        if let rows = names["Seated Cable Rows"] {
            try store.save(GymMachine(gymId: gym.id, exerciseId: rows, equipmentId: rowMachine.id))
        }
        var press = try block(.straight, "Barbell Bench Press - Medium Grip")
        press.restSeconds = 90 // the smoke test pauses and skips this rest
        for index in press.exercises[0].targets.indices {
            press.exercises[0].targets[index].load = Weight(hundredths: 18_500, unit: .lb)
        }
        press.exercises[0].targets.insert(
            SetTarget(type: .warmUp, reps: 12, load: Weight(hundredths: 9_500, unit: .lb)), at: 0
        )
        let upper = Workout(name: "Push and pull", gymId: gym.id, blocks: [
            press,
            try block(.superset, "Seated Cable Rows", "Face Pull"),
            try block(.tabata, "Burpees"),
        ])
        let legs = Workout(name: "Leg day", gymId: gym.id, blocks: [
            try block(.pyramid, "Barbell Squat"),
            try block(.triSet, "Romanian Deadlift", "Lying Leg Curls", "Plank"),
        ])
        var stations = try block(.hyrox, "Sled Push", "Farmer's Walk")
        for index in stations.exercises.indices { stations.exercises[index].setMeasure(.distance) }
        var engine = try block(.circuit, "Burpees", "Mountain Climbers", "Plank")
        engine.restSeconds = 15
        for index in engine.exercises.indices { engine.exercises[index].setMeasure(.time, workSeconds: 45) }
        engine.options.roundRestSeconds = 60
        engine.options.warmUpSeconds = 300
        engine.options.coolDownSeconds = 180
        engine.options.startDelaySeconds = 5
        let circuit = Workout(name: "Engine circuit", type: .circuit, blocks: [engine])
        for workout in [upper, legs, circuit, Workout(name: "Hyrox stations", type: .circuit, blocks: [stations])] {
            try store.save(workout)
        }
        let split = Routine(
            name: "Upper lower 4", isActive: true, details: "Two upper days, two leg days and a circuit to finish the week.",
            days: [
                RoutineDay(weekday: 2, workoutId: upper.id), RoutineDay(weekday: 3, workoutId: legs.id),
                RoutineDay(weekday: 4, workoutId: nil), RoutineDay(weekday: 5, workoutId: upper.id),
                RoutineDay(weekday: 6, workoutId: legs.id), RoutineDay(weekday: 7, workoutId: circuit.id),
            ]
        )
        try store.save(split)
        var camp = ProgramDraft(start: now - 15 * 86_400)
        (camp.name, camp.details, camp.isActive) = ("Preseason camp", "Eight weeks to the first game.", false)
        camp.target = camp.end() + 86_400
        camp.plan(1...8, routineId: split.id)
        camp.plan(1...3, phase: .base)
        camp.plan(4...6, phase: .build)
        camp.plan(7...7, phase: .peak)
        camp.plan(8...8, phase: .taper)
        try store.save(camp.program)
        let known = Dictionary(uniqueKeysWithValues: library.map { ($0.id, $0) })
        try store.save(Self.history(before: date, plans: [legs, circuit, upper], exercises: known, gym: gym))
        // The newest session, so "last time" has something to show.
        if var past = try store.startSession(workoutId: upper.id, at: date) {
            past.end = date + 3_300
            past.notes = "Slept badly, so I kept it light. Left elbow felt better with a wider grip."
            for (index, reps) in [10, 9, 8].enumerated() {
                past.blocks[1].exercises[0].sets.append(SetLog(
                    id: past.blocks[1].exercises[0].targets[index].id, load: Load(parts: LoadParts(plates: 12_000, base: 1_500), unit: .lb), reps: reps,
                    completedAt: date + 900 + Double(index) * 150
                ))
            }
            try store.save(past)
        }
        try fillWithDemoStories()
        if var legs = try workouts().first(where: { $0.name == "Leg day" }) {
            legs.favoritedAt = date
            try save(legs)
        }
        for name in ["Barbell Bench Press - Medium Grip", "Barbell Squat", "Seated Cable Rows"] {
            guard let id = names[name], var exercise = try store.exercise(id) else { continue }
            exercise.bookmarkedAt = date
            try store.save(exercise)
        }
    }

    /// Squats, hill sprints, bike intervals and a stretch in one workout, done once before.
    public func addHybridDemo(now: Date = .now) throws {
        func planned(_ name: String, _ targets: [SetTarget]) throws -> BlockExercise {
            guard let exercise = try exercises(search: name).first(where: { $0.name == name }) else { throw DemoError.missingExercise(name) }
            return BlockExercise(exerciseId: exercise.id, targets: targets)
        }
        let squat = SetTarget(reps: 5, load: Weight(hundredths: 27_500, unit: .lb))
        var bike = Block(type: .hiit, rounds: 8, workSeconds: 20, restSeconds: 40)
        bike.exercises = [try planned("Fan Bike", (0..<8).map { _ in SetTarget(seconds: 20, watts: 400, easyWatts: 120) })]
        let workout = Workout(name: "Squats and sprints", type: .hybrid, blocks: [
            Block(type: .straight, restSeconds: 150, exercises: [try planned("Barbell Squat", [squat])]),
            Block(type: .straight, restSeconds: 90, exercises: [try planned("Hill Sprints", (0..<6).map { _ in SetTarget(meters: 60) })]),
            bike,
            Block(type: .straight, restSeconds: 15, exercises: [try planned("Kneeling Hip Flexor", (0..<2).map { _ in SetTarget(seconds: 45, sides: 2) })]),
        ])
        try save(workout)
        let start = Calendar.current.startOfDay(for: now) - 8 * 86_400 + 12 * 3_600
        guard var past = try startSession(workoutId: workout.id, at: start) else { return }
        for (index, tenths) in [96, 92, 94, 97, 99, 101].enumerated() {
            past.blocks[1].exercises[0].sets.append(SetLog(
                id: past.blocks[1].exercises[0].targets[index].id, seconds: tenths / 10, tenths: tenths % 10, meters: 60,
                completedAt: start + 600 + Double(index) * 100
            ))
        }
        past.end = start + 2_700
        try save(past)
    }

    /// About four workouts a week for 26 weeks, with a week off now and then.
    private static func history(before end: Date, plans: [Workout], exercises: [UUID: Exercise], gym: Gym) -> [Session] {
        var sessions: [Session] = []
        for daysAgo in 1...182 where [1, 3, 4, 6].contains(daysAgo % 7) && daysAgo / 7 % 9 != 5 && daysAgo % 11 != 0 {
            let start = end - Double(daysAgo) * 86_400
            var session = Session(starting: plans[sessions.count % plans.count], exercises: exercises, equipment: [:], gym: gym, at: start)
            var finished = start + 300
            for block in session.blocks.indices {
                for index in session.blocks[block].exercises.indices {
                    let exercise = session.blocks[block].exercises[index]
                    // The bench press stays new, so the live workout starts without a "last time".
                    guard exercise.name != "Barbell Bench Press - Medium Grip" else { continue }
                    session.blocks[block].exercises[index].sets = exercise.targets.enumerated().map { place, target in
                        finished += 120
                        let isWeighted = exercises[exercise.exerciseId ?? UUID()]?.defaultEquipment != .bodyweight && target.reps != nil
                        let pounds = 6_000 + (exercise.name.contains("Squat") ? 12_500 : 0) + place * 1_000 - daysAgo / 14 * 500
                        // As in a real workout, a set has the id of its target.
                        return SetLog(
                            id: target.id, load: isWeighted ? Load(Weight(hundredths: max(2_000, pounds), unit: .lb)) : nil,
                            reps: target.reps, seconds: target.seconds, meters: target.meters,
                            rpe: place == exercise.targets.count - 1 ? 9 : nil, completedAt: finished
                        )
                    }
                }
            }
            session.end = finished + 240
            session.rpe = 8
            sessions.append(session)
        }
        return sessions
    }

    /// Not a real library entry, so tests can tell it apart.
    static let demoExercise = Exercise(
        name: "Landmine Rainbow", category: .athletic, pattern: .pull, defaultEquipment: .barbell,
        muscles: [MuscleUse(.abdominals, .primary), MuscleUse(.shoulders, .secondary)]
    )

    enum DemoError: Error {
        case missingExercise(String)
    }
}
