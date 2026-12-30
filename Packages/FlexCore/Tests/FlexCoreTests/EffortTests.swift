import Foundation
import Testing
@testable import FlexCore

private let noon = Date(timeIntervalSince1970: 1_798_000_000)

private func workout(_ exercises: [(String, [SetTarget])], rest: Int? = 90) -> LiveWorkout {
    LiveWorkout(Session(name: "Hills", start: noon, blocks: exercises.map { name, targets in
        SessionBlock(restSeconds: rest, exercises: [SessionExercise(exerciseId: UUID(), name: name, targets: targets)])
    }))
}

private func entry(_ live: LiveWorkout, _ id: UUID) -> SetEntry { live.entry(for: id, setup: LoadSetup(kind: .bodyweight, unit: .lb)) }

// MARK: The clock

@Test func aSprintCountsInThenUp() {
    var sprint = EffortTimer(for: UUID(), seconds: nil, at: noon)
    #expect(sprint.untilStart(at: noon) == 3 && sprint.elapsed(at: noon + 2) == 0 && sprint.events(at: noon + 2).isEmpty)
    #expect(sprint.upcoming(after: noon) == [noon + 3] && sprint.end == nil && sprint.remaining(at: noon + 9) == nil)
    #expect(sprint.events(at: noon + 3.1).map(\.event) == [.go] && sprint.events(at: noon + 4).isEmpty, "Told once")
    #expect(sprint.untilStart(at: noon + 3) == nil && abs(sprint.elapsed(at: noon + 11.9) - 8.9) < 0.001)
}

@Test func aPausedSprintStandsStillAlsoInTheCountIn() {
    var sprint = EffortTimer(for: UUID(), seconds: 20, at: noon)
    sprint.pause(at: noon + 1)
    #expect(sprint.untilStart(at: noon + 500) == 2 && sprint.upcoming(after: noon + 500).isEmpty)
    sprint.resume(at: noon + 101)
    #expect(sprint.untilStart(at: noon + 101) == 2 && sprint.end == noon + 123)
    sprint.pause(at: noon + 113)
    sprint.resume(at: noon + 213)
    #expect(sprint.remaining(at: noon + 213) == 10 && sprint.end == noon + 223)
}

@Test func aStretchChangesSides() throws {
    var stretch = EffortTimer(for: UUID(), seconds: 45, sides: 2, at: noon, countIn: 0)
    #expect(stretch.upcoming(after: noon - 1) == [noon, noon + 45, noon + 90])
    #expect(stretch.side(at: noon + 44) == 0 && stretch.remaining(at: noon + 44) == 1)
    #expect(stretch.side(at: noon + 45) == 1 && stretch.remaining(at: noon + 45) == 45)
    #expect(stretch.events(at: noon + 50).map(\.event) == [.go, .changeSides] && stretch.end == noon + 90)
    #expect(try JSONDecoder().decode(EffortTimer.self, from: JSONEncoder().encode(stretch)) == stretch)
    #expect(EffortTimer(for: UUID(), seconds: nil, sides: 2, at: noon).sides == 1)
}

// MARK: In a workout

@Test func aSprintIsLoggedWithTenthsAndMovesOn() throws {
    let targets = [SetTarget(meters: 60), SetTarget(meters: 60)]
    var live = workout([("Hill Sprints", targets)])
    live.startEffort(targets[0].id, entry: entry(live, targets[0].id), at: noon)
    #expect(live.finishedEffort(entry: entry(live, targets[0].id), at: noon + 1) == nil, "Not during the count-in")
    let log = try #require(live.finishedEffort(entry: entry(live, targets[0].id), at: noon + 11.9))
    #expect(log.seconds == 8 && log.tenths == 9 && log.meters == 60 && log.text == "60 m · 8.9 s")
    live.apply(log)
    live.moveOn(from: log.id, at: noon + 11.9)
    #expect(live.state.effort == nil && live.state.currentSetId == targets[1].id && live.state.rest?.seconds == 90)
    // Again: the goal comes back, not the result.
    live.redo(log.id)
    #expect(live.state.rest == nil && live.state.currentSetId == log.id && entry(live, log.id).seconds == nil && entry(live, log.id).meters == 60)
}

