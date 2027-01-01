import FlexCore
import Foundation
import Testing

@Test func titlesAreUniqueAndReadable() {
    let groups = [
        Muscle.allCases.map(\.title), ExerciseCategory.allCases.map(\.title), EquipmentKind.allCases.map(\.title),
        BlockType.allCases.map(\.title), SetType.allCases.map(\.title), MovementPattern.allCases.map(\.title),
        MuscleRole.allCases.map(\.title), MusclePart.allCases.map(\.title), WorkoutType.allCases.map(\.title), Goal.allCases.map(\.title),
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

@Test func aBikeIsFoundByItsOtherNames() {
    let bike = Exercise(name: "Fan Bike"), crunch = Exercise(name: "Bicycle Crunch")
    for search in ["air bike", "Assault bike", "echo", "fan"] {
        #expect(bike.matches(search))
        #expect(!crunch.matches(search))
    }
    #expect(crunch.matches("bicycle") && !bike.matches("crunch"))
    let matcher = ExerciseMatcher([bike, crunch])
    #expect(matcher.match("Air Bike")?.id == bike.id && matcher.match("Bicycle Crunch")?.id == crunch.id)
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

@Test func partsNarrowAMuscle() throws {
    var exercise = Exercise(name: "Leg Raise")
    exercise.toggle(.lowerAbs)
    #expect(exercise.muscles == [MuscleUse(.abdominals, .primary, parts: [.lowerAbs])])
    exercise.toggle(.upperAbs)
    #expect(exercise.muscleTitles(.primary) == ["Upper abs, Lower abs"])
    exercise.cycle(.abdominals)
    #expect(exercise.muscles == [MuscleUse(.abdominals, .secondary, parts: [.upperAbs, .lowerAbs])], "A new role keeps the parts")
    #expect(exercise.muscles[0].covers(.lowerAbs) && !exercise.muscles[0].covers(.obliques) && !exercise.muscles[0].covers(nil))
    exercise.toggle(.obliques)
    #expect(exercise.muscles[0].parts.isEmpty, "Every part is the whole muscle")
    #expect(exercise.muscles[0].covers(.obliques) && exercise.muscles[0].covers(nil))

    exercise.muscles = [MuscleUse(.shoulders, .primary, parts: [.rearDelts])]
    exercise.useWhole(.shoulders)
    #expect(Muscle.shoulders.generalTitle == "Deltoids (general)")
    #expect(Muscle.shoulders.parts.allSatisfy(exercise.muscles[0].covers), "General lights up the front, side and rear")

    // Files from before parts have no such field.
    let old = try JSONDecoder().decode(MuscleUse.self, from: Data(#"{"muscle":"lats","role":"primary"}"#.utf8))
    #expect(old == MuscleUse(.lats, .primary))
}

@Test func durationsAndSummariesReadWell() {
    #expect([45, 120, 90].map(durationText) == ["45 s", "2 min", "1 min 30 s"])
    var block = Block(new: .straight)
    block.add(Exercise(name: "Row").id)
    #expect(Workout(name: "A", blocks: [block]).summary == "1 block · 1 exercise")
    #expect(Workout(name: "B").summary == "0 blocks · 0 exercises")
}

@Test(arguments: DetailScreen.allCases)
func detailScreensOpenInTheirTab(screen: DetailScreen) {
    let options = LaunchOptions(arguments: ["FLEX", "-FLEXScreen", screen.rawValue])
    let dash: [DetailScreen] = [.startMenu, .streakWin, .greeting, .streak, .muscles, .musclesFemale, .trainingLoad, .loadWarning, .loadAdvice, .bodyWeight, .weightGoal, .lifts, .strengthBalance]
    let tab: AppTab = [.session, .story, .editSession, .share, .sharePlace, .shareMuscles, .shareStickers, .storyCamera, .logsMonth, .searchNotes].contains(screen) ? .logs : screen == .musicApps ? .music : [.quickIntervals, .quickSprints].contains(screen) ? .start : dash.contains(screen) ? .dash : .workouts
    #expect(options.detail == screen && options.initialTab == tab)
}
