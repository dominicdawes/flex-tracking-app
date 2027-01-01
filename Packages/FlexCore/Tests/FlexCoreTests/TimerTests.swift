import Foundation
import Testing
@testable import FlexCore

// The matrix in docs/TIMERS.md. Each test names its row.

private let noon = Date(timeIntervalSince1970: 1_798_000_000)
private let bar = LoadSetup(kind: .barbell, unit: .lb)

/// Two lifting blocks with a circuit between them. Breaks count up unless `limit` is set.
private func workout(rest: Int? = 90, limit: Int? = nil) -> LiveWorkout {
    func lifts(_ name: String) -> SessionBlock {
        SessionBlock(restSeconds: rest, breakSeconds: limit, exercises: [
            SessionExercise(exerciseId: UUID(), name: name, targets: (0..<3).map { _ in SetTarget(reps: 8) }),
        ])
    }
    let circuit = SessionBlock(type: .hiit, rounds: 2, workSeconds: 20, restSeconds: 10, breakSeconds: limit, exercises: [
        SessionExercise(exerciseId: UUID(), name: "Burpees", targets: [SetTarget(seconds: 20), SetTarget(seconds: 20)]),
    ])
    let sprints = SessionBlock(restSeconds: 60, exercises: [
        SessionExercise(exerciseId: UUID(), name: "Hill Sprints", targets: [SetTarget(meters: 60), SetTarget(meters: 60)]),
    ])
    return LiveWorkout(Session(name: "Mixed", start: noon, blocks: [lifts("Bench"), circuit, lifts("Squat"), sprints]))
}

/// What the app does with a tap, without a database or a screen.
private extension LiveWorkout {
    mutating func tick(_ id: UUID, at now: Date) {
        if isDone(id) { return undo(id) }
        guard let log = finished(id, entry: entry(for: id, setup: bar), at: now) else { return }
        if isPaused { resume(at: now) }
        _ = endRest(at: now, byFinishing: id)
        apply(log)
        moveOn(from: id, at: now)
    }

    mutating func startCircuit(at now: Date) {
        guard let block = session.blocks.first(where: \.type.isInterval) else { return }
        var random = Dice(state: 3)
        if isPaused { resume(at: now) }
        _ = startRun(block.run(at: now, using: &random), at: now)
    }

    mutating func startSprint(at now: Date) {
        guard state.run == nil, state.effort == nil, let id = state.currentSetId else { return }
        if isPaused { resume(at: now) }
        _ = endRest(at: now)
        startEffort(id, entry: entry(for: id, setup: bar), at: now)
    }

    mutating func stopSprint(at now: Date) {
        guard let effort = state.effort else { return }
        guard let log = finishedEffort(entry: entry(for: effort.setId, setup: bar), at: now) else { return state.effort = nil }
        if isPaused { resume(at: now) }
        apply(log)
        moveOn(from: log.id, at: now)
    }

    mutating func take(_ ended: [IntervalRun.Ended], _ run: IntervalRun) {
        guard let last = ended.last else { return }
        for log in logs(for: ended, entry: { entry(for: $0, setup: bar) }) { apply(log) }
        state.run = run.isFinished ? nil : run
        if run.isFinished { moveOn(fromBlock: run.blockId, at: last.date) }
    }

    /// Everything that ended while FLEX was closed. Returns how often it had to look.
    @discardableResult
    mutating func catchUp(to now: Date) -> Int {
        for turn in 1...50 {
            let before = state
            if var run = state.run { take(run.advance(to: now), run) }
            if let end = state.effort?.end, end <= now { stopSprint(at: end) }
            if state.rest?.isOver(at: now) == true { _ = endRest(at: now) }
            if state == before { return turn }
        }
        return .max
    }

    var clocks: Int { [state.rest != nil, state.run != nil, state.effort != nil].count(where: \.self) }
}

private struct Dice: RandomNumberGenerator {
    var state: UInt64
    mutating func next() -> UInt64 {
        state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
        return state ^ (state >> 29)
    }
}

// MARK: Taps on the rest timer (R)

@Test func aForgottenRestStopsCounting() {
    var live = workout(rest: nil)
    live.tick(live.order[0], at: noon)
    #expect(live.state.rest?.elapsed(at: noon + 86_400 * 3) == 1_800, "R1")
    #expect(live.endRest(at: noon + 86_400 * 3)?.restSeconds == 1_800)
}

