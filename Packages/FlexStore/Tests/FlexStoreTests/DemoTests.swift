import FlexCore
import Testing
@testable import FlexStore

@Test func demoWorkoutsAreReadyToUse() throws {
    let workouts = try FlexStore.demo().workouts()
    #expect(workouts.count == 3)
    #expect(workouts.allSatisfy { $0.problem == nil })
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
