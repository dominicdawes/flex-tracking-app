import FlexCore
import Testing
@testable import FlexStore

@Test func demoWorkoutsAreReadyToUse() throws {
    let store = try FlexStore.demo()
    let workouts = try store.workouts()
    #expect(workouts.count == 4)
    #expect(workouts.allSatisfy { $0.problem == nil })
    let routine = try #require(store.routines().first)
    #expect(routine.isActive && routine.trainingDays == 5)
    let rows = try #require(store.exercises(search: "Seated Cable Rows").first)
    let last = try #require(try store.lastPerformance(of: rows.id))
    #expect(Block(quickAdding: rows.id, last: last.exercise).exercises[0].summary == "10, 9, 8")
}

@Test func demoLeavesGrantRowsForTheUser() throws {
    #expect(try FlexStore.demo().exercises(search: "Grant Rows").isEmpty)
}

@Test func demoHasAFilledInProfile() throws {
    let store = try FlexStore.demo()
    #expect(try store.profile().name == "Alex")
    #expect(try store.bodyWeights().last?.weight.text == "178.5")
    #expect(try store.bodyFats().count == 1)
}
