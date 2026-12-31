@testable import FlexCore
import Foundation
import Testing

private let start = Date(timeIntervalSince1970: 1_800_000_000)

private func running(_ targets: [SetTarget], rest: Int? = 60) -> LiveWorkout {
    LiveWorkout(Session(name: "Push", start: start, blocks: [
        SessionBlock(restSeconds: rest, exercises: [SessionExercise(name: "Bench", targets: targets)]),
    ]))
}

@Test func theCrownChangesOneNumberByOneStep() {
    let pounds = LoadSetup(kind: .barbell, unit: .lb)
    var entry = SetEntry(load: Load(Weight(hundredths: 18_500, unit: .lb)), reps: 8)
    entry = entry.turning(.weight, by: 2, setup: pounds)
    #expect(entry.load?.selected == Weight(hundredths: 19_500, unit: .lb))
    entry = entry.turning(.reps, by: -1, setup: pounds)
    #expect(entry.reps == 7)
    #expect(entry.turning(.reps, by: -50, setup: pounds).reps == 0)
    #expect(entry.turning(.weight, by: -500, setup: pounds).load?.selected.hundredths == 0)
    let kilograms = SetEntry(load: Load(Weight(hundredths: 6_000, unit: .kg))).turning(.weight, by: 1, setup: LoadSetup(kind: .barbell, unit: .kg))
    #expect(kilograms.load?.selected == Weight(hundredths: 6_250, unit: .kg))
    #expect(SetEntry(seconds: 45).turning(.seconds, by: 1, setup: pounds).seconds == 50)
    #expect(SetEntry(meters: 200).turning(.meters, by: -1, setup: pounds).meters == 190)
}

@Test func theCrownKeepsDumbbellsMachinesBandsAndSides() {
    let dumbbells = LoadSetup(kind: .dumbbell, unit: .lb)
    let pair = SetEntry(load: dumbbells.load(selected: Weight(hundredths: 5_000, unit: .lb))).turning(.weight, by: 1, setup: dumbbells)
    #expect(pair.load?.parts?.perHand == 5_500)
    #expect(pair.load?.total.hundredths == 11_000)
    let machine = LoadSetup(kind: .machine, unit: .lb, base: Weight(hundredths: 1_500, unit: .lb))
    let row = SetEntry(load: machine.load(selected: Weight(hundredths: 10_000, unit: .lb))).turning(.weight, by: 1, setup: machine)
    #expect(row.load?.selected.hundredths == 10_500)
    #expect(row.load?.total.hundredths == 12_000)
    let band = Equipment(kind: .band, name: "Red", baseWeight: Weight(hundredths: 2_000, unit: .lb))
    let banded = Load(Weight(hundredths: 10_000, unit: .lb)).with(bands: [band], isHelping: false)
    #expect(SetEntry(load: banded).turning(.weight, by: 1, setup: LoadSetup(kind: .barbell, unit: .lb)).load?.parts?.band == "Red")
    let sides = SetEntry(reps: 10, rightReps: 8).turning(.reps, by: 1, setup: dumbbells)
    #expect(sides.reps == 11 && sides.rightReps == 9)
}

@Test func theCrownRatesEffort() {
    #expect(Effort.turning(nil, by: 1) == 8)
    #expect(Effort.turning(nil, by: -1) == nil)
    #expect(Effort.turning(8, by: 1) == 9)
    #expect(Effort.turning(10, by: 3) == 10)
    #expect(Effort.turning(1, by: -1) == nil)
    #expect(Effort.turning(8.5, by: 1) == 9 && Effort.turning(8.5, by: -1) == 7) // not a choice, such as from an older workout
}

@Test func aSetShowsOnlyTheNumbersItHas() {
    #expect(SetField.fields(of: SetEntry(reps: 8), measure: .reps, kind: .barbell, scale: .rpe) == [.weight, .reps, .effort])
    #expect(SetField.fields(of: SetEntry(reps: 8), measure: .reps, kind: .bodyweight, scale: .hidden) == [.reps])
    #expect(SetField.fields(of: SetEntry(seconds: 30), measure: .time, kind: .bodyweight, scale: .rir) == [.seconds, .effort])
}

