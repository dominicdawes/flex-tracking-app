import FlexCore
import Foundation
import Testing
@testable import FlexStore

private let start = Date(milliseconds: 1_798_400_000_123)

/// From a routine's rule to a target with a reason, on the iPhone and on the Watch.
@Test func aRuleSetsTheNextWorkout() throws {
    let store = try FlexStore.inMemory(), row = Exercise(name: "Row", defaultEquipment: .dumbbell), curl = Exercise(name: "Curl", defaultEquipment: .dumbbell, progression: ProgressionRule(.double))
    try store.save(row)
    try store.save(curl)
    let workout = Workout(name: "Pull", blocks: [row, curl].map { Block(exercises: [BlockExercise(exerciseId: $0.id, targets: [SetTarget(reps: 8), SetTarget(reps: 8)])]) })
    try store.save(workout)
    var routine = Routine(name: "Two days", isActive: true, days: [RoutineDay(weekday: 2, workoutId: workout.id)])
    try store.save(routine)

    func train(_ at: Date, reps: Int) throws {
        var session = try #require(try store.startSession(workoutId: workout.id, at: at))
        for block in session.blocks.indices {
            let load = session.blocks[block].exercises[0].targets[0].load ?? Weight(hundredths: 5_000, unit: .lb)
            session.blocks[block].exercises[0].sets = session.blocks[block].exercises[0].targets.map { SetLog(id: $0.id, load: Load(parts: LoadParts(perHand: load.hundredths, hands: 2), unit: .lb), reps: reps, completedAt: at) }
        }
        session.end = at + 3_600
        try store.save(session)
    }
    try train(start, reps: 8)
    let plain = try #require(try store.startSession(workoutId: workout.id, at: start + 86_400))
    #expect(plain.blocks[0].exercises[0].reason == nil && plain.blocks[0].exercises[0].targets[0].load == nil)
    #expect(plain.blocks[1].exercises[0].reason == "+1 rep: you hit 2 × 8 last time", "The exercise has a rule of its own")
    try store.deleteSession(plain.id)

    routine.progression = ProgressionRule(.linear)
    try store.save(routine)
    #expect(try store.routines().first?.progression == routine.progression)
    let next = try #require(try store.startSession(workoutId: workout.id, at: start + 86_400))
    #expect(next.blocks[0].exercises[0].targets.map(\.load) == [Weight(hundredths: 5_500, unit: .lb), Weight(hundredths: 5_500, unit: .lb)])
    #expect(next.blocks[0].exercises[0].reason == "+5 lb: you hit 2 × 8 last time")
    #expect(next.blocks[1].exercises[0].targets.map(\.reps) == [9, 9])
    #expect(try store.unfinishedSession() == next, "The reason is saved")
    try store.deleteSession(next.id)

    // Three misses, then the Watch must find the stall too.
    for miss in 1...3 { try train(start + Double(miss) * 86_400, reps: 5) }
    let phone = try #require(try store.startSession(workoutId: workout.id, at: start + 5 * 86_400))
    #expect(phone.blocks[0].exercises[0].reason == "−10%: 3 misses in a row at 55 lb")
    try store.deleteSession(phone.id)
    let watch = try FlexStore.inMemory()
    #expect(try watch.apply(store.numbered(store.watchPlan(settings: WatchSettings()))))
    let wrist = try #require(try watch.startSession(workoutId: workout.id, at: start + 5 * 86_400, owner: .watch))
    #expect(wrist.blocks.map { $0.exercises[0].reason } == phone.blocks.map { $0.exercises[0].reason })
    #expect(wrist.blocks.map { $0.exercises[0].targets.map(\.load) } == phone.blocks.map { $0.exercises[0].targets.map(\.load) })
}

@Test func recordsStopBeforeTheWorkout() throws {
    let store = try FlexStore.inMemory()
    try store.fillWithDemoData()
    let session = try #require(try store.sessions(from: LocalDay(number: 0), through: LocalDay(number: 1_000_000)).last { $0.end != nil }), ids = Set(session.blocks.flatMap(\.exercises).filter { exercise in exercise.sets.contains { $0.type != .warmUp } }.compactMap(\.exerciseId))
    #expect(try store.records(of: ids, before: .distantPast).isEmpty)
    #expect(try store.records(of: ids, before: .distantFuture).count == ids.count)
}

@Test func aPlanFileGoesFromOnePhoneToAnother() throws {
    let sender = try FlexStore.inMemory(), receiver = try FlexStore.inMemory()
    try sender.fillWithDemoData()
    try receiver.fillWithDemoData()
    let routines = try sender.routines(), routine = try #require(routines.first { !$0.workoutIds.isEmpty })
    let file = try PlanFile(data: PlanFile(routine, workouts: sender.workouts(), exercises: sender.exercises()).encoded())
    let before = try receiver.exportArchive()
    let copies = file.copies(library: before.exercises, takenRoutines: Set(before.routines.map(\.name)), takenPrograms: [])
    try receiver.save(copies)
    let after = try receiver.exportArchive()
    #expect(after.routines.count == before.routines.count + 1 && after.workouts.count == before.workouts.count + file.workouts.count)
    #expect(before.workouts.allSatisfy(after.workouts.contains) && before.exercises.allSatisfy(after.exercises.contains) && before.sessions == after.sessions)
    #expect(after.routines.filter(\.isActive).count == before.routines.filter(\.isActive).count)
}

@Test func theLibraryHasEveryLiftWithARatio() throws {
    let lifts = try FlexStore.starterLibrary().map { LiftBest(id: $0.id, name: $0.name, kilograms: 100) }
    #expect(StrengthBalance.tables(lifts, bodyWeight: Weight(hundredths: 8_000, unit: .kg)).map(\.rows.count) == [5, 6, 3, 5])
}

@Test func seasonPlansOnlyUseLibraryExercises() throws {
    let names = Set(try FlexStore.starterIds().keys)
    for plan in SeasonPlan.all { #expect(plan.exerciseNames.subtracting(names).isEmpty, "\(plan.name): \(plan.exerciseNames.subtracting(names))") }
}

@Test func anExerciseKeepsItsDescription() throws {
    let store = try FlexStore.inMemory()
    var jacks = Exercise(name: "Jibber Jacks", notes: "Down for 3 seconds.\nThen jump.")
    try store.save(jacks)
    #expect(try store.exercise(jacks.id)?.notes == jacks.notes)
    jacks.notes = nil
    try store.save(jacks)
    #expect(try store.exercise(jacks.id)?.notes == nil)
    // Files from before 0.19 have no such field.
    let old = try JSONDecoder().decode(Exercise.self, from: JSONEncoder().encode(jacks))
    #expect(old == jacks)
}
