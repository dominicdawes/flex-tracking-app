import FlexCore
import Foundation

extension FlexStore {
    /// A temporary database with fixed sample data, for screenshots and UI tests.
    public static func demo() throws -> FlexStore {
        let store = try inMemory()
        let names = Dictionary(try store.exercises().map { ($0.name, $0.id) }, uniquingKeysWith: { first, _ in first })
        func block(_ type: BlockType, _ exercises: String...) throws -> Block {
            var block = Block(new: type)
            for name in exercises {
                guard let id = names[name] else { throw DemoError.missingExercise(name) }
                block.add(id)
            }
            return block
        }

        try store.save(demoExercise)
        let date = Date(timeIntervalSince1970: 1_798_000_000)
        try store.save(Profile(name: "Alex", height: Height(tenths: 700, unit: .inches), goals: [.getStronger, .buildMuscle]))
        try store.save(BodyWeight(date: date, weight: Weight(hundredths: 17_850, unit: .lb)))
        try store.save(BodyFat(date: date, percent: 15))
        var press = try block(.straight, "Barbell Bench Press - Medium Grip")
        for index in press.exercises[0].targets.indices {
            press.exercises[0].targets[index].load = Weight(hundredths: 18_500, unit: .lb)
        }
        press.exercises[0].targets.insert(
            SetTarget(type: .warmUp, reps: 12, load: Weight(hundredths: 9_500, unit: .lb)), at: 0
        )
        try store.save(Workout(name: "Push and pull", blocks: [
            press,
            block(.superset, "Seated Cable Rows", "Face Pull"),
            block(.tabata, "Burpees"),
        ]))
        try store.save(Workout(name: "Leg day", blocks: [
            block(.pyramid, "Barbell Squat"),
            block(.triSet, "Romanian Deadlift", "Lying Leg Curls", "Plank"),
        ]))
        try store.save(Workout(name: "Hyrox stations", blocks: [block(.hyrox, "Sled Push", "Farmer's Walk")]))
        return store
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
