import Foundation
import Testing
@testable import FlexCore

private func near(_ a: Double?, _ b: Double) -> Bool { a.map { abs($0 - b) < 1e-9 } ?? false }
private let now = Date(timeIntervalSince1970: 1_800_000_000)
private func set(
    _ kilograms: Double? = 100, _ reps: Int? = 10, rpe: Double? = nil, hoursAgo: Double = 0,
    _ muscles: [MuscleUse] = [MuscleUse(.chest, .primary), MuscleUse(.triceps, .secondary)]
) -> WorkingSet {
    WorkingSet(completedAt: now - hoursAgo * 3600, kilograms: kilograms, reps: reps, rpe: rpe, muscles: muscles)
}

@Test func oneRepMaxUsesEpleyForOneToTwelveReps() {
    #expect(Training.oneRepMax(kilograms: 100, reps: 1) == 100)
    #expect(near(Training.oneRepMax(kilograms: 90, reps: 10), 120))
    #expect(near(Training.oneRepMax(kilograms: 100, reps: 12), 140))
    #expect(Training.oneRepMax(kilograms: 100, reps: 13) == nil)
    #expect(Training.oneRepMax(kilograms: 100, reps: 0) == nil)
    #expect(Training.oneRepMax(kilograms: 0, reps: 5) == nil)
}

@Test func volumeGivesSecondaryMusclesHalf() {
    #expect(Training.volumeByMuscle([set(), set()]) == [.chest: 2000, .triceps: 1000])
    #expect(Training.volumeByMuscle([set(-20), set(nil), set(100, nil)]).isEmpty)
}

@Test func warmUpsAreNotWorkingSets() {
    let load = Load(Weight(hundredths: 10_000, unit: .kg))
    let session = Session(name: "Push", start: now, blocks: [SessionBlock(exercises: [
        SessionExercise(name: "Bench", sets: [
            SetLog(type: .warmUp, load: load, reps: 5, completedAt: now),
            SetLog(load: load, reps: 5, completedAt: now),
            SetLog(type: .drop, load: load, reps: 5, completedAt: now),
        ]),
    ])])
    #expect(session.workingSets.count == 2)
}

@Test(arguments: [(nil, 0.75), (6, 0.5), (8, 0.9), (10, 1.3), (3, 0.5), (11, 1.3)] as [(Double?, Double)])
func fatigueFollowsRPE(rpe: Double?, expected: Double) {
    #expect(near(Training.fatigue(rpe: rpe), expected))
}

@Test func fatigueHalvesOnSchedule() {
    let chest = Training.fatigueByMuscle([set(rpe: 10, hoursAgo: 48)], at: now)
    #expect(near(chest[.chest], 0.65))
    let triceps = Training.fatigueByMuscle([set(rpe: 10, hoursAgo: 36)], at: now)
    #expect(near(triceps[.triceps], 0.325))
    #expect(Training.fatigueByMuscle([set(hoursAgo: -1)], at: now).isEmpty)
}

@Test func sessionLoadFallsBackToSetRPE() {
    #expect(Training.sessionLoad(activeSeconds: 3600, sessionRPE: 8, averageSetRPE: 6) == 480)
    #expect(Training.sessionLoad(activeSeconds: 3600, sessionRPE: nil, averageSetRPE: 6) == 360)
    #expect(Training.sessionLoad(activeSeconds: 3600, sessionRPE: nil, averageSetRPE: nil) == 435)
}

@Test func pausesDoNotCountAsTraining() {
    var session = Session(name: "Legs", start: now, pauses: [
        Pause(start: now + 600, end: now + 900), Pause(start: now + 3000),
    ])
    #expect(session.activeSeconds == nil)
    session.end = now + 3600
    #expect(session.activeSeconds == 2700)
}

// MARK: Training load

private let today = LocalDay(number: 20_000)
/// Loads by days ago.
private func state(_ loads: [Int: Double]) -> TrainingLoad {
    TrainingLoad(loads: Dictionary(uniqueKeysWithValues: loads.map { (today - $0.key, $0.value) }), today: today)
}
private func daily(_ days: Range<Int>, _ load: Double) -> [Int: Double] {
    Dictionary(uniqueKeysWithValues: days.map { ($0, load) })
}

@Test func baselineNeeds28Days() {
    #expect(state([:]).state == .buildingBaseline)
    #expect(state(daily(0..<27, 10)).state == .buildingBaseline)
    #expect(state(daily(0..<28, 10)).state == .building)
}

/// A short-window total of `short` out of a 28-day total of `long`, trained today.
private func state(short: Double, long: Double, older: [Int: Double] = [:]) -> TrainingLoad {
    state([0: short, 20: long - short, 40: 0].merging(older) { $1 })
}

