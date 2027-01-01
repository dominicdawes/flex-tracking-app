import FlexCore
import Foundation
import GRDB
import Testing
@testable import FlexStore

@Test func theLibraryHasEveryPresetExercise() throws {
    let names = Set(try FlexStore.starterIds().keys)
    for preset in PlanPreset.all { #expect(preset.exerciseNames.subtracting(names).isEmpty, "\(preset.name)") }
    for ready in OnDemandWorkout.all { #expect(ready.exerciseNames.subtracting(names).isEmpty, "\(ready.exerciseNames.subtracting(names))") }
}

/// The handoff's check: an 8-week program shows every week in the plan calendar.
@Test func anEightWeekProgramShowsEveryWeek() throws {
    let store = try FlexStore.inMemory()
    let ids = Dictionary(uniqueKeysWithValues: try store.exercises().filter { $0.createdBy == .flex }.map { ($0.name, $0.id) })
    let base = PlanPreset.all[1].made(ids: ids), peak = PlanPreset.all[3].made(ids: ids)
    try store.save(base.routine, with: base.workouts)
    try store.save(peak.routine, with: peak.workouts)
    var active = base.routine
    active.isActive = true
    try store.save(active)
    let now = Date(), today = LocalDay(now, in: .current)
    var draft = ProgramDraft(start: now)
    draft.name = "Preseason"
    draft.plan(1...6, routineId: base.routine.id)
    draft.plan(7...8, routineId: peak.routine.id)
    draft.plan(7...8, phase: .peak)
    draft.target = draft.end()
    let program = draft.program
    try store.save(program)
    #expect(try store.programs() == [program])
    #expect(try store.routines().allSatisfy { !$0.isActive }, "Only one schedule at a time")
    let calendar = PlanCalendar(routines: try store.routines(), programs: try store.programs(), workouts: try store.workouts(), done: [], today: today)
    let days = calendar.weeksAhead(start: .monday).flatMap(\.self).filter { $0.day >= today && $0.day < today + 56 }
    #expect(days.count == 56 && days.flatMap(\.items).count == 6 * 4 + 2 * 3)
    #expect(days.filter(\.isTarget).map(\.day) == [today + 55] && days.last?.text.hasPrefix("Target date. ") == true)
    #expect(try store.watchPlan(settings: WatchSettings()).routine?.id == base.routine.id, "The Watch gets this week's routine")
    try store.save(active)
    #expect(try store.programs().first?.isActive == false)
    try store.deleteProgram(program.id)
    #expect(try store.programs().isEmpty && store.routines().count == 2)
}

@Test func movesGearAndRotationsSurviveAnExport() throws {
    let store = try FlexStore.inMemory()
    _ = try Sample.fill(store, sessions: 2)
    let workouts = try store.workouts(), today = LocalDay(.now, in: .current)
    let rotation = Routine(name: "AB", days: workouts.prefix(2).map { RoutineDay(weekday: 1, workoutId: $0.id) }, rotation: 4)
    try store.save(rotation)
    try store.save([PlanMove(workoutId: workouts[0].id, from: today, to: today + 1)])
    try store.save(Gym(name: "Garage", gear: GymGear(plates: GearSizes([4_500], unit: .lb), bars: [ExerciseBar(.barbell, weight: Weight(hundredths: 3_300, unit: .lb))])))
    try store.save(Equipment(kind: .machine, name: "Row", stack: GearSizes(text: "10-100 by 10, 115", unit: .lb)))
    var profile = try store.profile()
    profile.equipment = [.dumbbell]
    try store.save(profile)
    let archive = try store.exportArchive()
    #expect(archive.moves?.count == 1 && archive.routines.contains(rotation) && archive.equipment.contains { $0.stack?.sizes.last == 11_500 })
    let phone = try FlexStore.inMemory()
    try phone.restore(Archive(data: archive.encoded()))
    #expect(try phone.exportArchive() == archive)
    try phone.deleteWorkout(workouts[0].id)
    #expect(try phone.moves().isEmpty, "A move goes with its workout")
}

@Test func bestLiftsCanStopBeforeAWorkout() throws {
    let store = try FlexStore.inMemory()
    _ = try Sample.fill(store, sessions: 6)
    let sessions = try store.sessionSummaries().compactMap { try store.session($0.id) }
    let first = try #require(sessions.last), all = try store.bestLifts()
    #expect(!all.isEmpty)
    #expect(try store.bestLifts(before: first.start).isEmpty)
    #expect(try store.bestLifts(before: .distantFuture) == all)
}

/// The Watch follows a moved session, then a rotation, also before the iPhone has its workout.
@Test func theWatchFollowsMovesAndRotations() throws {
    let phone = try FlexStore.inMemory(), watch = try FlexStore(writer: DatabaseQueue(), addsLibrary: false)
    let ids = try FlexStore.starterIds(), today = LocalDay(.now, in: .current)
    let plans = PlanPreset.all[2].made(ids: ids).workouts
    for plan in plans { try phone.save(plan) }
    let day = (today + 3).weekday
    try phone.save(Routine(name: "Split", isActive: true, days: [RoutineDay(weekday: day, workoutId: plans[0].id)]))
    try phone.save([PlanMove]().moving(plans[0].id, from: today + 3, to: today))
    func send() throws { #expect(try watch.apply(phone.numbered(phone.watchPlan(settings: WatchSettings())))) }
    func week() throws -> [[String]] { try watch.weekAhead(from: today, workouts: watch.workouts()).days.map { $0.plans.map(\.name) } }
    try send()
    #expect(try week() == [["Full body A"], [], [], [], [], [], []])

    try phone.save(Routine(name: "ABC", isActive: true, days: plans.map { RoutineDay(weekday: 1, workoutId: $0.id) }, rotation: 3))
    try send()
    #expect(try week()[0] == ["Full body A"])
    var session = try #require(try watch.startSession(workoutId: plans[0].id, at: Date().addingTimeInterval(-3 * 86_400), owner: .watch))
    session.end = session.start + 3_000
    try watch.save(session)
    #expect(try week()[0] == ["Full body B"], "Without the iPhone")
    #expect(try phone.receive(session))
    try send()
    #expect(try week()[0] == ["Full body B"], "And counted once")
}

@Test func erasingLeavesOnlyTheLibrary() throws {
    let store = try FlexStore.inMemory()
    let archive = try Sample.fill(store, sessions: 6)
    var watch = try #require(archive.sessions.first)
    (watch.id, watch.owner, watch.blocks) = (UUID(), .watch, [])
    #expect(try store.receive(watch))
    try store.eraseAll()
    let empty = try store.exportArchive(), fresh = try FlexStore.inMemory().exportArchive()
    #expect(empty == fresh)
    #expect(try !store.receive(watch), "The Watch cannot bring it back")
    #expect(try store.sessionSummaries().isEmpty)
}

@Test func aChangeKeepsTheOrderPlansWereAddedIn() throws {
    let store = try FlexStore.inMemory(), names = ["B", "C", "A"]
    var workouts = names.map { Workout(name: $0) }
    for workout in workouts { try store.save(workout) }
    let routine = Routine(name: "Week", days: [])
    try store.save(routine)
    workouts[0].name = "Z"
    try store.save(workouts[0])
    #expect(try store.newestPlans() == [workouts[2].id, workouts[1].id, workouts[0].id, routine.id])
}