@Test func mashingTheRestButtonsStaysInBounds() {
    var live = workout()
    live.tick(live.order[0], at: noon)
    for _ in 0..<500 { live.state.rest?.add(15, at: noon + 10) }
    #expect(live.state.rest?.remaining(at: noon + 10) == 900, "R2")
    for _ in 0..<500 { live.state.rest?.add(-15, at: noon + 10) }
    #expect(live.state.rest?.isOver(at: noon + 10) == true && live.endRest(at: noon + 10)?.restSeconds == 10, "R3")
    #expect(live.endRest(at: noon + 11) == nil && live.log(live.order[0])?.restSeconds == 10, "R4: a second Skip changes nothing")
}

@Test func pauseAndResumeManyTimesLosesNoTime() {
    var live = workout()
    live.tick(live.order[0], at: noon)
    var now = noon
    for _ in 0..<200 {
        now += 0.1
        live.state.rest?.pause(at: now)
        now += 5
        live.state.rest?.resume(at: now)
    }
    #expect(abs(live.state.rest!.elapsed(at: now) - 20) < 0.01, "R5")
}

@Test func theRulerStartsAtAUsefulLimit() {
    let open = RestTimer(after: UUID(), seconds: nil, at: noon)
    #expect(open.suggestedLimit(at: noon) == 90)
    for elapsed in stride(from: 0, through: 860, by: 7) {
        let limit = open.suggestedLimit(at: noon + Double(elapsed))
        #expect(limit % RestTimer.step == 0 && limit - elapsed >= 30 && limit <= RestTimer.longest)
    }
    #expect(open.suggestedLimit(at: noon + 5_000) == RestTimer.longest)
    #expect(RestTimer(after: UUID(), seconds: 92, at: noon).suggestedLimit(at: noon + 10) == 90)
    #expect(RestTimer(after: UUID(), seconds: 1, at: noon).suggestedLimit(at: noon) == 5)
}

@Test func aLimitThatHasPassedKeepsTheTimeRested() {
    var live = workout(rest: nil)
    live.tick(live.order[0], at: noon)
    live.setRest(60, at: noon + 200)
    #expect(live.state.rest?.isOver(at: noon + 200) == true && live.endRest(at: noon + 200)?.restSeconds == 200, "R6")
    live.tick(live.order[1], at: noon + 300)
    live.state.rest?.pause(at: noon + 310)
    live.setRest(120, at: noon + 400)
    #expect(live.state.rest?.isPaused == true && live.state.rest?.remaining(at: noon + 900) == 110, "R7: a paused rest stays paused")
    live.setRest(nil, at: noon + 400)
    #expect(live.state.rest?.seconds == nil && live.state.rest?.elapsed(at: noon + 900) == 10, "R8")
}

// MARK: Taps on the sets (S)

@Test func tickingUntickingAndTickingAhead() {
    var live = workout()
    let ids = live.order
    live.tick(ids[0], at: noon)
    live.tick(ids[0], at: noon + 1)
    #expect(live.state.rest == nil && live.state.currentSetId == ids[0], "S1: untick ends its rest")
    live.tick(ids[0], at: noon + 2)
    live.tick(ids[2], at: noon + 60)
    #expect(live.log(ids[0])?.restSeconds == 58 - 24 && live.state.rest?.setId == ids[2] && live.state.rest?.elapsed(at: noon + 60) == 0, "S2")
    live.tick(ids[1], at: noon + 61)
    #expect(live.log(ids[2])?.restSeconds == nil, "S3: ticked late, so nobody knows the rest")
    #expect(live.state.rest?.isBreak == true && live.state.rest?.seconds == nil, "S4: the break counts up")
    live.tick(ids[0], at: noon + 90)
    #expect(live.state.rest?.setId == ids[1], "S5: unticking another set leaves the rest alone")
}

@Test func tickingEverySetAtOnceEndsQuietly() {
    var live = workout()
    for id in live.order { live.tick(id, at: noon) }
    #expect(live.clocks == 0 && live.state.currentSetId == nil && live.catchUp(to: noon + 9_999) == 1, "S6")
    live.tick(live.order[3], at: noon + 5)
    live.tick(live.order[3], at: noon + 6)
    #expect(live.clocks == 0, "S7: nothing is left to rest for")
}

@Test func aSetTickedDuringAnIntervalStartsNoRest() {
    var live = workout()
    live.startCircuit(at: noon)
    live.tick(live.order[0], at: noon + 5)
    #expect(live.state.run != nil && live.state.rest == nil, "S8")
}