@Test func aTimedEffortKeepsItsPlannedTimeOrWhatWasDone() {
    let target = SetTarget(seconds: 20, watts: 400), sides = SetTarget(seconds: 45, sides: 2)
    var live = workout([("Fan Bike", [target]), ("Couch Stretch", [sides])])
    live.startEffort(target.id, entry: entry(live, target.id), at: noon, countIn: 0)
    let whole = live.finishedEffort(entry: entry(live, target.id), at: noon + 20)
    #expect(whole?.seconds == 20 && whole?.tenths == nil && whole?.watts == nil, "The goal is never logged as if it was held")
    #expect(live.finishedEffort(entry: entry(live, target.id), at: noon + 14.6)?.seconds == 14)
    live.startEffort(sides.id, entry: entry(live, sides.id), at: noon, countIn: 0)
    #expect(live.finishedEffort(entry: entry(live, sides.id), at: noon + 90)?.seconds == 45)
}

@Test func aChangedGoalCountsForTheRoundsLeft() {
    let targets = [SetTarget(meters: 60), SetTarget(meters: 60), SetTarget(meters: 100), SetTarget(meters: 60)]
    var live = workout([("Hill Sprints", targets)])
    live.apply(SetLog(id: targets[0].id, seconds: 9, meters: 60, completedAt: noon))
    live.startEffort(targets[1].id, entry: SetEntry(meters: 80), at: noon)
    #expect(live.exercises[0].targets.map(\.meters) == [60, 80, 100, 80])
    #expect(live.goalText(of: live.exercises[0]) == "3 sets")
}

@Test func aNewBestCountsTheSameDistanceOnly() {
    let targets = [SetTarget(meters: 60), SetTarget(meters: 60), SetTarget(meters: 100)]
    var live = workout([("Hill Sprints", targets)])
    let id = live.exercises[0].exerciseId!
    live.bests = [BestEffort(exerciseId: id, meters: 60, tenths: 92), BestEffort(exerciseId: UUID(), meters: 60, tenths: 70)]
    #expect(live.best(for: targets[0].id) == 92 && live.best(for: targets[2].id) == nil)
    live.apply(SetLog(id: targets[0].id, seconds: 8, tenths: 9, meters: 60, completedAt: noon))
    live.apply(SetLog(id: targets[1].id, seconds: 9, tenths: 0, meters: 60, completedAt: noon))
    live.apply(SetLog(id: targets[2].id, seconds: 15, tenths: 3, meters: 100, completedAt: noon))
    #expect(live.resultText(targets[0].id) == "8.9 s · new best" && live.resultText(targets[1].id) == "9.0 s")
    #expect(live.resultText(targets[2].id) == "15.3 s", "The first one ever is not a record")
}

@Test func pausingAndTheClockMoveASprintToo() {
    let target = SetTarget(seconds: 20)
    var live = workout([("Sprints", [target])])
    live.startEffort(target.id, entry: entry(live, target.id), at: noon, countIn: 0)
    live.pause(at: noon + 5)
    live.resume(at: noon + 65)
    #expect(live.state.effort?.end == noon + 80)
    live.shiftClocks(by: 3_600)
    #expect(live.state.effort?.end == noon + 3_680)
    live.delete(target.id)
    #expect(live.state.effort == nil)
}

// MARK: Which screen

