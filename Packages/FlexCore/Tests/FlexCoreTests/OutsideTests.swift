@testable import FlexCore
import Foundation
import Testing

private let start = Date(timeIntervalSince1970: 1_800_000_000)

private func live(_ exercises: Int = 2) -> LiveWorkout {
    LiveWorkout(Session(name: "Push", start: start, blocks: (0..<exercises).map { place in
        SessionBlock(restSeconds: 90, exercises: [SessionExercise(name: "Lift \(place + 1)", targets: [SetTarget(reps: 8), SetTarget(reps: 8)])])
    }))
}

private func card(_ live: LiveWorkout) -> LiveCard {
    LiveCard(live, next: live.state.currentSetId.map { LiveCard.NextSet(id: $0, exercise: "Bench", place: "Set 1 of 2", weight: "185 lb", amount: "8 reps") }, logged: "Set 1") {
        $0.kind.title
    }
}

private func finish(_ live: inout LiveWorkout, at date: Date) throws {
    let id = try #require(live.state.currentSetId)
    let log = try #require(live.finished(id, entry: SetEntry(reps: 8), at: date))
    live.apply(log)
    live.moveOn(from: id, at: date)
}

@Test func theLockScreenShowsTheSetThenTheRest() throws {
    var workout = live()
    let before = card(workout)
    #expect(before.canLog && before.timer == nil && before.changesAt == nil)
    #expect(before.workout.start == start && before.planned == 4 && before.done == 0)
    try finish(&workout, at: start + 40)
    let resting = card(workout)
    #expect(resting.timer?.title == "Rest" && resting.timer?.isWork == false)
    #expect(resting.changesAt == start + 130, "iOS draws the card again when the rest ends")
    #expect(resting.done == 1 && resting.next?.id == workout.state.currentSetId)
    #expect(resting.canLog, "Some people start early")
    #expect(before.logged == nil && resting.logged == "Set 1" && resting.nextExercise == nil)
}

@Test func theCardSplitsNumbersFromUnits() {
    #expect(LiveCard.parts("1,285 lb") == ("1,285", "lb") && LiveCard.parts("8–10 reps") == ("8–10", "reps"))
    #expect(LiveCard.parts("1:30") == ("1:30", ""))
}

@Test func theRestSaysWhenAnotherExerciseFollows() throws {
    var workout = live()
    try finish(&workout, at: start + 40)
    try finish(&workout, at: start + 200)
    #expect(card(workout).nextExercise == "Bench")
}

@Test func pausesStopEveryClockOnTheLockScreen() throws {
    var workout = live()
    try finish(&workout, at: start + 40)
    workout.pause(at: start + 60)
    var paused = card(workout)
    #expect(paused.isPaused && !paused.canLog && paused.changesAt == nil)
    #expect(paused.workout.pausedSeconds == 60)
    #expect(paused.timer?.pausedSeconds == 70)
    workout.resume(at: start + 160)
    paused = card(workout)
    #expect(!paused.isPaused && paused.workout.start == start + 100)
    #expect(paused.changesAt == start + 230)
    #expect(Int(workout.elapsed(at: start + 200)) == Int((start + 200).timeIntervalSince(paused.workout.start)))
}

@Test func anIntervalShowsItsStationRoundAndWhatFollows() throws {
    var random = SystemRandomNumberGenerator()
    let exercise = SessionExercise(name: "Burpees", targets: [SetTarget(seconds: 40), SetTarget(seconds: 40)])
    let block = SessionBlock(type: .circuit, rounds: 2, workSeconds: 40, restSeconds: 20, exercises: [exercise])
    var workout = LiveWorkout(Session(name: "Engine", start: start, blocks: [block]))
    workout.state.run = block.run(at: start, using: &random)
    let shown = card(workout)
    #expect(shown.round == "Round 1 of 2" && !shown.canLog && !shown.canSkipExercise)
    #expect(shown.changesAt != nil && shown.after != nil)
}

@Test func aButtonOnAnOldCardDoesNothing() throws {
    var workout = live()
    let first = try #require(workout.state.currentSetId)
    #expect(LiveCommand.log(setId: first).applies(to: workout))
    try finish(&workout, at: start + 40)
    #expect(!LiveCommand.log(setId: first).applies(to: workout), "A second tap must not undo or repeat the set")
    #expect(LiveCommand.skipRest(setId: first).applies(to: workout))
    #expect(!LiveCommand.skipRest(setId: UUID()).applies(to: workout))
    _ = workout.endRest(at: start + 50)
    #expect(!LiveCommand.skipRest(setId: first).applies(to: workout))
}

@Test func nextExerciseGoesRoundAndStopsWhenOnlyOneIsLeft() throws {
    var workout = live()
    #expect(workout.nextExercise?.name == "Lift 2")
    workout.state.currentSetId = workout.exercises[1].targets[0].id
    #expect(workout.nextExercise?.name == "Lift 1", "Skipped exercises come back")
    #expect(live(1).nextExercise == nil)
}

