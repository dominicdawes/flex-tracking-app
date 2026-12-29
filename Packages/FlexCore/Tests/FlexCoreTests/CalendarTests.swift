@testable import FlexCore
import Foundation
import Testing

private let monday = LocalDay(number: 20_000).weekStart(firstWeekday: 2)
private let push = Workout(name: "Push day"), legs = Workout(name: "Leg day")

private func routine(_ days: [(Int, UUID?)], isActive: Bool = true) -> Routine {
    Routine(name: "Split", isActive: isActive, days: days.map { RoutineDay(weekday: $0.0, workoutId: $0.1) })
}

private func done(_ day: LocalDay, _ workout: Workout) -> SessionSummary {
    SessionSummary(id: UUID(), workoutId: workout.id, name: workout.name, day: day, activeSeconds: 3_000, sets: 10)
}

@Test func theCalendarShowsWhatWasDoneAndWhatIsPlanned() {
    let split = routine([(2, push.id), (4, legs.id), (4, push.id), (5, nil)]) // Monday, Wednesday twice, Thursday
    let calendar = PlanCalendar(routines: [split], workouts: [push, legs], done: [done(monday, push), done(monday + 2, legs)], today: monday + 2)
    let week = calendar.week(of: monday + 6, start: .monday)
    #expect(week.map(\.marks) == [[.done], [.rest], [.done, .planned], [.rest], [.rest], [.rest], [.rest]])
    #expect(week[2].text == "Leg day, done. Push day, planned", "The one that was done is not planned again")
    #expect(week[3].text == "Active rest" && week[1].text == "Rest")
    #expect(calendar.day(monday - 7).marks == [.rest], "The past never shows a plan")
    #expect(calendar.day(monday + 7).text == "Push day, planned")
    #expect(calendar.stage(on: monday) == nil && calendar.weeksAhead(start: .monday).count == 4 && calendar.name == "Split")
    #expect(PlanCalendar.progress(of: week) == "2 of 3 sessions done" && PlanCalendar.progress(of: []) == nil)
    #expect(PlanCalendar(routines: [], workouts: [], done: [], today: monday).day(monday).marks == [.rest])
}

@Test func aProgramShowsEveryWeekToItsEnd() {
    let build = routine([(2, push.id)], isActive: false), peak = routine([(2, legs.id)], isActive: false)
    let program = Program(
        name: "Preseason", isActive: true, startDate: Date(timeIntervalSince1970: Double(monday.number) * 86_400 + 3_600),
        phases: [
            ProgramPhase(type: .build, weeks: (1...6).map { ProgramWeek(number: $0, routineId: build.id) }),
            ProgramPhase(type: .peak, weeks: (7...8).map { ProgramWeek(number: $0, routineId: peak.id) }),
        ]
    )
    let calendar = PlanCalendar(routines: [routine([(3, push.id)]), build, peak], programs: [program], workouts: [push, legs], done: [], today: monday + 15, timeZone: .gmt)
    #expect(calendar.stage(on: monday + 15)?.text == "Week 3 of 8")
    #expect(calendar.stage(on: monday + 55)?.phase == .peak && calendar.stage(on: monday + 56) == nil && calendar.stage(on: monday - 1) == nil)
    let weeks = calendar.weeksAhead(start: .monday)
    #expect(weeks.count == 6 && weeks.last?[0].text == "Leg day, planned")
    #expect(weeks[0][0].marks == [.rest] && weeks[1][0].text == "Push day, planned")
    #expect(calendar.day(monday + 56).marks == [.rest])
}

@Test(arguments: [WeekStart.sunday, .monday])
func monthsAreWholeWeeks(start: WeekStart) {
    var grid = MonthGrid(containing: LocalDay(number: 19_782), start: start) // February 29, 2024
    #expect(grid.first == LocalDay(number: 19_754) && grid.contains(LocalDay(number: 19_782)) && !grid.contains(LocalDay(number: 19_783)))
    let first = grid
    for _ in 0..<30 {
        #expect(grid.days.count % 7 == 0 && grid.days[0].weekday == start.weekday)
        #expect(grid.days[0] <= grid.first && grid.days[6] >= grid.first)
        let next = grid.moved(by: 1, start: start)
        #expect(grid.contains(next.first - 1) && grid.days.last! >= next.first - 1)
        grid = next
    }
    #expect(grid.moved(by: -30, start: start) == first)
}