@Test func theSetDecidesTheScreen() {
    func face(_ target: SetTarget, _ block: BlockType = .straight, _ category: ExerciseCategory = .athletic, _ pattern: MovementPattern? = .push) -> SetFace {
        SetFace(target, in: block, category: category, pattern: pattern)
    }
    #expect(face(SetTarget(reps: 5)) == .lifting && face(SetTarget(meters: 60)) == .effort && face(SetTarget(calories: 15)) == .effort)
    #expect(face(SetTarget(seconds: 20)) == .effort && face(SetTarget(seconds: 45), .straight, .recovery) == .hold)
    #expect(face(SetTarget(seconds: 60), .straight, .bodybuilding, .hold) == .hold && face(SetTarget(reps: 10), .hiit) == .effort)
    #expect(face(SetTarget(meters: 40), .straight, .athletic, .hold) == .effort, "A farmer's walk")
    let squat = UUID(), bench = UUID(), hill = UUID(), bike = UUID()
    #expect(LiveWorkout.isActivityChange(from: (squat, .lifting), to: (hill, .effort)) && LiveWorkout.isActivityChange(from: (hill, .effort), to: (squat, .lifting)))
    #expect(!LiveWorkout.isActivityChange(from: (squat, .lifting), to: (bench, .lifting)) && LiveWorkout.isActivityChange(from: (hill, .effort), to: (bike, .effort)))
    #expect(!LiveWorkout.isActivityChange(from: (hill, .effort), to: (hill, .effort)))
}

@Test func blocksHaveABreakBetweenThem() throws {
    func block(_ type: BlockType, _ pause: Int?, _ targets: [SetTarget]) -> Block {
        Block(type: type, rounds: targets.count, workSeconds: type == .hiit ? 20 : nil, restSeconds: 30, breakSeconds: pause, exercises: [BlockExercise(exerciseId: UUID(), targets: targets)])
    }
    let sprints = [SetTarget(seconds: 15), SetTarget(seconds: 15)]
    #expect(Workout(name: "", blocks: [block(.straight, nil, sprints), block(.straight, nil, sprints)]).length.seconds == 60 + 120 + 60, "Two minutes unless the user says so")
    #expect(Workout(name: "", blocks: [block(.straight, 300, sprints), block(.straight, 300, sprints)]).length.seconds == 60 + 300 + 60, "Nothing follows the last block")
    #expect(Workout(name: "", blocks: [block(.straight, 0, sprints), Block(), block(.straight, nil, sprints)]).length.seconds == 120, "Empty blocks do not count")

    func session(_ pauses: [Int?]) -> Session {
        Session(name: "", start: .now, blocks: pauses.enumerated().map { index, pause in
            SessionBlock(type: index == 1 ? .hiit : .straight, rounds: 2, workSeconds: 20, restSeconds: 30, breakSeconds: pause, exercises: [
                SessionExercise(name: "\(index)", targets: [SetTarget(seconds: 15), SetTarget(seconds: 15)]),
            ])
        })
    }
    var live = LiveWorkout(session([nil, 240, nil]))
    let ids = live.order
    #expect(live.rest(after: ids[0]) == .seconds(30) && live.rest(after: ids[1]) == .countsUp && live.rest(after: ids[4]) == .seconds(30))
    live.state.currentSetId = ids[0]
    live.moveOn(from: ids[1], at: .now)
    live.state.currentSetId = ids[2]
    #expect(live.state.rest?.isBreak == true && live.state.rest?.seconds == nil)
    live.setRest(180, at: .now)
    #expect(live.state.rest?.seconds == 180 && live.session.blocks[0].breakSeconds == 180 && live.session.blocks[0].restSeconds == 30, "The sets keep their own rest")
    live.moveOn(from: ids[0], at: .now)
    live.state.currentSetId = ids[1]
    live.setRest(45, at: .now)
    #expect(live.state.rest?.isBreak == false && live.session.blocks[0].restSeconds == 45 && live.session.blocks[0].breakSeconds == 180)
    live.state.rest = nil

    let straightOn = LiveWorkout(session([0, nil]))
    #expect(straightOn.rest(after: straightOn.order[1]) == LiveWorkout.RestPlan.none)

    live.moveOn(fromBlock: live.session.blocks[1].id, at: .now)
    #expect(live.state.rest == nil, "Every round was skipped")
    for id in ids[0...3] { live.apply(SetLog(id: id, seconds: 15, completedAt: .now)) }
    live.moveOn(fromBlock: live.session.blocks[1].id, at: .now)
    #expect(live.state.rest?.seconds == 240 && live.state.currentSetId == ids[4])

    var easy = LiveWorkout(session([nil, nil, nil]))
    easy.apply(SetLog(id: easy.order[3], seconds: 15, completedAt: .now))
    easy.moveOn(fromBlock: easy.session.blocks[1].id, at: .now)
    #expect(easy.state.rest != nil && easy.state.rest?.seconds == nil, "No limit set")
}

