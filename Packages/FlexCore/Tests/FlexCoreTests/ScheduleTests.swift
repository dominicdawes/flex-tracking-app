@testable import FlexCore
import Foundation
import Testing

private let monday = LocalDay(number: 20_000).weekStart(firstWeekday: 2)
private let a = Workout(name: "A"), b = Workout(name: "B"), c = Workout(name: "C")

private func done(_ day: LocalDay, _ workout: Workout) -> SessionSummary {
    SessionSummary(id: UUID(), workoutId: workout.id, name: workout.name, day: day, activeSeconds: 3_000, sets: 10)
}

private let split = Routine(name: "Split", isActive: true, days: [(2, a), (4, b), (6, c)].map { RoutineDay(weekday: $0.0, workoutId: $0.1.id) })

private func calendar(_ moves: [PlanMove], today: LocalDay = monday, done: [SessionSummary] = [], routine: Routine = split, finished: [UUID] = []) -> PlanCalendar {
    PlanCalendar(routines: [routine], workouts: [a, b, c], done: done, moves: moves, finished: finished, today: today)
}

private func plan(_ calendar: PlanCalendar) -> [String] { calendar.week(of: monday, start: .monday).map { $0.items.map(\.name).joined(separator: "+") } }

@Test func movingOneSessionKeepsTheWeeklyPlan() {
    var moves: [PlanMove] = []
    #expect(plan(calendar(moves)) == ["A", "", "B", "", "C", "", ""])
    moves = moves.moving(b.id, from: monday + 2, to: monday + 1)
    #expect(plan(calendar(moves)) == ["A", "B", "", "", "C", "", ""])
    #expect(calendar(moves).day(monday + 9).items.map(\.name) == ["B"], "Next week is as planned")
    moves = moves.moving(b.id, from: monday + 1, to: monday + 4)
    #expect(moves.count == 1 && plan(calendar(moves)) == ["A", "", "", "", "C+B", "", ""], "Moving again keeps one move")
    #expect(calendar(moves).hasMoves(week: monday) && !calendar(moves).hasMoves(week: monday + 7))
    #expect(moves.moving(b.id, from: monday + 4, to: monday + 2).isEmpty, "Going back ends the move")
    #expect(moves.resetting(week: monday).isEmpty && moves.resetting(week: monday + 7) == moves)
    // Into next week: a reset of either week puts it back.
    let late = [PlanMove]().moving(c.id, from: monday + 4, to: monday + 8)
    #expect(late.resetting(week: monday + 7).isEmpty)
    // The plan's own day has passed, and the session still waits where it went.
    #expect(calendar(late, today: monday + 8).nextUp == .workout(c.id))
    #expect(calendar(late, today: monday + 8, done: [done(monday + 8, c)]).isDoneToday)
    // A workout that left the plan takes its move along.
    #expect(calendar([PlanMove(workoutId: UUID(), from: monday, to: monday + 1)]).day(monday + 1).items.isEmpty)
}

@Test func theAgendaCarriesMovesToTheWatch() {
    let moves = [PlanMove]().moving(b.id, from: monday + 2, to: monday + 1)
    let agenda = calendar(moves).agenda()
    #expect(agenda?.count == 14 && agenda?[1].workoutIds == [b.id] && agenda?[2].workoutIds == [])
    let week = WeekAhead(from: monday, routine: split, workouts: [a, b, c], agenda: agenda)
    #expect(week.days.map { $0.plans.map(\.name) } == [["A"], ["B"], [], [], ["C"], [], []])
    let later = WeekAhead(from: monday + 14, routine: split, workouts: [a, b, c], agenda: agenda)
    #expect(later.days[2].plans.map(\.name) == ["B"], "An old agenda gives way to the weekdays")
}

@Test func todayIsTheSameEverywhere() {
    #expect(calendar([]).nextUp == .workout(a.id) && !calendar([]).isDoneToday)
    #expect(calendar([], done: [done(monday, a)]).nextUp == .rest(isActive: false, next: b.id, weekday: 4))
    #expect(calendar([], done: [done(monday, a)]).isDoneToday)
    #expect(calendar([], done: [done(monday, c)]).nextUp == .workout(a.id), "Another workout does not replace the plan")
    #expect(calendar([], today: monday + 1).nextUp == .rest(isActive: false, next: b.id, weekday: 4))
}

