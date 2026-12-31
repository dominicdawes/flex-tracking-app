@testable import FlexCore
import Foundation
import Testing

private let sunday = LocalDay(number: 20_000).weekStart(firstWeekday: 1)

private func streak(_ offsets: [Int], planned: Int = 2, goals: [WeeklyGoal] = [], today: Int) -> Streak {
    Streak(sessionDays: offsets.map { sunday + $0 }, goals: goals, planned: planned, start: .sunday, today: sunday + today)
}

/// Two sessions in each of `count` weeks before this one.
private func full(_ count: Int, before week: Int = 0) -> [Int] { (1...count).flatMap { [(week - $0) * 7, (week - $0) * 7 + 3] } }

@Test func streaksSurviveRestDays() {
    #expect(streak(full(2), today: 0).weeks == 2, "This week has just started")
    #expect(streak(full(2) + [0, 1], today: 3).weeks == 3)
    #expect(streak([-14, -10, -7], today: 0).weeks == 0, "Last week was missed")
    #expect(streak([0, 1, 5], today: 1).weeks == 1, "A later session is ignored")
    #expect(streak([0, 0], today: 0).weeks == 1, "Two sessions on one day both count")
    #expect(streak([], today: 0).weeks == 0)
    #expect(streak([], today: 0).mood(on: sunday) == .none)
}

@Test func onlyOneSessionWinsTheWeek() {
    let won = streak(full(3) + [0, 1], today: 1)
    #expect(won.isWon(by: sunday + 1) && won.weeks == 4 && won.earnsAFreeze)
    #expect(!streak(full(3) + [0], today: 0).isWon(by: sunday), "Not done yet")
    #expect(!streak(full(3) + [0, 1, 2], today: 2).isWon(by: sunday + 2), "It was done before")
    #expect(!won.isWon(by: sunday - 1), "A workout from last week does not win this one")
    #expect(streak([0, 0], today: 0).isWon(by: sunday), "Two sessions on one day")
    #expect(!streak(full(2) + [0, 1], today: 1).earnsAFreeze && !streak(full(11) + [0, 1], today: 1).earnsAFreeze, "Not in week 3, and not with two already")
}

@Test func fourWeeksEarnAFreezeAndAMissedWeekUsesIt() {
    #expect(streak(full(3), today: 0).freezes == 0)
    #expect(streak(full(4), today: 0).freezes == 1)
    #expect(streak(full(12), today: 0).freezes == 2, "Never more than two")
    let saved = streak(full(4, before: -1), today: 0) // nothing last week
    #expect(saved.weeks == 4 && saved.freezes == 0 && saved.usedFreeze)
    let lost = streak(full(4, before: -2), today: 0) // nothing for two weeks
    #expect(lost.weeks == 0 && lost.freezes == 0 && !lost.usedFreeze)
}

@Test func aHarderPlanKeepsTheWeeksAlreadyEarned() {
    let goals = [WeeklyGoal(from: sunday - 700, sessions: 2), WeeklyGoal(from: sunday, sessions: 5)]
    #expect(streak(full(3), planned: 5, goals: goals, today: 0).weeks == 3)
    #expect(streak(full(3), planned: 5, today: 0).weeks == 0)
    let first = [WeeklyGoal]().following(2, week: sunday) ?? []
    let changed = first.following(5, week: sunday) ?? []
    #expect(streak(full(3), planned: 5, goals: changed, today: 0).weeks == 3, "Changed in the week FLEX first saw a goal")
    #expect(goals.following(5, week: sunday + 7) == nil)
    #expect(goals.following(4, week: sunday)?.map(\.sessions) == [2, 4], "Two changes in one week count as one")
}

@Test func theWidgetKnowsWhenAStreakIsInDanger() {
    let open = streak(full(3), today: 0)
    #expect(open.mood(on: sunday) == .going)
    #expect(open.mood(on: sunday + 4) == .going, "Three days left for two sessions")
    #expect(open.mood(on: sunday + 5) == .danger)
    #expect(open.detail(on: sunday + 5) == "2 more sessions by Saturday")
    #expect(open.detail(on: sunday + 6) == "It ends today")
    let one = streak(full(3) + [1], today: 1)
    #expect(one.mood(on: sunday + 5) == .going && one.mood(on: sunday + 6) == .danger)
    #expect(one.detail(on: sunday + 6) == "1 more session today")
    #expect(streak(full(3) + [1, 5], today: 5).mood(on: sunday + 6) == .safe, "It changes back after a session")
    #expect(streak(full(3) + [5], today: 5).mood(on: sunday + 5) == .danger, "Today already has its session")
}

@Test func theWidgetMovesToTheNextWeekByItself() {
    let met = streak(full(3) + [0, 1], today: 1).on(sunday + 8)
    #expect(met.weeks == 4 && met.freezes == 1 && met.days.isEmpty && met.needed == 2)
    let missed = streak(full(3), today: 1).on(sunday + 8)
    #expect(missed.weeks == 0)
    #expect(streak(full(4), today: 1).on(sunday + 7).usedFreeze)
}