@Test func deletingWhatAClockBelongsTo() {
    var live = workout()
    live.tick(live.order[0], at: noon)
    live.delete(live.order[0])
    #expect(live.clocks == 0, "S9")
    live.startCircuit(at: noon)
    live.removeExercise(live.exercises.first { $0.name == "Burpees" }!.id)
    #expect(live.clocks == 0, "S10: its block is gone")
}

@Test func aBlockWithoutSetsHasNoClock() {
    var live = workout()
    for id in live.order[3...4] { live.delete(id) }
    live.startCircuit(at: noon)
    #expect(live.clocks == 0, "S11: it would never end")
}

// MARK: Going forward and back (N)

@Test func lookingAroundDoesNotTouchTheRest() {
    var live = workout()
    let ids = live.order
    live.tick(ids[0], at: noon)
    let rest = live.state.rest
    for id in ids.reversed() { live.state.currentSetId = id }
    #expect(live.state.rest == rest, "N1")
    live.state.currentSetId = ids[0]
    #expect(live.upNext?.name == "Bench", "N2: a set that is done is not up next")
    live.state.currentSetId = ids.last
    #expect(live.upNext?.name == "Hill Sprints", "N3: the user picked another exercise")
    live.setRest(45, at: noon + 1)
    #expect(live.session.blocks[0].restSeconds == 45 && live.session.blocks[0].breakSeconds == nil, "N4: still a rest between sets")
}

@Test func onlyOneClockRunsAtATime() {
    var live = workout()
    live.tick(live.order[0], at: noon)
    live.startCircuit(at: noon + 30)
    #expect(live.clocks == 1 && live.log(live.order[0])?.restSeconds == 30, "N5: the rest is saved")
    let run = live.state.run
    live.startCircuit(at: noon + 35)
    #expect(live.state.run == run, "N6: a second Start does not start over")
    live.startSprint(at: noon + 36)
    #expect(live.clocks == 1 && live.state.effort == nil, "N7")
}

// MARK: Pausing, closing and coming back (C)

@Test func aBlockThatEndsInAPausedWorkoutStartsAPausedRest() {
    var live = workout()
    live.startCircuit(at: noon)
    live.catchUp(to: noon + 45)
    live.pause(at: noon + 45)
    for _ in 0..<10 {
        guard var run = live.state.run else { break }
        live.take(run.skip(at: noon + 50), run)
    }
    #expect(live.state.run == nil && live.state.rest?.isPaused == true && live.state.rest?.elapsed(at: noon + 5_000) == 0, "C1")
    live.resume(at: noon + 5_000)
    #expect(live.state.rest?.elapsed(at: noon + 5_010) == 10)
}

