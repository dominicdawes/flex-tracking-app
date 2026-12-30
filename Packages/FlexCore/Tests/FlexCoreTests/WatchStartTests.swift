import Foundation
import Testing
@testable import FlexCore

private let noon = Date(timeIntervalSince1970: 1_798_000_000)

private func workout(sets: Int = 0) -> LiveWorkout {
    let id = UUID()
    var live = LiveWorkout(Session(name: "Push", start: noon, blocks: [
        SessionBlock(exercises: [SessionExercise(exerciseId: UUID(), name: "Bench", targets: [SetTarget(id: id, reps: 8), SetTarget(reps: 8)])]),
    ]))
    if sets > 0 { live.apply(SetLog(id: id, reps: 8, completedAt: noon + 5)) }
    return live
}

@Test func aWorkoutEndedAtOnceIsNotKept() {
    #expect(workout().short(at: noon + 1) == .drop)
    #expect(workout().short(at: noon + 14.9) == .drop)
    #expect(workout().short(at: noon + 15) == .ask)
    #expect(workout().short(at: noon + 59) == .ask)
    #expect(workout().short(at: noon + 60) == nil)
}

@Test func aLoggedSetIsNeverDroppedWithoutAQuestion() {
    #expect(workout(sets: 1).short(at: noon + 10) == .ask)
    #expect(workout(sets: 1).shortText(at: noon + 10) == "You started 10 seconds ago and logged 1 set.")
    #expect(workout().shortText(at: noon + 40) == "You started 40 seconds ago and logged nothing.")
}

@Test func aClockThatWasSetBackDropsNothing() {
    #expect(workout().short(at: noon - 3600) == nil)
}

@Test func theStartCountsFromReadyToOne() {
    let count = StartCount(at: noon)
    let seen = stride(from: 0.0, to: 5, by: 0.5).map { count.step(at: noon + $0)?.text ?? "over" }
    #expect(seen == ["Ready", "Ready", "3", "3", "2", "2", "1", "1", "over", "over"])
    #expect(count.step(at: noon - 100) == .ready)
    #expect(count.part(at: noon) == 1)
    #expect(count.part(at: noon + 1) == 1)
    #expect(count.part(at: noon + 2.5) == 0.5)
    #expect(count.part(at: noon + 60) == 0)
    #expect(count.taps(after: noon) == [noon + 1, noon + 2, noon + 3, noon + 4])
    #expect(count.taps(after: noon + 2.5).count == 2)
}

@Test func aScrollEndsOnOneOfTheTwoPages() {
    var scroll = PageScroll()
    scroll.turn(by: 0.25) // a sleeve
    #expect(scroll.place == 0.125)
    scroll.settle()
    #expect(scroll.place == 0)
    scroll.turn(by: 0.78) // a quarter turn
    #expect(scroll.place == 0.39)
    scroll.settle()
    #expect(scroll.isAtEnd)
    scroll.turn(by: 50)
    #expect(scroll.place == 1)
    scroll.turn(by: -1)
    scroll.settle()
    #expect(scroll.place == 0)
    scroll.turn(by: -50)
    #expect(scroll.place == 0)
}

@Test func aFastSwipeTurnsThePageAndASlowOneSpringsBack() {
    var scroll = PageScroll()
    scroll.move(to: 0.1)
    scroll.settle(aim: 0.9)
    #expect(scroll.isAtEnd)
    scroll.move(to: 0.9)
    scroll.settle(aim: 0.95)
    #expect(scroll.isAtEnd)
}