@Test func progressPicksTheBestSetOfEachPeriod() {
    let today = LocalDay(number: 20_000)
    func set(_ ago: Int, _ kilograms: Double?, _ reps: Int) -> ExerciseSet { ExerciseSet(day: today - ago, kilograms: kilograms, reps: reps) }
    let sets = [set(0, 100, 5), set(0, 110, 1), set(1, 90, 10), set(400, 60, 10), set(2, nil, 20)]
    func values(_ metric: ProgressMetric, _ period: ProgressPeriod) -> [Double] {
        Training.progress(sets, metric, by: period, start: .monday, today: today).map(\.value)
    }
    #expect(values(.topSet, .day) == [90, 110])
    let epley = 100 * (1 + 5.0 / 30)
    #expect(values(.oneRepMax, .day) == [120, epley])
    #expect(values(.volume, .day) == [900, 610])
    #expect(values(.volume, .year).reduce(0, +) == 2_110, "A year shows everything")
    #expect(values(.reps, .day) == [20, 10, 5])
    #expect(ProgressMetric.useful(for: [set(0, nil, 12)]) == [.reps])
    #expect(ProgressMetric.useful(for: sets) == [.topSet, .oneRepMax, .volume, .reps])
    let month = ProgressPeriod.month.start(of: LocalDay(number: 20_000), firstWeekday: 2)
    #expect(month == LocalDay(number: 19_997), "October 1, 2024")
}

@Test func musclesShowVolumeTirednessAndGaps() {
    let today = LocalDay(number: 20_000), now = Date(timeIntervalSince1970: 20_000 * 86_400 + 43_200)
    func done(_ ago: Int, _ muscle: Muscle, kilograms: Double? = 100, count: Int = 5) -> [DatedSet] {
        (0..<count).map { _ in
            DatedSet(day: today - ago, set: WorkingSet(completedAt: now - Double(ago) * 86_400, kilograms: kilograms, reps: 10, rpe: 9, muscles: [MuscleUse(muscle, .primary), MuscleUse(.triceps, .secondary)]))
        }
    }
    let sets = done(0, .chest) + done(8, .quadriceps) + done(83, .calves) + done(84, .biceps)
    let stats = MuscleStats(sets, lastTrained: [.chest: today, .triceps: today, .quadriceps: today - 8, .calves: today - 83], today: today, now: now)
    #expect(stats.volume == [.chest: 5_000, .triceps: 2_500])
    #expect(stats.sets == [.chest: 5, .triceps: 2.5])
    #expect(stats.weeklySets[.quadriceps]?.last == 0 && stats.weeklySets[.quadriceps]?[10] == 5)
    #expect(stats.weeklySets[.calves]?.first == 5 && stats.weeklySets[.biceps] == nil, "Only the past 12 weeks")
    #expect(stats.ranked(.volume) == [.chest, .triceps])
    #expect(stats.map(.volume).first { $0.muscle == .chest }?.role == .primary)
    #expect(stats.tiredness(.chest) == "Very tired" && stats.tiredness(.calves) == "Fresh")
    #expect(stats.map(.untrained).first { $0.muscle == .quadriceps }?.role == .secondary)
    #expect(!stats.map(.untrained).contains { $0.muscle == .chest })
    #expect(stats.daysSince(.biceps) == nil && stats.lastTrainedText(.biceps) == "Never")
    let chartEnd = stats.dailyFatigue[.chest]?.last ?? 0, shown = stats.fatigue[.chest] ?? 1
    #expect(abs(chartEnd - shown) < 0.001, "The chart ends at the number shown")
    #expect(MuscleStats([], lastTrained: [:], today: today, now: now).isEmpty)
}

@Test func bodyWeightGoalsKnowTheirDirection() throws {
    let now = Date(timeIntervalSince1970: 1_800_000_000)
    func weight(_ ago: Double, _ kilograms: Int) -> BodyWeight { BodyWeight(date: now - ago * 86_400, weight: Weight(hundredths: kilograms * 10, unit: .kg)) }
    let falling = [weight(60, 900), weight(21, 820), weight(14, 815), weight(7, 810), weight(0, 805)]
    let rate = try #require(Training.weeklyRate(falling, now: now))
    #expect(abs(rate + 0.5) < 0.001, "The old entry is left out")
    #expect(Training.weeklyRate([weight(0, 800), weight(2, 810)], now: now) == nil)
    let current = falling[4].weight
    let lose = BodyWeightGoal(aim: .lose, target: Weight(hundredths: 7_800, unit: .kg))
    #expect(lose.summary(now: current, rate: rate) == "Moving toward your goal")
    #expect(lose.summary(now: current, rate: 0.3) == "Moving away from your goal")
    #expect(lose.summary(now: current, rate: nil).hasPrefix("Add a few"))
    #expect(lose.isReached(by: Weight(hundredths: 7_790, unit: .kg)))
    let hold = BodyWeightGoal(aim: .hold, target: Weight(hundredths: 8_000, unit: .kg), range: Weight(hundredths: 150, unit: .kg))
    #expect(hold.summary(now: current, rate: rate) == "In your range")
    #expect(LiftBest(id: UUID(), name: "Squat", kilograms: 161).percent(ofBodyWeight: current) == 200)
    #expect(LiftBest(id: UUID(), name: "Squat", kilograms: 161).percent(ofBodyWeight: nil) == nil)
}