@Test func theCardFitsInALiveActivity() throws {
    var workout = live(12)
    try finish(&workout, at: start + 40)
    #expect(try JSONEncoder().encode(card(workout)).count < 2_000, "Apple allows 4 KB in all")
}

@Test func theGridFileKeepsOneYear() throws {
    let today = LocalDay(number: 20_000)
    let grid = GridSnapshot(days: [today, today - 1, today - 400, today + 1, today - 30], start: .monday, today: today)
    #expect(grid.days == [today - 30, today - 1, today])
    #expect(grid.start == .monday)
    #expect(try JSONDecoder().decode(GridSnapshot.self, from: JSONEncoder().encode(grid)) == grid)
    let monday = today.weekStart(firstWeekday: 2)
    let week = GridSnapshot(days: [monday - 1, monday, monday + 2], start: .monday, today: monday + 3)
    #expect(week.thisWeek(on: monday + 3) == 2)
}

@Test func healthReadingsFindTheirSets() throws {
    var workout = live(1)
    try finish(&workout, at: start + 60)
    let session = workout.finished(at: start + 600, rpe: nil, notes: "")
    let readings = [(-10.0, 90.0), (30, 120), (50, 130), (400, 100), (900, 80), (55, 999)].map { HeartReading(date: start + $0.0, bpm: $0.1) }
    let log = try #require(HeartLog(of: session, readings: readings))
    #expect(log.sets[session.allSets[0].id]?.average == 125 && log.sets[session.allSets[0].id]?.highest == 130)
    #expect(log.whole?.average == 117)
    #expect(HeartLog(of: session, readings: []) == nil)
}

@Test func aWeighingIsRoundedLikeAScale() {
    let weighing = HealthSummary.Weighing(date: start, kilograms: 81.23)
    #expect(weighing.weight(in: .kg) == Weight(hundredths: 8_120, unit: .kg))
    #expect(weighing.weight(in: .lb) == Weight(hundredths: 17_910, unit: .lb))
}

@Test func distancesGoToTheRightPlaceInAppleHealth() {
    func exercise(_ name: String, _ meters: [Double?]) -> SessionExercise {
        SessionExercise(exerciseId: nil, name: name, sets: meters.map { SetLog(meters: $0, completedAt: .now) })
    }
    var session = Session(name: "Hybrid", start: .now)
    session.blocks = [SessionBlock(type: .straight, exercises: [
        exercise("Hill Sprints", [60, 60, nil]), exercise("Farmer's Walk", [40]), exercise("Fan Bike", [1_000]), exercise("Rowing, Stationary", [500, 500]),
        exercise("Freestyle Swim", [200]), exercise("Sled Push", [25]), exercise("Barbell Squat", [nil]),
    ])]
    #expect(session.healthDistances == [.walkingRunning: 160, .cycling: 1_000, .rowing: 1_000, .swimming: 200])
    #expect(HealthDistance(exercise: "SkiErg") == nil && HealthDistance(exercise: "Row") == .rowing)
}

@Test func theRulerOnTheLockScreenIsSmallAndKeepsItsMarks() throws {
    let setup = LoadSetup(kind: .barbell, unit: .lb)
    let now = WeightWindow(setup, now: 18_500), next = WeightWindow(setup, now: 19_000)
    #expect(now.weight == "185" && now.place == 37 && next.place == 38)
    #expect(now.marks.first { $0.id == 35 } == next.marks.first { $0.id == 35 }, "The same mark, so that it slides")
    #expect(WeightWindow(setup, now: 0).marks.first?.id == 0 && WeightWindow(setup, now: 5_750).place == 11.5)
    // iOS refuses more than 4 KB.
    var workout = live()
    try finish(&workout, at: start + 40)
    let id = try #require(workout.state.currentSetId)
    let set = LiveCard.NextSet(id: id, exercise: String(repeating: "Long name ", count: 10), place: "Set 1 of 2", weight: "1,285 lb", amount: "8 reps", dial: WeightWindow(setup, now: 90_000), steps: Array(repeating: false, count: 30), step: 0)
    #expect(try JSONEncoder().encode(LiveCard(workout, next: set) { $0.kind.title }).count < 3_000)
}

@Test func theLockScreenTurnsOnlyTheSetItShows() throws {
    var workout = live()
    let first = try #require(workout.state.currentSetId)
    #expect(LiveCommand.turn(setId: first, by: 1).applies(to: workout))
    #expect(!LiveCommand.addRest(setId: first, seconds: 15).applies(to: workout), "No rest runs")
    try finish(&workout, at: start + 40)
    #expect(!LiveCommand.turn(setId: first, by: 1).applies(to: workout), "That set is done")
    #expect(!LiveCommand.addAmount(setId: first, steps: 1).applies(to: workout))
    #expect(LiveCommand.addRest(setId: first, seconds: 15).applies(to: workout))
    workout.state.rest?.limit(to: nil, at: start + 50)
    #expect(!LiveCommand.addRest(setId: first, seconds: 15).applies(to: workout), "It counts up")
}