@Test(arguments: [
    (short: 13.0, long: 40.0, expected: TrainingState.rising),        // exactly 1.3
    (short: 13.1, long: 40.0, expected: .overtrainingRisk),
    (short: 21.0, long: 80.0, expected: .rising),                     // exactly 1.05
    (short: 20.9, long: 80.0, expected: .building),
    (short: 9.0, long: 40.0, expected: .building),                    // exactly 0.9
    (short: 8.9, long: 40.0, expected: .peaking),
    (short: 3.0, long: 20.0, expected: .peaking),                     // exactly 0.6
    (short: 2.9, long: 20.0, expected: .detrained),
])
func loadStateBoundaries(short: Double, long: Double, expected: TrainingState) {
    #expect(state(short: short, long: long).state == expected)
}

@Test func peakingNeeds90PercentOfTheHigh() {
    // Days 50 and 83 ago sit outside the current 28 days but inside 12 weeks.
    #expect(state(short: 18, long: 90, older: [50: 100]).state == .peaking)
    #expect(state(short: 18, long: 90, older: [50: 101]).state == .building)
    // 111 days ago is only in windows that ended more than 12 weeks ago.
    #expect(state(short: 18, long: 90, older: [111: 500]).state == .peaking)
}

@Test func fourteenDaysOffIsDetrained() {
    let steady = daily(13..<60, 10)
    #expect(state(steady).ratio == 0)
    #expect(state(daily(14..<60, 10)).state == .detrained)
    #expect(state(daily(40..<60, 10)) == TrainingLoad(loads: [today - 40: 1], today: today))
}

@Test func overtrainedNeedsSevenDaysAbove() {
    // Nothing for weeks, then hard training every day.
    #expect(state([60: 1].merging(daily(0..<7, 10)) { $1 }).state == .overtrained)
    #expect(state([60: 1].merging(daily(0..<6, 10)) { $1 }).state == .overtrainingRisk)
}

@Test func futureSessionsAreIgnored() {
    #expect(state(daily(0..<28, 10)) == state(daily(-5..<28, 10)))
}

// MARK: Days and streaks

@Test func daysFollowTheLocalClock() throws {
    let newYork = try #require(TimeZone(identifier: "America/New_York"))
    let tokyo = try #require(TimeZone(identifier: "Asia/Tokyo"))
    let lateNight = Date(timeIntervalSince1970: 1_798_433_940) // Dec 27, 2026, 23:59 in New York
    let day = LocalDay(lateNight, in: newYork)
    #expect(day.weekday == 1)
    #expect(LocalDay(lateNight + 60, in: newYork) == day + 1)
    #expect(LocalDay(lateNight, in: tokyo) == day + 1)
    #expect(LocalDay(Date(timeIntervalSince1970: -1), in: .gmt) == LocalDay(number: -1))

    let traveled = Session(name: "Hotel gym", start: lateNight, timeZone: "America/New_York")
    #expect(traveled.localDay == day)
}

@Test func daylightSavingDaysAreStillOneDay() throws {
    let newYork = try #require(TimeZone(identifier: "America/New_York"))
    // Noon on March 13, 14 and 15, 2027. Clocks move forward on the 14th.
    let noons = [1_805_043_600, 1_805_126_400, 1_805_212_800].map {
        LocalDay(Date(timeIntervalSince1970: $0), in: newYork)
    }
    #expect(noons[1] - noons[0] == 1)
    #expect(noons[2] - noons[1] == 1)
}

@Test func weeklyStreaksSurviveRestDays() {
    let sunday = LocalDay(number: 20_000).weekStart(firstWeekday: 1)
    func streak(_ offsets: [Int], today: Int) -> Int {
        Training.weeklyStreak(
            sessionDays: offsets.map { sunday + $0 }, plannedPerWeek: 2, today: sunday + today, firstWeekday: 1
        )
    }
    #expect(streak([-14, -10, -7, -3], today: 0) == 2)      // this week has just started
    #expect(streak([-14, -10, -7, -3, 0, 1], today: 3) == 3)
    #expect(streak([-14, -10, -7], today: 0) == 0)          // last week was missed
    #expect(streak([0, 1, 5], today: 1) == 1)               // a later session is ignored
    #expect(streak([], today: 0) == 0)
}

@Test func weeksCanStartOnMonday() {
    let thursday = LocalDay(number: 0)
    #expect(thursday.weekday == 5)
    #expect(thursday.weekStart(firstWeekday: 2) == thursday - 3)
    #expect(thursday.weekStart(firstWeekday: 5) == thursday)
}
