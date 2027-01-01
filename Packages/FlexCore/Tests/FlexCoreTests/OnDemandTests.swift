@testable import FlexCore
import Foundation
import Testing

private let ids = Dictionary(uniqueKeysWithValues: Set(OnDemandWorkout.all.flatMap(\.exerciseNames)).map { ($0, UUID()) })

@Test func everyOnDemandWorkoutIsReadyToUse() {
    for ready in OnDemandWorkout.all {
        let workout = ready.made(ids: ids)
        #expect(workout.problem == nil && workout.id == ready.id && workout.createdBy == .flex && !workout.notes.isEmpty, "\(workout.name)")
        for block in workout.blocks where block.type.usesRounds {
            #expect(block.exercises.allSatisfy { $0.targets.count == block.rounds }, "\(workout.name): one target a round")
        }
        #expect(workout.length.seconds > 180 && workout.length.seconds < 3_600, "\(workout.name): \(workout.length.seconds)")
        if ready.group == .short { #expect(workout.length.seconds <= 1_200, "\(workout.name): \(workout.length.seconds)") }
    }
    #expect(Set(OnDemandWorkout.all.map(\.id)).count == OnDemandWorkout.all.count)
    #expect(Set(OnDemandWorkout.all.map(\.group)) == Set(OnDemandWorkout.Group.allCases), "No empty kind")
}

@Test func theMixIsHalfTheUsersOwn() {
    let a = Workout(name: "A"), b = Workout(name: "B"), c = Workout(name: "C", favoritedAt: .now), ready = OnDemandWorkout.all
    let mix = WorkoutShelf.mixed(4, saved: [a, b, c], done: [b.id, UUID()])
    #expect(mix == [b.id, ready[0].id, c.id, ready[3].id], "Done, then a favorite, between two kinds of ready-made ones")
    #expect(WorkoutShelf.mixed(5, saved: [a, b, c], done: [b.id]) == [b.id, ready[0].id, c.id, ready[3].id, a.id])
    let added = WorkoutShelf.mixed(4, saved: [a, b, c], done: [b.id], added: [b.id, a.id, c.id])
    #expect(added == [b.id, ready[0].id, a.id, ready[3].id], "The newest one not done yet comes before a favorite")
    #expect(WorkoutShelf.mixed(4, saved: [a, b, c], done: [b.id], lead: a.id).first == a.id, "Just made")
    #expect(WorkoutShelf.mixed(4, saved: [], done: []).count == 4, "A new user sees only ready-made ones")
    #expect(WorkoutShelf.mixed(3, saved: [a, b, c], done: [], ready: []).count == 3)
}

@Test func aReadyMadeWorkoutIsNeverListedTwice() {
    let done = OnDemandWorkout.all[0].made(ids: ids)
    let mix = WorkoutShelf.mixed(8, saved: [done], done: [done.id])
    #expect(mix.first == done.id && Set(mix).count == 8)
}

@Test func saysHowLongAgo() {
    let today = LocalDay(.now, in: .current)
    #expect([0, 1, 6, 13, 14, 30].map { (today - $0).ago(from: today) } == ["today", "yesterday", "6 days ago", "13 days ago", "2 weeks ago", "4 weeks ago"])
}
