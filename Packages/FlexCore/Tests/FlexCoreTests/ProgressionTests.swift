import Foundation
import Testing
@testable import FlexCore

private let day = Date(timeIntervalSince1970: 1_800_000_000)

private func lb(_ pounds: Double) -> Weight { Weight(hundredths: Int(pounds * 100), unit: .lb) }

/// What was planned and done, such as 3 sets of 8 at 185.
private func past(_ planned: Int, _ reps: [Int], at weight: Double?, count: Int? = nil) -> SessionExercise {
    let targets = (0..<(count ?? reps.count)).map { _ in SetTarget(reps: planned, load: weight.map(lb)) }
    return SessionExercise(name: "Bench", targets: targets, sets: zip(targets, reps).map { target, reps in
        SetLog(id: target.id, load: weight.map { Load(lb($0)) }, reps: reps, completedAt: day)
    })
}

private func today(_ reps: Int = 8, sets: Int = 3) -> SessionExercise {
    SessionExercise(name: "Bench", targets: [SetTarget(type: .warmUp, reps: 10)] + (0..<sets).map { _ in SetTarget(reps: reps) })
}

private let bar = LoadSetup(kind: .barbell, unit: .lb)

private func next(_ kind: ProgressionRule.Kind, _ history: [SessionExercise], from plan: SessionExercise = today(), setup: LoadSetup = bar, edit: (inout ProgressionRule) -> Void = { _ in }) -> SessionExercise {
    var rule = ProgressionRule(kind), exercise = plan
    edit(&rule)
    exercise.progress(by: rule, past: history, setup: setup)
    return exercise
}

private func work(_ exercise: SessionExercise) -> [SetTarget] { exercise.targets.filter { $0.type == .working } }

@Test func linearAddsWeightOnlyAfterEveryRep() {
    let hit = next(.linear, [past(8, [8, 8, 9], at: 185)])
    #expect(work(hit).map(\.load) == [lb(190), lb(190), lb(190)] && hit.reason == "+5 lb: you hit 8, 8, 9 last time")
    #expect(hit.targets[0].load == nil, "Warm-ups stay as planned")
    let missed = next(.linear, [past(8, [8, 8, 7], at: 185)])
    #expect(work(missed)[0].load == lb(185) && missed.reason == "Same weight: you did 8, 8, 7 last time")
    #expect(work(next(.linear, [past(8, [8, 8], at: 185, count: 3)]))[0].load == lb(185), "A skipped set is a miss")
    #expect(next(.linear, [past(8, [8, 8, 8], at: 185)]).reason == "+5 lb: you hit 3 × 8 last time")
}

@Test func threeMissesTakeTenPercentOff() {
    let misses = Array(repeating: past(8, [7, 6, 5], at: 185), count: 3)
    let stalled = next(.linear, misses)
    #expect(work(stalled)[0].load == lb(165) && stalled.reason == "−10%: 3 misses in a row at 185 lb")
    #expect(work(next(.linear, Array(misses.prefix(2))))[0].load == lb(185))
    #expect(work(next(.linear, [misses[0], misses[0], past(8, [7, 7, 7], at: 180)]))[0].load == lb(185), "Another weight does not count")
    #expect(work(next(.linear, [misses[0], misses[0], past(8, [8, 8, 8], at: 185), misses[0]]))[0].load == lb(185))
}

@Test func greyskullDoublesTheStep() {
    let plan = today(5)
    #expect(work(next(.greyskull, [past(5, [5, 5, 7], at: 100)], from: plan))[0].load == lb(105))
    let double = next(.greyskull, [past(5, [5, 5, 10], at: 100)], from: plan)
    #expect(work(double)[0].load == lb(110) && double.reason == "+10 lb: 10 reps on the last set, and 5 was the target")
    #expect(work(next(.greyskull, [past(5, [5, 5, 4], at: 100)], from: plan))[0].load == lb(100))
}

@Test func doubleClimbsTheRangeThenAddsWeight() {
    #expect(work(next(.double, [])).map(\.reps) == [8, 8, 8])
    let up = next(.double, [past(9, [9, 9, 9], at: 60)])
    #expect(work(up).map(\.reps) == [10, 10, 10] && work(up)[0].load == lb(60) && up.reason == "+1 rep: you hit 3 × 9 last time")
    let top = next(.double, [past(12, [12, 12, 13], at: 60)])
    #expect(work(top).map(\.reps) == [8, 8, 8] && work(top)[0].load == lb(65))
    let missed = next(.double, [past(10, [10, 9, 8], at: 60)])
    #expect(work(missed).map(\.reps) == [10, 10, 10] && work(missed)[0].load == lb(60))
}