@Test func aRotationGoesOnWithTheNextOneNotDone() {
    let order = [a, b, a, c]
    var routine = Routine(name: "ABAC", isActive: true, days: order.map { RoutineDay(weekday: 1, workoutId: $0.id) }, rotation: 3)
    #expect(routine.nextInRotation(after: []) == a.id && routine.nextInRotation(after: [a.id]) == b.id)
    #expect(routine.nextInRotation(after: [a.id, b.id, a.id]) == c.id, "The second A leads to C")
    #expect(routine.nextInRotation(after: [a.id, b.id, a.id, c.id]) == a.id)
    #expect(routine.nextInRotation(after: [a.id, UUID()]) == b.id, "Other workouts do not count")
    #expect(routine.nextInRotation(after: [a.id, c.id]) == a.id, "Out of turn, it goes on from there")
    #expect(routine.trainingDays == 3 && routine.weekSummary == "4 in rotation · 3 sessions a week")
    // It waits as long as it has to, and shows only today.
    let late = calendar([], today: monday + 20, routine: routine, finished: [a.id])
    #expect(late.nextUp == .workout(b.id) && late.day(monday + 21).items.isEmpty && late.agenda() == nil)
    let rested = calendar([], today: monday, done: [done(monday, b)], routine: routine, finished: [a.id, b.id])
    #expect(rested.nextUp == .rest(isActive: false, next: a.id, weekday: nil) && rested.isDoneToday)
    let watch = WeekAhead(from: monday, routine: routine, workouts: order, finished: [a.id])
    #expect(watch.days[0].plans.map(\.name) == ["B"] && watch.days.dropFirst().allSatisfy(\.plans.isEmpty))
    #expect(WeekAhead(from: monday, routine: routine, workouts: order, finished: [a.id, b.id], doneToday: [b.id]).days[0].plans.map(\.name) == ["B"])
    routine.days = []
    #expect(routine.nextInRotation(after: [a.id]) == nil)
}

@Test func aDraftCanBecomeARotation() {
    var draft = RoutineDraft()
    draft.routine.name = "ABC"
    draft.advance()
    draft.toggle(weekday: 3)
    draft.setRotation(true)
    draft.setRotationCount(3)
    #expect(draft.routine.isRotation && draft.routine.days.count == 3 && draft.routine.rotation == 3 && draft.canContinue)
    draft.advance()
    #expect(draft.currentDayName == "workout 1")
    draft.fill(with: a.id)
    draft.fill(with: b.id)
    draft.fill(with: c.id)
    #expect(draft.step == .arrange)
    draft.moveInRotation(at: 0, toOffset: 3)
    #expect(draft.routine.days.map(\.workoutId) == [b.id, c.id, a.id])
    draft.open(day: draft.routine.days[1].id)
    #expect(draft.currentDayName == "workout 2")
    draft.setRotation(false)
    #expect(draft.routine.days.map(\.weekday) == [2, 3, 4] && draft.routine.days.map(\.workoutId) == [b.id, c.id, a.id])
}

