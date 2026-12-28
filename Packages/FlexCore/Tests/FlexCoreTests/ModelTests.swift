import Foundation
import Testing
@testable import FlexCore

@Test func startingAWorkoutCopiesThePlan() throws {
    var press = Exercise(name: "Leg Press", muscles: [MuscleUse(.quadriceps, .primary)])
    var machine = Equipment(
        kind: .machine, brand: "Hammer Strength", name: "Leg Press",
        baseWeight: Weight(hundredths: 11_800, unit: .lb)
    )
    let target = SetTarget(reps: 8)
    let workout = Workout(name: "Legs", blocks: [Block(exercises: [
        BlockExercise(exerciseId: press.id, equipmentId: machine.id, targets: [target]),
        BlockExercise(exerciseId: UUID()),
    ])])
    let session = Session(
        starting: workout, exercises: [press.id: press], equipment: [machine.id: machine], at: Date()
    )
    press.name = "Renamed"
    machine.baseWeight = nil

    #expect(session.blocks[0].exercises.count == 1)
    let copy = try #require(session.blocks[0].exercises.first)
    #expect(copy.name == "Leg Press")
    #expect(copy.equipmentName == "Hammer Strength Leg Press")
    #expect(copy.equipmentBaseWeight?.text == "118")
    #expect(copy.muscles == [MuscleUse(.quadriceps, .primary)])
    #expect(copy.targets.map(\.reps) == [8])
    #expect(copy.targets[0].id != target.id)
}

@Test func archivesFromLaterVersionsAreRefused() throws {
    var archive = Archive()
    archive.formatVersion = Archive.currentVersion + 1
    let data = try archive.encoded()
    #expect(throws: Archive.ReadError.tooNew(Archive.currentVersion + 1)) { try Archive(data: data) }
}

@Test(arguments: ["", "hello", "[]", "{}", "{\"formatVersion\":0}"])
func otherFilesAreRefused(text: String) {
    #expect(throws: Archive.ReadError.notAnArchive) { try Archive(data: Data(text.utf8)) }
}

@Test func millisecondsAreExact() {
    for ms in [0, 1, 999, 1_766_876_400_123, 1_798_433_940_007, -1] as [Int64] {
        #expect(Date(milliseconds: ms).milliseconds == ms)
    }
}