@Test func tripleAddsSetsBeforeWeight() {
    let more = next(.triple, [past(12, [12, 12, 12], at: 60)])
    #expect(work(more).count == 4 && work(more).allSatisfy { $0.reps == 8 && $0.load == lb(60) } && Set(more.targets.map(\.id)).count == 5)
    #expect(work(next(.triple, [past(8, [8, 8, 8, 8], at: 60)])).count == 4, "The added set stays")
    let full = next(.triple, [past(12, [12, 12, 12, 12], at: 60)]) { $0.mostSets = 4 }
    #expect(work(full).count == 3 && work(full)[0].load == lb(65))
}

@Test func timeAddsSeconds() {
    func hold(_ planned: Int, _ held: Int) -> SessionExercise {
        let target = SetTarget(seconds: planned)
        return SessionExercise(name: "Plank", targets: [target], sets: [SetLog(id: target.id, seconds: held, completedAt: day)])
    }
    let plan = SessionExercise(name: "Plank", targets: [SetTarget(seconds: 30)])
    #expect(next(.time, [hold(45, 50)], from: plan).targets[0].seconds == 55)
    #expect(next(.time, [hold(45, 40)], from: plan).targets[0].seconds == 45)
    #expect(next(.time, Array(repeating: hold(60, 40), count: 3), from: plan).targets[0].seconds == 50)
    #expect(next(.time, [past(8, [8], at: 60)], from: today()).reason == nil, "Reps are not time")
}

/// A target that nobody can load is no target (S37).
@Test func newWeightsExistInThisGym() {
    var pins = LoadSetup(kind: .machine, unit: .lb)
    pins.choices = GearSizes([10_000, 11_500, 13_000], unit: .lb)
    #expect(work(next(.linear, [past(8, [8, 8, 8], at: 100)], setup: pins))[0].load == lb(115))
    #expect(next(.linear, [past(8, [8, 8, 8], at: 130)], setup: pins).reason == "Same weight: this is the heaviest one here")
    #expect(work(next(.linear, Array(repeating: past(8, [5, 5, 5], at: 130), count: 3), setup: pins))[0].load == lb(115))
    var plates = bar
    plates.plateSizes = GearSizes([500, 1_000, 4_500], unit: .lb)
    #expect(work(next(.linear, [past(8, [8, 8, 8], at: 185)], setup: plates))[0].load == lb(195), "Two 5s are the smallest pair")
}

@Test func withoutHistoryThePlanStays() {
    let plan = today()
    #expect(next(.linear, [], from: plan) == plan)
    #expect(next(.linear, [SessionExercise(name: "Imported", sets: [SetLog(reps: 5, completedAt: day)])], from: plan) == plan)
}

@Test func aHeavyDayDoesNotSetALightDay() {
    let id = UUID(), heavy = UUID(), light = UUID()
    func session(_ workout: UUID, _ exercise: SessionExercise, at date: Date) -> Session {
        var exercise = exercise
        exercise.exerciseId = id
        return Session(workoutId: workout, name: "", start: date, blocks: [SessionBlock(exercises: [exercise])])
    }
    let old = [session(heavy, past(5, [5, 5, 5], at: 225), at: day), session(light, past(12, [12, 12, 12], at: 135), at: day - 86_400)]
    var now = session(light, today(12), at: day + 86_400)
    now.progress(rules: [id: ProgressionRule(.linear)], past: old) { _ in bar }
    #expect(work(now.blocks[0].exercises[0])[0].load == lb(140))
    // Day A and day B with the same sets share their progress.
    var other = session(UUID(), today(5), at: day + 86_400)
    other.progress(rules: [id: ProgressionRule(.linear)], past: old) { _ in bar }
    #expect(work(other.blocks[0].exercises[0])[0].load == lb(230))
}

// MARK: Medals (C2)

@Test func medalsComeAsSetsAreDone() throws {
    let old = [ExerciseSet(day: LocalDay(number: 1), kilograms: 100, reps: 5), ExerciseSet(day: LocalDay(number: 1), kilograms: 80, reps: 10)]
    let records = try #require(LiftRecords(old))
    func set(_ kilograms: Double, _ reps: Int, _ order: Double, _ type: SetType = .working) -> SetLog {
        SetLog(type: type, load: Load(Weight(hundredths: Int(kilograms * 100), unit: .kg)), reps: reps, completedAt: day + order)
    }
    let sets = [set(120, 1, 0, .warmUp), set(100, 5, 1), set(100, 6, 2), set(105, 1, 3), set(105, 1, 4), set(80, 11, 5), set(60, 20, 6)]
    let medals = records.medals(for: sets)
    #expect(medals[sets[0].id] == nil && medals[sets[1].id] == nil, "Warm-ups and ties win nothing")
    #expect(medals[sets[2].id] == [.oneRepMax, .reps])
    #expect(medals[sets[3].id] == [.weight] && medals[sets[4].id] == [.volume])
    // 500 + 600 + 105 + 105 kg is more than the 1300 kg of the best day.
    #expect(medals[sets[5].id] == [.reps] && medals[sets[6].id] == nil)
    #expect(LiftRecords([]) == nil, "The first time has nothing to beat")
}