@Test func machinesThatShowWattsAreKnownByName() {
    for name in ["Fan Bike", "Echo Bike", "Rowing, Stationary", "Ski Erg", "Bicycling, Stationary"] { #expect(ActivityWords.showsPower(name), "\(name)") }
    for name in ["Bicycle Crunch", "Hill Sprints", "Seated Cable Rows", "Rowing, On Water"] { #expect(!ActivityWords.showsPower(name), "\(name)") }
    #expect(ActivityWords.symbol("Hill Sprints", face: .effort) == "figure.run" && ActivityWords.round("Hill Sprints", face: .effort) == "Sprint")
    #expect(ActivityWords.symbol("Barbell Squat", face: .lifting) == "dumbbell.fill" && ActivityWords.round("Fan Bike", face: .effort) == "Round")
}

@Test func caloriesAndWattsReadWellInAPlan() {
    #expect(BlockExercise(exerciseId: UUID(), targets: [SetTarget(seconds: 20, watts: 400), SetTarget(seconds: 20, watts: 400)]).summary == "2 × 20 s at 400 W")
    #expect(BlockExercise(exerciseId: UUID(), targets: [SetTarget(calories: 15)]).summary == "1 × 15 cal")
    #expect(BlockExercise(exerciseId: UUID(), targets: [SetTarget(seconds: 45, sides: 2)]).summary == "1 × 45 s each side")
    var bike = BlockExercise(exerciseId: UUID(), targets: [SetTarget(seconds: 20, watts: 400, easyWatts: 120)])
    bike.setMeasure(.calories)
    #expect(bike.targets[0].calories == 15 && bike.targets[0].seconds == nil && bike.targets[0].watts == 400)
    bike.setMeasure(.reps)
    #expect(bike.targets[0].watts == nil && bike.targets[0].easyWatts == nil)
    #expect(SetLog(seconds: 20, calories: 7, watts: 410, completedAt: noon).text == "20 s · 7 cal · 410 W")
}

@Test func quickAddKeepsTheGoalAndNotTheResult() {
    let sprint = SetTarget(meters: 60), bike = SetTarget(seconds: 20, watts: 400)
    func again(_ target: SetTarget, _ log: SetLog) -> SetTarget {
        Block(quickAdding: UUID(), last: SessionExercise(name: "x", targets: [target], sets: [log])).exercises[0].targets[0]
    }
    let first = again(sprint, SetLog(id: sprint.id, seconds: 8, tenths: 9, meters: 60, completedAt: noon))
    #expect(first.measure == .distance && first.seconds == nil)
    let second = again(bike, SetLog(id: bike.id, seconds: 20, calories: 7, watts: 410, completedAt: noon))
    #expect(second.measure == .time && second.calories == nil && second.watts == 400)
}

@Test func aNewNumberOfSecondsClearsTheTenths() {
    var entry = SetEntry(SetLog(seconds: 8, tenths: 9, meters: 60, completedAt: noon))
    #expect(entry.tenths == 9)
    entry.seconds = 10
    #expect(entry.tenths == nil)
}
