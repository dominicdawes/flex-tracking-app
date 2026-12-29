import FlexCore
import Foundation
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

@Test func demoHistoryFillsTheGridAndTheList() throws {
    let store = try FlexStore.demo()
    let days = try store.trainedDays()
    let newest = try #require(days.keys.max())
    #expect(LocalDay(.now, in: .current) - newest == 6)
    #expect(days.count > 60)
    let all = try store.sessionSummaries(limit: 1_000)
    #expect(all.count == days.values.reduce(0, +) && all.first?.name == "Push and pull" && all.first?.sets == 3)
    #expect(all.map(\.day) == all.map(\.day).sorted(by: >))
    #expect(try store.sessionSummaries(skip: 10, limit: 5) == Array(all[10..<15]))
    #expect(try store.sessionSummaries(on: newest) == [all[0]])
    #expect(try store.sessionSummaries(on: newest + 1).isEmpty)
    #expect(all.allSatisfy { $0.sets > 0 && $0.activeSeconds > 300 })
}

@Test func anUnfinishedWorkoutIsNotHistory() throws {
    let store = try FlexStore.demo()
    let count = try store.sessionSummaries(limit: 1_000).count, days = try store.trainedDays()
    let workout = try #require(try store.workouts().first)
    _ = try store.startSession(workoutId: workout.id, at: .now)
    #expect(try store.sessionSummaries(limit: 1_000).count == count)
    #expect(try store.trainedDays() == days)
}

/// The rules find a set by its planned set. Without that link every set is a miss.
@Test func demoHistoryIsTiedToItsPlan() throws {
    let store = try FlexStore.demo()
    for summary in try store.sessionSummaries(limit: 20) {
        let session = try #require(try store.session(summary.id))
        for exercise in session.blocks.flatMap(\.exercises) {
            #expect(Set(exercise.sets.map(\.id)).isSubset(of: Set(exercise.targets.map(\.id))), "\(summary.name)")
        }
    }
}