@Test func gearSizesCanBeUneven() throws {
    let dumbbells = try #require(GearSizes(text: "5-25 by 5, 30, 40–60 by 10", unit: .lb))
    #expect(dumbbells.sizes == [500, 1_000, 1_500, 2_000, 2_500, 3_000, 4_000, 5_000, 6_000])
    #expect(dumbbells.text == "5-30 by 5, 40-60 by 10" && GearSizes(text: dumbbells.text, unit: .lb) == dumbbells)
    #expect(dumbbells.turning(3_000, by: 1) == 4_000 && dumbbells.turning(3_500, by: 1) == 4_000 && dumbbells.turning(3_500, by: -1) == 3_000)
    #expect(dumbbells.turning(6_000, by: 1) == 6_000 && dumbbells.turning(500, by: -1) == 500 && dumbbells.turning(500, by: 3) == 2_000)
    #expect(dumbbells.fitting(3_500) == 3_000 && dumbbells.fitting(200) == 500)
    for bad in ["", "abc", "5-", "10-5 by 5", "5-50", "5 by 5", "5-50 by 0", "0", "1-2000 by 0.01"] { #expect(GearSizes(text: bad, unit: .lb) == nil, "\(bad)") }
    #expect(GearSizes(text: "12.5, 7", unit: .kg)?.text == "7, 12.5")
}

@Test func platesAndSuggestionsUseWhatTheGymHas() {
    let few = PlateMath.fewest(for: 5_700, unit: .lb, sizes: [4_500, 1_000])
    #expect(few.plates == [4_500, 1_000] && few.missing == 200, "The closest below")
    #expect(PlateMath.fewest(for: 6_000, unit: .lb).plates == [3_500, 2_500])
    #expect(PlateMath.fewest(for: 700, unit: .lb, sizes: [4_500]).plates.isEmpty)
    #expect(PlateMath.fewest(for: 3_300, unit: .lb, sizes: [1_100, 500]).plates == [1_100, 1_100, 1_100], "Odd plates")
    let gear = GymGear(plates: GearSizes([4_500, 2_500], unit: .lb), dumbbells: GearSizes([2_000, 3_000], unit: .lb), bars: [ExerciseBar(.barbell, weight: Weight(hundredths: 3_300, unit: .lb))])
    let barbell = LoadSetup(kind: .barbell, unit: .lb).fitted(to: gear, stack: nil)
    #expect(barbell.plates == [4_500, 2_500] && barbell.turning(10_000, by: 1) == 10_500)
    let dumbbell = LoadSetup(kind: .dumbbell, unit: .lb).fitted(to: gear, stack: nil)
    #expect(dumbbell.turning(2_000, by: 1) == 3_000)
    #expect(dumbbell.fitting(dumbbell.load(selected: Weight(hundredths: 2_500, unit: .lb)))?.selected.hundredths == 2_000)
    let kilograms = LoadSetup(kind: .barbell, unit: .kg).fitted(to: gear, stack: nil)
    #expect(kilograms.plates == PlateMath.sizes(.kg), "Pound plates say nothing about kilograms")
    #expect(gear.bar(for: nil)?.weight?.hundredths == 3_300 && gear.bar(for: ExerciseBar(.trapBar))?.weight == nil)
    let own = ExerciseBar(.barbell, weight: Weight(hundredths: 5_500, unit: .lb))
    #expect(gear.bar(for: own) == own)
}

@Test(arguments: Split.allCases)
func aGeneratedWeekUsesOnlyWhatTheUserHas(split: Split) throws {
    // Each name with the equipment its choice would need. Bodyweight ones are always there.
    let bodyweight: Set = ["Bodyweight Squat", "Butt Lift (Bridge)", "Bodyweight Walking Lunge", "Pushups", "Pullups", "Plank", "Inverted Row"]
    let library = PlanGenerator.exerciseNames.map { Exercise(name: $0, defaultEquipment: bodyweight.contains($0) ? .bodyweight : .barbell) }
    let ids = Dictionary(uniqueKeysWithValues: library.map { ($0.name, $0.id) }), names = Dictionary(uniqueKeysWithValues: library.map { ($0.id, $0.name) })
    for days in 1...7 {
        let full = PlanGenerator.workouts(for: split, days: days, equipment: nil, goals: [.getStronger], ids: ids, library: library)
        #expect(full.order.count == days && Set(full.order) == Set(full.workouts.map(\.id)))
        #expect(full.workouts.allSatisfy { $0.problem == nil && $0.createdBy == .user && $0.blocks.count >= 4 })
        #expect(Set(full.workouts.map(\.name)).count == full.workouts.count)
        for workout in full.workouts { #expect(Set(workout.blocks.map { $0.exercises[0].exerciseId }).count == workout.blocks.count, "No exercise twice") }
        let home = PlanGenerator.workouts(for: split, days: days, equipment: [], goals: [], ids: ids, library: library)
        let used = home.workouts.flatMap(\.blocks).flatMap(\.exercises).compactMap { names[$0.exerciseId] }
        #expect(!used.isEmpty && Set(used).isSubset(of: bodyweight))
    }
    #expect(Split.suggested(days: 3) == .fullBody && Split.suggested(days: 4) == .upperLower && Split.suggested(days: 6) == .pushPullLegs)
}
