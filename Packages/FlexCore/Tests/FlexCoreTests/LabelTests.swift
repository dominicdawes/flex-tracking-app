import FlexCore
import Testing

@Test func titlesAreUniqueAndReadable() {
    let groups = [
        Muscle.allCases.map(\.title), ExerciseCategory.allCases.map(\.title), EquipmentKind.allCases.map(\.title),
        BlockType.allCases.map(\.title), SetType.allCases.map(\.title), MovementPattern.allCases.map(\.title),
        MuscleRole.allCases.map(\.title), WorkoutType.allCases.map(\.title), Goal.allCases.map(\.title),
    ]
    for titles in groups {
        #expect(Set(titles).count == titles.count)
        #expect(titles.allSatisfy { $0.first?.isUppercase == true })
    }
}

@Test func searchIgnoresCaseAccentsAndOrder() {
    let exercise = Exercise(name: "Développé Barbell Press")
    #expect(exercise.matches("press developpe"))
    #expect(exercise.matches(""))
    #expect(!exercise.matches("press row"))
}

@Test func musclesCycleThroughRoles() {
    var exercise = Exercise(name: "Grant Rows")
    exercise.cycle(.lats)
    #expect(exercise.role(of: .lats) == .primary)
    exercise.cycle(.lats)
    #expect(exercise.muscles(.secondary) == [.lats])
    exercise.cycle(.lats)
    #expect(exercise.muscles(.auxiliary) == [.lats])
    exercise.cycle(.lats)
    #expect(exercise.muscles.isEmpty)
}

@Test func durationsAndSummariesReadWell() {
    #expect([45, 120, 90].map(durationText) == ["45 s", "2 min", "1 min 30 s"])
    var block = Block(new: .straight)
    block.add(Exercise(name: "Row").id)
    #expect(Workout(name: "A", blocks: [block]).summary == "1 block · 1 exercise")
    #expect(Workout(name: "B").summary == "0 blocks · 0 exercises")
}

@Test(arguments: DetailScreen.allCases)
func detailScreensOpenInWorkouts(screen: DetailScreen) {
    let options = LaunchOptions(arguments: ["FLEX", "-FLEXScreen", screen.rawValue])
    #expect(options.detail == screen && options.initialTab == .workouts)
}