private let start = Date(timeIntervalSince1970: 1_700_000_000)

private func lifted() -> Session {
    let sets = [600.0, 1_200, 2_400].map { SetLog(load: Load(Weight(hundredths: 10_000, unit: .lb)), reps: 5, completedAt: start + $0) }
    return Session(
        name: "Push day", start: start, end: start + 3_600, pauses: [Pause(start: start + 1_800, end: start + 2_100)], timeZone: "GMT",
        blocks: [SessionBlock(exercises: [SessionExercise(name: "Bench", sets: sets)])]
    )
}

@Test func movingAWorkoutMovesItsSets() {
    var edit = SessionEdit(lifted())
    #expect(!edit.hasChanges && edit.result == lifted().keepingIds(of: edit.session) && edit.minutes == 55)
    edit.start = start - 86_400
    let moved = edit.result
    #expect(moved.localDay == edit.session.localDay - 1 && moved.activeSeconds == 3_300 && moved.revision == 2)
    #expect(moved.allSets.map { $0.completedAt.timeIntervalSince(moved.start) } == [600, 1_200, 2_400])
    edit.minutes = 110
    #expect(edit.result.activeSeconds == 6_600)
    #expect(edit.result.allSets.map { $0.completedAt.timeIntervalSince(edit.start) } == [1_200, 2_400, 4_800])
    #expect(edit.problem(at: start + 9_000) == nil && edit.problem(at: edit.start) == "The workout must end before now.")
}

extension Session {
    fileprivate func keepingIds(of other: Session) -> Session { other }
}

@Test func correctingSetsKeepsTheRest() throws {
    var edit = SessionEdit(lifted())
    let ids = edit.session.allSets.map(\.id), exercise = try #require(edit.session.blocks.first?.exercises.first)
    edit.change(ids[1]) { $0.reps = 6 }
    edit.change(ids[0]) { $0.reps = 5 }
    edit.delete(set: ids[2])
    edit.addSet(to: exercise.id)
    let sets = edit.result.allSets
    #expect(sets.map(\.reps) == [5, 6, 6] && sets.map(\.revision) == [1, 2, 1], "Only the changed set gets a new revision")
    #expect(sets[2].load == sets[1].load && sets[2].id != ids[1] && Set(sets.map(\.id)).count == 3)
    edit.add(Exercise(name: "Row"))
    #expect(edit.result.blocks.count == 2 && edit.problem(at: .now) == nil)
    edit.change(sets[0].id) { $0.reps = 0 }
    #expect(edit.problem(at: .now)?.hasPrefix("Every set") == true)
    edit.delete(exercise: exercise.id)
    #expect(edit.result.blocks.count == 1)
    edit.name = "  "
    #expect(edit.problem(at: .now) == "Give the workout a name.")
}

@Test func aWorkoutDoneOnPaperStartsFilledIn() {
    let bench = Exercise(name: "Bench")
    let plan = Workout(name: "Push", blocks: [Block(exercises: [
        BlockExercise(exerciseId: bench.id, targets: [SetTarget(reps: 5, load: Weight(hundredths: 13_500, unit: .lb)), SetTarget(seconds: 40)]),
    ])])
    let live = LiveWorkout(Session(starting: plan, exercises: [bench.id: bench], equipment: [:], at: start))
    let edit = SessionEdit(logging: live, minutes: 40) { live.setup($0, kind: .barbell, unit: .lb) }
    let done = edit.result
    #expect(done.allSets.map(\.text) == ["135 lb × 5 reps", "40 s"])
    #expect(done.allSets.map(\.completedAt) == [start + 1_200, start + 2_400] && done.end == start + 2_400)
    #expect(edit.isNew && edit.hasChanges && done.revision == 1)
}
