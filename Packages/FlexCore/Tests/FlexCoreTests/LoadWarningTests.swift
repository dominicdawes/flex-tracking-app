import Foundation
import Testing
@testable import FlexCore

private let today = LocalDay(number: 20_000)
private let now = Date(timeIntervalSince1970: 1_800_000_000)

/// `sets` of one muscle by days ago.
private func history(_ muscle: Muscle, _ sets: [Int: Int], role: MuscleRole = .primary) -> [DatedSet] {
    sets.flatMap { ago, count in
        (0..<count).map { _ in
            DatedSet(day: today - ago, set: WorkingSet(completedAt: now - Double(ago) * 86_400, kilograms: 50, reps: 10, rpe: 8, muscles: [MuscleUse(muscle, role)]))
        }
    }
}
private func overloads(_ sets: [DatedSet]) -> [MuscleOverload] { MuscleStats(sets, lastTrained: [:], today: today, now: now).overloads }
private let calm = TrainingLoad(loads: [:], today: today)

@Test func aMuscleFarAboveItsUsualWeekIsTooMuch() throws {
    let found = try #require(overloads(history(.chest, [0: 8, 2: 8, 8: 6, 15: 6, 22: 6, 40: 6])).first)
    #expect(found.muscle == .chest && found.sets == 16 && found.usual == 8.5)
    #expect(found.ratio > 1.8 && found.ratio < 1.9)
}

@Test func aSteadyHardWeekIsFine() {
    #expect(overloads(history(.chest, [0: 10, 3: 10, 7: 10, 10: 10, 14: 10, 17: 10, 21: 10, 24: 10, 40: 10])).isEmpty)
}

@Test func fewSetsAreNeverTooMuch() {
    #expect(overloads(history(.calves, [0: 9, 40: 3])).isEmpty)
    #expect(!overloads(history(.calves, [0: 10, 40: 3])).isEmpty)
    // Twelve sets as a helping muscle count as six.
    #expect(overloads(history(.triceps, [0: 12], role: .secondary) + history(.chest, [40: 3])).isEmpty)
}

@Test func withoutFourWeeksThereIsNoUsualWeek() {
    #expect(overloads(history(.chest, [0: 20, 26: 1])).isEmpty)
    #expect(!overloads(history(.chest, [0: 20, 27: 1])).isEmpty)
}

@Test func restEndsTheWarning() {
    #expect(overloads(history(.chest, [6: 16, 12: 4, 40: 4])).isEmpty)
}

@Test func theFurthestAboveComesFirst() {
    let sets = history(.chest, [0: 12, 10: 6, 40: 4]) + history(.biceps, [0: 12, 40: 4])
    #expect(overloads(sets).map(\.muscle) == [.biceps, .chest])
}

@Test func theWarningSaysWhatIsTooMuch() throws {
    #expect(LoadWarning(muscles: [], load: calm) == nil)
    func warning(_ muscles: Muscle...) -> LoadWarning? {
        LoadWarning(muscles: muscles.map { MuscleOverload(muscle: $0, sets: 20, usual: 9) }, load: calm)
    }
    #expect(warning(.chest)?.sentence == "Far more sets than usual for your chest. An easier day would help.")
    #expect(warning(.chest, .triceps)?.names == "chest and triceps")
    #expect(warning(.chest, .triceps, .lats, .calves)?.names == "chest, triceps and 2 more")
    #expect(warning(.chest)?.advice.first?.contains("until it feels fresh") == true)
    #expect(warning(.calves)?.advice.first?.contains("until they feel fresh") == true)
    #expect(warning(.chest)?.advice.contains { $0.contains("about 9 sets") } == true)

    var load = calm
    for state in TrainingState.allCases {
        load.state = state
        let found = LoadWarning(muscles: [], load: load)
        #expect((found != nil) == [.overtrained, .overtrainingRisk].contains(state))
        if let found { #expect(found.sentence == state.hint && found.advice.first?.contains("rest day") == true) }
    }
}

@Test func aGroupFiltersByMainMuscles() {
    let bench = Exercise(name: "Bench", muscles: [MuscleUse(.chest, .primary), MuscleUse(.triceps, .secondary)])
    #expect(bench.isMainly(.chest) && !bench.isMainly(.arms))
}
