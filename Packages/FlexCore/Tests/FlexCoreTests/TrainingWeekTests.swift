@testable import FlexCore
import Foundation
import Testing

private let sunday = LocalDay(number: 20_000).weekStart(firstWeekday: 1)

private func done(_ offset: Int, _ name: String = "Push") -> DoneWorkout {
    let start = Date(timeIntervalSince1970: Double((sunday + offset).number) * 86_400 + 43_200)
    return DoneWorkout(Session(name: name, start: start, end: start + 2_880, timeZone: "UTC", rpe: 8))!
}

private func week(_ offsets: [Int], today: Int) -> TrainingWeek {
    let past = (1...3).flatMap { [$0 * -7, $0 * -7 + 3] }
    return TrainingWeek(
        streak: Streak(sessionDays: (past + offsets).map { sunday + $0 }, goals: [], planned: 2, start: .sunday, today: sunday + today),
        done: (past + offsets).map { done($0) }
    )
}

@Test func aDoneWorkoutInAFewWords() {
    let one = done(1)
    #expect(one.minutes == 48 && one.day == sunday + 1)
    #expect(one.details(.rpe) == "48 min · RPE 8" && one.details(.rir) == "48 min · 2 RIR" && one.details(.hidden) == "48 min")
    #expect(DoneWorkout(Session(name: "Still running", start: .now)) == nil)
}

@Test func theWeekHoldsOnlyItsOwnDays() {
    let now = week([0, 1], today: 3)
    #expect(now.done.map(\.day) == [sunday, sunday + 1])
    let next = now.on(sunday + 8)
    #expect(next.done.isEmpty && next.streak.weeks == 4 && next.streak.days.isEmpty)
}

@Test func theWatchAddsItsOwnWorkoutsOnce() {
    let now = week([0], today: 1), mine = done(1, "Legs")
    let more = now.adding([mine, now.done[0]])
    #expect(more.done.map(\.name) == ["Push", "Legs"])
    #expect(more.streak.isMet && more.streak.weeks == 4 && now.streak.weeks == 3)
    #expect(more.adding([mine]) == more, "The iPhone may have counted it by now")
    #expect(more.adding([done(-3)]) == more, "Last week is over")
}

@Test func eachDaySaysWhatItIs() {
    let workout = Workout(name: "Legs")
    let routine = Routine(name: "Split", isActive: true, days: [2, 4, 5, 6].map { RoutineDay(weekday: $0, workoutId: workout.id) })
    let ahead = WeekAhead(from: sunday + 3, routine: routine, workouts: [workout])
    let days = week([1], today: 3).days(ahead: ahead, today: sunday + 3)
    #expect(days.map(\.state) == [.rest, .done, .rest, .today, .planned, .planned, .rest])
    #expect(days[4].plans.map(\.name) == ["Legs"] && days[0].plans.isEmpty)
}

@Test func activeRestIsNotAnEmptyDay() throws {
    let workout = Workout(name: "Legs")
    let routine = Routine(name: "Split", isActive: true, days: [RoutineDay(weekday: 2, workoutId: nil), RoutineDay(weekday: 4, workoutId: workout.id), RoutineDay(weekday: 5, workoutId: nil)])
    let ahead = WeekAhead(from: sunday + 3, routine: routine, workouts: [workout])
    let days = week([], today: 3).days(ahead: ahead, today: sunday + 3)
    #expect(days.map(\.isActiveRest) == [false, false, false, false, true, false, false], "A day that is over was only a rest")
    // The file of the watch face from an older version.
    let old = try JSONDecoder().decode(WeekAhead.Day.self, from: Data(#"{"day":\#(String(decoding: try JSONEncoder().encode(sunday), as: UTF8.self)),"plans":[]}"#.utf8))
    #expect(old.isActiveRest == nil && old.day == sunday)
}

@Test func everyEffortHasItsWords() {
    #expect(Effort.choices.map(Effort.step) == Array(0..<10) && Effort.groups.flatMap(\.self) == Array(0..<10))
    #expect(Set(Effort.choices.map(Effort.word)).count == 10 && Set(Effort.choices.map(Effort.repsLeft)).count == 10)
    #expect(Effort.step(0.5) == 0 && Effort.step(8.5) == 7 && Effort.word(10) == "All out")
}