@Test(arguments: [0.5, 25, 3_600, 2_592_000] as [TimeInterval]) func closedAndOpenedAgain(after gap: TimeInterval) throws {
    for limit in [nil, 0, 60] as [Int?] {
        var live = workout(limit: limit)
        live.startCircuit(at: noon)
        live.catchUp(to: noon + 5)
        let state = try JSONDecoder().decode(LiveState.self, from: JSONEncoder().encode(live.state))
        live = LiveWorkout(live.session, state: state)
        #expect(live.catchUp(to: noon + 5 + gap) < 5, "C2: it settles, and never loops")
        #expect(live.clocks <= 1)
        if gap > 3_000 { #expect(live.state.run == nil && (live.state.rest == nil) == (limit != nil), "C3") }
        #expect((live.state.rest?.elapsed(at: noon + 5 + gap) ?? 0) <= 1_800)
    }
}

@Test func aClockWithoutItsSetIsDropped() {
    var live = workout()
    live.state.rest = RestTimer(after: UUID(), seconds: nil, at: noon)
    live.state.effort = EffortTimer(for: UUID(), seconds: nil, at: noon)
    live.state.run = IntervalRun(blockId: UUID(), type: .hiit, phases: [RunPhase(kind: .work, seconds: nil)], at: noon)
    live.state.currentSetId = UUID()
    let opened = LiveWorkout(live.session, state: live.state)
    #expect(opened.clocks == 0 && opened.state.currentSetId == opened.order[0], "C4")
}

@Test func sprintsAndStationsThatNobodyStops() {
    var sprint = EffortTimer(for: UUID(), seconds: nil, at: noon)
    #expect(sprint.elapsed(at: noon + 86_400) == 21_600, "C5")
    sprint.pause(at: noon + 10)
    #expect(sprint.elapsed(at: noon + 86_400) == 7)
    let station = IntervalRun(blockId: UUID(), type: .hyrox, phases: [RunPhase(kind: .work, seconds: nil)], at: noon)
    #expect(station.elapsed(at: noon + 86_400) == 21_600, "C6")
}

@Test func timersSavedByAnOlderVersionStillOpen() throws {
    let old = Data(#"{"setId":"6C1F1A0B-0000-4000-8000-000000000001","start":0,"seconds":90}"#.utf8)
    let rest = try JSONDecoder().decode(RestTimer.self, from: old)
    #expect(rest.seconds == 90 && rest.isBreak == nil, "C7")
}

// MARK: Everything at once (M)

/// A user who taps anything at any time, for 300 workouts of 200 taps.
@Test(arguments: 0..<300) func aMonkeyCannotBreakTheClocks(seed: Int) throws {
    var dice = Dice(state: UInt64(seed) &* 977 &+ 13)
    var live = workout(rest: [nil, 0, 5, 90][seed % 4], limit: [nil, 0, 60][seed % 3])
    var now = noon
    var trail: [Int] = []
    for _ in 0..<200 {
        // Mostly quick taps, at times a long wait.
        now += [0, 0.05, 0.4, 3, 12, 70, 400, 20_000][Int.random(in: 0..<8, using: &dice)]
        let tap = Int.random(in: 0..<22, using: &dice)
        trail.append(tap)
        let set = live.order.randomElement(using: &dice)
        #expect(live.catchUp(to: now) < 10, "seed \(seed) loops after \(trail.suffix(8))")
        switch tap {
        case 0, 1, 2: if let set = live.state.currentSetId { live.tick(set, at: now) }
        case 3: if let set { live.tick(set, at: now) }
        case 4: if live.state.rest?.isPaused == true { if live.isPaused { live.resume(at: now) }; live.state.rest?.resume(at: now) } else { live.state.rest?.pause(at: now) }
        case 5: live.state.rest?.add(15, at: now)
        case 6: live.state.rest?.add(-15, at: now)
        case 7: _ = live.endRest(at: now)
        case 8: live.setRest([nil, 5, 120, 900][Int.random(in: 0..<4, using: &dice)], at: now)
        case 9: if live.isPaused { live.resume(at: now) } else { live.pause(at: now) }
        case 10: live.state.currentSetId = set
        case 11: live.startCircuit(at: now)
        case 12: if var run = live.state.run { live.take(run.done(at: now), run) }
        case 13: if var run = live.state.run { live.take(run.skip(at: now), run) }
        case 14: live.stopRun()
        case 15: live.startSprint(at: now)
        case 16: live.stopSprint(at: now)
        case 17: if let set, live.order.count > 4 { live.delete(set) }
        case 18: if let set { live.copy(set, entry: live.entry(for: set, setup: bar)) }
        case 19: // killed and opened again
            let state = try JSONDecoder().decode(LiveState.self, from: JSONEncoder().encode(live.state))
            live = LiveWorkout(live.session, state: state)
        case 20: // the phone's clock is changed
            let jump = [-7_200.0, 7_200][Int.random(in: 0..<2, using: &dice)]
            now += jump
            live.shiftClocks(by: jump)
        default: if let exercise = live.exercises.randomElement(using: &dice), live.exercises.count > 2, tap == 21 { live.removeExercise(exercise.id) }
        }
        live.catchUp(to: now)

        let state = live.state
        #expect(live.clocks <= 1, "seed \(seed): two clocks after \(trail.suffix(8))")
        #expect(state.rest.map { live.isDone($0.setId) } ?? true, "seed \(seed): a rest without its set after \(trail.suffix(8))")
        #expect((0...1_800).contains(state.rest?.elapsed(at: now) ?? 0) || state.rest?.seconds != nil, "seed \(seed)")
        #expect((0...900).contains(state.rest?.remaining(at: now) ?? 0), "seed \(seed): \(trail.suffix(8))")
        if live.isPaused {
            let runs = [state.rest?.isPaused, state.run?.isPaused, state.effort?.isPaused].contains(false)
            #expect(!runs, "seed \(seed): a clock runs in a paused workout after \(trail.suffix(8))")
        }
        for log in live.exercises.flatMap(\.sets) { #expect((0...1_800).contains(log.restSeconds ?? 0), "seed \(seed)") }
        if live.progress.done == live.progress.planned { #expect(state.rest == nil, "seed \(seed): rests with nothing to do after \(trail.suffix(8))") }
    }
}
