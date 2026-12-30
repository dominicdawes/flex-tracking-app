import Foundation
import Testing
@testable import FlexCore

// Rows F1 to F9 of docs/TIMERS.md.

private let noon = Date(timeIntervalSince1970: 1_798_000_000)
private let bar = LoadSetup(kind: .barbell, unit: .lb)
private let minute: TimeInterval = 60

private func bench(rest: Int? = 90) -> LiveWorkout {
    LiveWorkout(Session(name: "Push", start: noon, blocks: [
        SessionBlock(restSeconds: rest, exercises: [
            SessionExercise(exerciseId: UUID(), name: "Bench", targets: (0..<3).map { _ in SetTarget(reps: 8) }),
        ]),
    ]))
}

private extension LiveWorkout {
    mutating func doSet(at now: Date) {
        guard let id = state.currentSetId, let log = finished(id, entry: entry(for: id, setup: bar), at: now) else { return }
        apply(log)
        moveOn(from: id, at: now)
        touch(at: now)
    }
}

@Test func aQuietWorkoutAsksThenEnds() {
    var live = bench(rest: nil)
    #expect(live.quiet(at: noon + 14 * minute) == .active)
    live.doSet(at: noon + 10 * minute)
    #expect(live.quiet(at: noon + 24 * minute) == .active)
    #expect(live.quiet(at: noon + 25 * minute) == .ask)
    #expect(live.quiet(at: noon + 40 * minute) == .forgotten)
    #expect(live.nextQuietCheck(after: noon + 11 * minute) == noon + 25 * minute)
    #expect(live.nextQuietCheck(after: noon + 25 * minute) == noon + 40 * minute)
    #expect(live.nextQuietCheck(after: noon + 40 * minute) == nil) // never a loop
    // The next morning, it ends at the last set.
    let done = live.finished(at: live.lastDone!.completedAt, rpe: nil, notes: "")
    #expect(done.activeSeconds == 10 * minute)
}

@Test func anyTouchAnswersTheQuestion() {
    var live = bench()
    live.touch(at: noon + 16 * minute)
    #expect(live.quiet(at: noon + 30 * minute) == .active)
    #expect(live.quiet(at: noon + 31 * minute) == .ask)
}

@Test func aMutedWorkoutIsNotAskedButStillEnds() {
    var live = bench()
    live.muteQuestion()
    #expect(live.askDate == nil)
    #expect(live.quiet(at: noon + 179 * minute) == .active)
    #expect(live.quiet(at: noon + 180 * minute) == .forgotten)
}

@Test func aPausedWorkoutIsLeftAlone() {
    var live = bench()
    live.pause(at: noon + 5 * minute)
    #expect(live.quiet(at: noon + 600 * minute) == .active)
    live.resume(at: noon + 600 * minute)
    #expect(live.quiet(at: noon + 614 * minute) == .active)
}

@Test func runningClocksAreNotQuiet() {
    func workout(_ target: SetTarget) -> LiveWorkout {
        LiveWorkout(Session(name: "Run", start: noon, blocks: [
            SessionBlock(exercises: [SessionExercise(exerciseId: UUID(), name: "Run", targets: [target])]),
        ]))
    }
    // Only the user can stop this one, so it counts for two hours.
    var live = workout(SetTarget(meters: 5_000))
    live.startEffort(live.state.currentSetId!, entry: SetEntry(meters: 5_000), at: noon, countIn: 0)
    #expect(live.quiet(at: noon + 134 * minute) == .active)
    #expect(live.quiet(at: noon + 135 * minute) == .ask)
    #expect(live.quiet(at: noon + 600 * minute) == .forgotten)
    // This one ends by itself, and is quiet from then on.
    live = workout(SetTarget(seconds: 1_200))
    let id = live.state.currentSetId!
    live.startEffort(id, entry: SetEntry(seconds: 1_200), at: noon, countIn: 0)
    #expect(live.quiet(at: noon + 34 * minute) == .active)
    #expect(live.quiet(at: noon + 35 * minute) == .ask)
}

@Test func aLimitedRestIsNotQuiet() {
    var live = bench(rest: 600)
    live.doSet(at: noon)
    #expect(live.quiet(at: noon + 24 * minute) == .active)
    #expect(live.quiet(at: noon + 25 * minute) == .ask)
}

@Test func aForgottenWorkoutWithoutSetsIsPaused() {
    var live = bench()
    live.touch(at: noon + 3 * minute)
    live.pauseForgotten()
    #expect(live.isPaused)
    #expect(live.elapsed(at: noon + 600 * minute) == 3 * minute)
}

@Test func endingAtTheLastSetDropsLaterPauses() {
    var live = bench()
    live.pause(at: noon + 1 * minute)
    live.resume(at: noon + 2 * minute)
    live.doSet(at: noon + 10 * minute)
    live.pause(at: noon + 12 * minute)
    live.resume(at: noon + 13 * minute)
    let done = live.finished(at: noon + 10 * minute, rpe: nil, notes: "")
    #expect(done.pauses.count == 1)
    #expect(done.activeSeconds == 9 * minute)
}

@Test func anOldSavedWorkoutStillOpens() throws {
    let state = LiveState(sessionId: UUID())
    let data = try JSONEncoder().encode(state)
    #expect(!String(decoding: data, as: UTF8.self).contains("lastTouch"))
    #expect(try JSONDecoder().decode(LiveState.self, from: data) == state)
}

@Test func theHeartRateStopsAtTheLastSet() {
    var live = bench(), heart = HeartLog(sessionId: UUID())
    heart.add(HeartReading(date: noon + 1, bpm: 150))
    live.doSet(at: noon + 60)
    heart.update(for: live)
    heart.add(HeartReading(date: noon + 900, bpm: 70))
    heart.update(for: live)
    #expect(heart.whole?.average == 110)
    heart.endAtLastSet()
    #expect(heart.whole?.average == 150)
}
