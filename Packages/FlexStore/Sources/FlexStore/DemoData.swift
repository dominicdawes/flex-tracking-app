import FlexCore
import Foundation

extension FlexStore {
    /// A temporary database with fixed sample data, for screenshots and UI tests.
    public static func demo() throws -> FlexStore {
        let store = try inMemory()
        try store.fillWithDemoData()
        return store
    }

    public func fillWithDemoData() throws {
        let store = self
        let names = Dictionary(try store.exercises().map { ($0.name, $0.id) }, uniquingKeysWith: { first, _ in first })
        func block(_ type: BlockType, _ exercises: String...) throws -> Block {
            var block = Block(new: type)
            for name in exercises {
                guard let id = names[name] else { throw DemoError.missingExercise(name) }
                block.add(id)
            }
            return block
        }

        try store.save(Self.demoExercise)
        let date = Date(timeIntervalSince1970: 1_798_000_000)
        try store.save(Profile(name: "Alex", height: Height(tenths: 700, unit: .inches), goals: [.getStronger, .buildMuscle]))
        try store.save(BodyWeight(date: date, weight: Weight(hundredths: 17_850, unit: .lb)))
        try store.save(BodyFat(date: date, percent: 15))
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
        try store.save(Routine(
            name: "Upper lower 4", isActive: true, details: "Two upper days, two leg days and a circuit to finish the week.",
            days: [
                RoutineDay(weekday: 2, workoutId: upper.id), RoutineDay(weekday: 3, workoutId: legs.id),
                RoutineDay(weekday: 4, workoutId: nil), RoutineDay(weekday: 5, workoutId: upper.id),
                RoutineDay(weekday: 6, workoutId: legs.id), RoutineDay(weekday: 7, workoutId: circuit.id),
            ]
        ))
        // One past session, so "last time" has something to show.
        if var past = try store.startSession(workoutId: upper.id, at: date) {
            past.end = date + 3_300
            for (index, reps) in [10, 9, 8].enumerated() {
                past.blocks[1].exercises[0].sets.append(SetLog(
                    load: Load(parts: LoadParts(plates: 12_000, base: 1_500), unit: .lb), reps: reps,
                    completedAt: date + 900 + Double(index) * 150
                ))
            }
            try store.save(past)
        }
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