@Test func heartRateGoesToTheSetItWasMeasuredIn() throws {
    let sets = [SetTarget(reps: 8), SetTarget(reps: 8)]
    var workout = running(sets), heart = HeartLog(sessionId: workout.session.id)
    for second in stride(from: 0, through: 200, by: 5) {
        // 100 at first, 150 in the first set, 120 at rest and 160 in the second set.
        let bpm: Double = second <= 40 ? 150 : second < 100 ? 120 : 160
        heart.add(HeartReading(date: start + Double(second), bpm: bpm))
    }
    let first = try #require(workout.finished(sets[0].id, entry: SetEntry(reps: 8), at: start + 40))
    workout.apply(first)
    workout.moveOn(from: first.id, at: start + 40)
    let rested = workout.endRest(at: start + 100)
    #expect(rested?.restSeconds == 60)
    let second = try #require(workout.finished(sets[1].id, entry: SetEntry(reps: 8), at: start + 140))
    workout.apply(second)
    #expect(workout.workTime(of: second.id) == start + 100...start + 140)
    let isChanged = heart.update(for: workout)
    #expect(isChanged)
    #expect(heart.sets[first.id]?.average == 150)
    #expect(heart.sets[second.id]?.average == 160)
    #expect(heart.whole?.highest == 160)
    let isChangedAgain = heart.update(for: workout)
    #expect(!isChangedAgain, "Nothing new to save")
    workout.undo(second.id)
    heart.update(for: workout)
    #expect(heart.sets[second.id] == nil)
    #expect(workout.lastDone?.id == first.id)
}

@Test func heartRateIgnoresBreaksAndBadReadings() throws {
    let target = SetTarget(reps: 5)
    var workout = running([target])
    workout.apply(try #require(workout.finished(target.id, entry: SetEntry(reps: 5), at: start + 3_600)))
    // An hour went by before the first set, so only its last three minutes count.
    #expect(workout.workTime(of: target.id) == start + 3_420...start + 3_600)
    var heart = HeartLog(sessionId: workout.session.id)
    for bad in [0, 400, .nan] { heart.add(HeartReading(date: start, bpm: bad)) }
    heart.add(HeartReading(date: start + 10, bpm: 90))
    heart.add(HeartReading(date: start + 5, bpm: 95)) // late
    #expect(heart.readings.map(\.bpm) == [90])
    for second in 0..<5_000 { heart.add(HeartReading(date: start + 20 + Double(second), bpm: 100)) }
    #expect(heart.readings.count <= 1_000)
    heart.update(for: workout)
    #expect(heart.whole?.average == 100)
}

@Test func heartRateSurvivesAForceQuit() throws {
    var heart = HeartLog(sessionId: UUID())
    heart.add(HeartReading(date: start, bpm: 120))
    #expect(try JSONDecoder().decode(HeartLog.self, from: JSONEncoder().encode(heart)) == heart)
}

@Test func theWeekAheadFollowsTheRoutine() {
    let monday = LocalDay(number: 4) // January 5, 1970
    #expect(monday.weekday == 2)
    let push = Workout(name: "Push", blocks: [Block(exercises: [BlockExercise(exerciseId: UUID(), targets: [SetTarget(reps: 8), SetTarget(reps: 8)])])])
    let routine = Routine(name: "Two days", days: [
        RoutineDay(weekday: 2, workoutId: push.id), RoutineDay(weekday: 4, workoutId: nil), RoutineDay(weekday: 5, workoutId: push.id),
        RoutineDay(weekday: 6, workoutId: UUID()), // deleted
    ])
    let week = WeekAhead(from: monday, routine: routine, workouts: [push])
    #expect(week.days.map(\.day.number) == Array(4...10))
    #expect(week.plans(on: monday).map(\.name) == ["Push"])
    #expect(week.plans(on: monday).first?.details.hasSuffix("2 sets") == true)
    #expect(week.next(after: monday)?.day.weekday == 5)
    #expect(week.next(after: monday + 3) == nil)
    #expect(WeekAhead(from: monday, routine: nil, workouts: [push]).isEmpty)
}

@Test func screenshotsCanOpenEveryWatchScreen() {
    for screen in WatchScreen.allCases {
        #expect(LaunchOptions(arguments: ["FLEX", "-FLEXScreen", screen.rawValue]).watchScreen == screen)
    }
    #expect(LaunchOptions(arguments: ["FLEX"]).watchScreen == .today)
}
