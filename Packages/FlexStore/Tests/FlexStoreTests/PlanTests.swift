import FlexCore
import Foundation
import Testing
@testable import FlexStore

@Test func theLibraryHasEveryPresetExercise() throws {
    let names = Set(try FlexStore.starterIds().keys)
    for preset in PlanPreset.all { #expect(preset.exerciseNames.subtracting(names).isEmpty, "\(preset.name)") }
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
