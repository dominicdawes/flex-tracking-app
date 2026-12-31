import Foundation
import Testing
@testable import FlexCore

private let noon = Date(timeIntervalSince1970: 1_798_000_000)
private func pounds(_ value: Double) -> Weight { Weight(hundredths: Int(value * 100), unit: .lb) }

/// The same shuffle on every run.
private struct Dice: RandomNumberGenerator {
    var state: UInt64 = 7
    mutating func next() -> UInt64 {
        state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
        return state
    }
}

// MARK: Rest timer (M12)

@Test func restCountsDownFromDates() {
    var rest = RestTimer(after: UUID(), seconds: 90, at: noon)
    #expect(rest.remaining(at: noon + 30) == 60)
    #expect(rest.end == noon + 90)
    rest.add(15, at: noon + 30)
    #expect(rest.remaining(at: noon + 30) == 75)
    rest.add(-60, at: noon + 30)
    #expect(rest.remaining(at: noon + 30) == 15)
    rest.add(-15, at: noon + 30)
    #expect(rest.isOver(at: noon + 30))
    #expect(rest.remaining(at: noon + 5_000) == 0)
}

@Test func pausedRestStandsStill() {
    var rest = RestTimer(after: UUID(), seconds: 90, at: noon)
    rest.pause(at: noon + 10)
    rest.pause(at: noon + 20)
    #expect(rest.remaining(at: noon + 3_600) == 80 && rest.end == nil)
    rest.resume(at: noon + 3_600)
    #expect(rest.remaining(at: noon + 3_610) == 70)
    #expect(rest.elapsed(at: noon + 3_610) == 20)
}

@Test func restWithNoLengthCountsUp() throws {
    var rest = RestTimer(after: UUID(), seconds: nil, at: noon)
    #expect(rest.remaining(at: noon + 100) == nil && rest.elapsed(at: noon + 100) == 100 && !rest.isOver(at: noon + 9_999))
    rest.add(15, at: noon)
    #expect(rest.seconds == nil)
    #expect(try JSONDecoder().decode(RestTimer.self, from: JSONEncoder().encode(rest)) == rest)
    #expect(RestTimer(after: UUID(), seconds: 5_000, at: noon).seconds == 900)
}

// MARK: Interval engine

private func block(_ type: BlockType, stations: Int = 1, _ change: (inout Block) -> Void = { _ in }) -> SessionBlock {
    var plan = Block(new: type)
    for _ in 0..<max(stations, type.minimumExercises) { plan.add(UUID()) }
    change(&plan)
    return SessionBlock(
        type: plan.type, rounds: plan.rounds, workSeconds: plan.workSeconds, restSeconds: plan.restSeconds,
        options: plan.options, exercises: plan.exercises.map { SessionExercise(exerciseId: $0.exerciseId, name: "Station", targets: $0.targets) }
    )
}

private func run(_ block: SessionBlock) -> IntervalRun {
    var dice = Dice()
    return block.run(at: noon, using: &dice)
}

@Test func tabataRunsByItself() {
    var run = run(block(.tabata))
    #expect(run.rounds == 8 && run.current?.kind == .work && run.remaining(at: noon + 5) == 15)
    #expect(run.advance(to: noon + 19).isEmpty)
    #expect(run.advance(to: noon + 25).map(\.date) == [noon + 20])
    #expect(run.current?.kind == .rest && run.remaining(at: noon + 25) == 5 && run.round == 2)
    // Four minutes later, after a lock or a force-quit, everything is caught up.
    let ended = run.advance(to: noon + 4 * 60)
    #expect(run.isFinished && ended.last?.date == noon + 230)
    #expect(ended.filter { $0.phase.kind == .work }.count == 7)
}

@Test func pausingAnIntervalStopsItsClock() {
    var run = run(block(.tabata))
    run.pause(at: noon + 5)
    #expect(run.advance(to: noon + 900).isEmpty && run.remaining(at: noon + 900) == 15 && run.upcoming().isEmpty)
    run.resume(at: noon + 900)
    #expect(run.remaining(at: noon + 905) == 10)
    #expect(run.upcoming().first?.date == noon + 915)
}

@Test func skippedWorkIsNotDone() {
    var run = run(block(.hiit))
    let skipped = run.skip(at: noon + 10)
    #expect(skipped.map(\.isDone) == [false] && run.current?.kind == .rest)
    let rest = run.skip(at: noon + 12)
    #expect(rest.first?.phase.kind == .rest && run.current?.kind == .work && run.remaining(at: noon + 12) == 40)
    let early = run.done(at: noon + 30)
    #expect(early.first?.isDone == true && early.first?.seconds == 18)
}

@Test func circuitWithRepsWaitsForTheUser() {
    var run = run(block(.circuit, stations: 2) { $0.setRounds(2); $0.restSeconds = 20 })
    #expect(run.remaining(at: noon + 500) == nil && run.advance(to: noon + 500).isEmpty)
    #expect(run.done(at: noon + 60).first?.seconds == 60)
    #expect(run.current?.kind == .rest && run.remaining(at: noon + 70) == 10)
    // The rest ends alone, then the second station waits again.
    #expect(run.advance(to: noon + 300).count == 1 && run.current?.kind == .work && run.elapsed(at: noon + 300) == 220)
    #expect(run.upcoming().isEmpty)
}

@Test func emomFinishesARoundEachMinute() {
    let block = block(.emom, stations: 2) { $0.setRounds(3) }
    var run = run(block)
    let ended = run.advance(to: noon + 125)
    #expect(ended.map(\.date) == [noon + 60, noon + 120])
    #expect(ended[1].phase.targetIds == block.exercises.map { $0.targets[1].id })
}

@Test func hyroxKeepsASplitForEveryStation() {
    let block = block(.hyrox, stations: 2) { $0.setRounds(2) }
    var live = LiveWorkout(Session(name: "Hyrox", start: noon, blocks: [block])), run = run(block)
    var now = noon
    for split in [300, 95, 310, 102] {
        now += Double(split)
        let logs = live.logs(for: run.done(at: now)) { _ in SetEntry(reps: 10) }
        logs.forEach { live.apply($0) }
    }
    #expect(run.isFinished && live.progress == (4, 4) && live.isComplete)
    #expect(live.exercises[0].sets.map(\.seconds) == [300, 310] && live.exercises[1].sets.map(\.seconds) == [95, 102])
}

@Test func shufflingKeepsEveryStation() {
    func order(_ shuffle: Shuffle) -> [[UUID]] {
        let block = block(.circuit, stations: 6) { $0.options.shuffle = shuffle; $0.setRounds(3) }
        let owner = Dictionary(uniqueKeysWithValues: block.exercises.flatMap { exercise in exercise.targets.map { ($0.id, exercise.id) } })
        let work = run(block).phases.filter { $0.kind == .work }
        let rounds = (1...3).map { round in work.filter { $0.round == round }.compactMap { owner[$0.targetIds[0]] } }
        #expect(rounds.allSatisfy { Set($0) == Set(block.exercises.map(\.id)) })
        if shuffle == .off { #expect(rounds[0] == block.exercises.map(\.id)) }
        return rounds
    }
    #expect(Set(order(.off)).count == 1)
    #expect(Set(order(.once)).count == 1)
    #expect(Set(order(.everyRound)).count > 1)
}

@Test(arguments: BlockType.allCases.filter(\.isInterval))
func everyIntervalBlockFinishes(type: BlockType) throws {
    var run = run(block(type, stations: 2) {
        $0.options.startDelaySeconds = 5
        $0.options.warmUpSeconds = 60
        $0.options.coolDownSeconds = 30
    })
    #expect(run.phases.first?.kind == .startDelay && run.phases.last?.kind == .coolDown)
    #expect(try JSONDecoder().decode(IntervalRun.self, from: JSONEncoder().encode(run)) == run)
    var now = noon, taps = 0
    while !run.isFinished, taps < 200 {
        now += 3_600
        if run.advance(to: now).isEmpty { _ = run.done(at: now) }
        taps += 1
    }
    #expect(run.isFinished && run.current == nil && run.done(at: now).isEmpty)
}

// MARK: Plates (S25)

@Test func platesUseTheFewest() {
    #expect(PlateMath.fewest(for: 6_000, unit: .lb).plates == [3_500, 2_500])
    #expect(PlateMath.fewest(for: 0, unit: .lb).plates.isEmpty)
    #expect(PlateMath.fewest(for: 5_600, unit: .lb) == ([4_500, 1_000], 100))
    for unit in WeightUnit.allCases {
        let smallest = PlateMath.sizes(unit).last!
        for steps in 1...160 {
            let made = PlateMath.fewest(for: steps * smallest, unit: unit)
            #expect(made.plates.reduce(0, +) == steps * smallest && made.missing == 0)
        }
    }
}

/// The smoke test's numbers: one 45 and one 10 on each side of a 45 lb bar.
@Test func barbellPlatesIncludeTheBar() {
    var setup = LoadSetup(kind: .barbell, unit: .lb)
    let load = setup.load(plates: [1_000, 4_500])
    #expect(load.total == pounds(155) && load.selected == pounds(155))
    #expect(setup.detail(for: load) == "45 + 10 per side · 45 lb bar")
    #expect(setup.plates(for: load).plates == [4_500, 1_000])
    #expect(setup.plates(for: Load(pounds(135))) == ([4_500], true))
    #expect(setup.plates(for: Load(pounds(136))) == ([4_500], false))
    #expect(setup.plates(for: Load(pounds(30))) == ([], false), "Lighter than the bar")
    setup.loading = .singleStack
    #expect(setup.load(plates: [4_500]).total == pounds(90))
}

@Test func machinesAddTheirOwnWeight() {
    let setup = LoadSetup(kind: .machine, unit: .lb, base: pounds(75))
    let load = setup.load(selected: pounds(145))
    #expect(load.total == pounds(220) && load.selected == pounds(145))
    #expect(setup.detail(for: load) == "220 lb with the machine")
    #expect(setup.load(plates: [4_500, 4_500]).selected == pounds(180))
    let unknown = LoadSetup(kind: .machine, unit: .lb)
    #expect(unknown.load(selected: pounds(145)).total == pounds(145) && unknown.detail(for: unknown.load(selected: pounds(145))) == nil)
}

@Test func dumbbellsCountBothHands() {
    var setup = LoadSetup(kind: .dumbbell, unit: .lb)
    #expect(setup.load(selected: pounds(50)).total == pounds(100) && setup.load(selected: pounds(50)).selected == pounds(50))
    #expect(!setup.canUsePlates)
    setup.hands = 1
    #expect(setup.load(selected: pounds(50)).total == pounds(50))
    #expect(LoadSetup(kind: .dumbbell, unit: .lb, base: nil, last: setup.load(selected: pounds(40))).hands == 1)
}

@Test func platesAreRememberedFromLastTime() {
    var setup = LoadSetup(kind: .barbell, unit: .kg)
    setup.bar = Bar.ezBar.usualWeight(.kg)
    let again = LoadSetup(kind: .barbell, unit: .lb, base: nil, last: setup.load(plates: [1_000]))
    #expect(again.usesPlates && again.unit == .kg && again.bar == Bar.ezBar.usualWeight(.kg))
    #expect(!LoadSetup(kind: .barbell, unit: .lb, base: nil, last: Load(pounds(100))).usesPlates)
}

@Test func theExerciseDecidesTheBar() {
    let hex = ExerciseBar(.trapBar, weight: pounds(55))
    #expect(hex.summary(in: .kg) == "Hex bar, 55 lb")
    #expect(ExerciseBar().summary(in: .lb) == "Standard barbell, 45 lb" && ExerciseBar(.training).summary(in: .kg) == "Training barbell, 15 kg")
    var live = LiveWorkout(Session(name: "Pull", start: noon, blocks: [lifting([SetTarget(reps: 5)], name: "Deadlift")]))
    let exercise = live.exercises[0]
    #expect(live.setup(exercise, kind: .barbell, unit: .lb).bar == pounds(45))
    var last = exercise
    last.sets = [SetLog(load: bar.load(plates: [4_500]), reps: 5, completedAt: noon)]
    live.lastTimes = [exercise.id: LastPerformance(date: noon, gymName: nil, exercise: last, isSameMachine: true)]
    let setup = live.setup(exercise, kind: .barbell, unit: .lb, bar: hex)
    #expect(setup.usesPlates && setup.bar == pounds(55))
    #expect(live.entry(for: live.order[0], setup: setup).load?.total == pounds(145), "The same plates on the new bar")
    #expect(live.setup(exercise, kind: .machine, unit: .lb, bar: hex).bar == nil)
}

@Test func changingTheEquipmentDropsItsGear() {
    var exercise = Exercise(name: "Row", defaultEquipment: .barbell, equipmentId: UUID(), bar: ExerciseBar(.ezBar))
    exercise.dropUnusedGear()
    #expect(exercise.equipmentId == nil && exercise.bar?.kind == .ezBar)
    exercise.defaultEquipment = .machine
    exercise.dropUnusedGear()
    #expect(exercise.bar == nil)
}

@Test func bandsHelpOrResist() {
    let red = Equipment(kind: .band, name: "Red", baseWeight: pounds(20)), black = Equipment(kind: .band, name: "Black", baseWeight: pounds(30))
    let pullUp = LoadSetup(kind: .bodyweight, unit: .lb).load(selected: pounds(0))
    let helped = pullUp.with(bands: [red, black], isHelping: true)
    #expect(helped?.total == pounds(-50) && helped?.selected == pounds(0) && helped?.parts?.band == "Red + Black")
    #expect(Load(pounds(135)).with(bands: [red], isHelping: false)?.total == pounds(155))
    #expect(helped?.with(bands: [], isHelping: true)?.total == pounds(0))
    let heavier = LoadSetup(kind: .bodyweight, unit: .lb).load(selected: pounds(10)).keepingBands(of: helped)
    #expect(heavier.total == pounds(-40) && heavier.selected == pounds(10) && heavier.parts?.band == "Red + Black")
    #expect(Load(pounds(10)).keepingBands(of: Load(pounds(20))) == Load(pounds(10)))
}

// MARK: Logging sets (M6)

private func lifting(_ targets: [SetTarget], rest: Int? = 90, name: String = "Bench") -> SessionBlock {
    SessionBlock(restSeconds: rest, exercises: [SessionExercise(exerciseId: UUID(), name: name, targets: targets)])
}

private let bar = LoadSetup(kind: .barbell, unit: .lb)

private func finish(_ live: inout LiveWorkout, _ id: UUID, _ change: (inout SetEntry) -> Void = { _ in }, at date: Date = noon) throws {
    var entry = live.entry(for: id, setup: bar)
    change(&entry)
    let log = try #require(live.finished(id, entry: entry, at: date))
    live.apply(log)
    live.moveOn(from: id, at: date)
}

@Test func theNextSetFollowsTheLastOne() throws {
    var live = LiveWorkout(Session(name: "Push", start: noon, blocks: [lifting((0..<3).map { _ in SetTarget(reps: 8, load: pounds(135)) })]))
    let ids = live.order
    #expect(live.state.currentSetId == ids[0] && live.entry(for: ids[0], setup: bar).load == Load(pounds(135)))
    try finish(&live, ids[0]) { $0.load = Load(pounds(145)); $0.reps = 7 }
    #expect(live.isDone(ids[0]) && live.state.currentSetId == ids[1])
    #expect(live.state.rest?.end == noon + 90 && live.state.rest?.setId == ids[0])
    let next = live.entry(for: ids[1], setup: bar)
    #expect(next.load == Load(pounds(145)) && next.reps == 8, "The new weight carries on. The planned reps stay.")
    let rested = live.endRest(at: noon + 60)
    #expect(rested?.restSeconds == 60 && rested?.revision == 2 && live.log(ids[0])?.restSeconds == 60)
    #expect(live.volume(in: .lb).rounded() == 145 * 7)
    try finish(&live, ids[1])
    let late = live.endRest(at: noon + 900)
    #expect(late?.restSeconds == 90, "A timer that ran out took its own length")
    live.state.rest = RestTimer(after: ids[1], seconds: nil, at: noon)
    let ahead = live.endRest(at: noon + 200, byFinishing: ids[2])
    #expect(ahead?.restSeconds == 200 - 24 && live.state.rest == nil, "Without the 8 reps, at 3 seconds each")
    live.state.rest = RestTimer(after: ids[1], seconds: 120, at: noon)
    #expect(live.endRest(at: noon + 10, byFinishing: ids[2]) == nil, "Too short for a set, so it was ticked late")
}

@Test func pyramidWeightsAreNotOverwritten() throws {
    let targets = [(12, 95), (10, 115), (8, 135)].map { SetTarget(reps: $0.0, load: pounds(Double($0.1))) }
    var live = LiveWorkout(Session(name: "Push", start: noon, blocks: [lifting(targets)]))
    try finish(&live, live.order[0]) { $0.load = Load(pounds(100)) }
    #expect(live.entry(for: live.order[1], setup: bar).load == Load(pounds(115)))
}

@Test func aNewWorkoutStartsFromLastTime() {
    let block = lifting([SetTarget(type: .warmUp, reps: 12), SetTarget(reps: 8), SetTarget(reps: 8), SetTarget(reps: 8)])
    let exercise = block.exercises[0]
    var past = exercise
    past.sets = [
        SetLog(type: .warmUp, load: Load(pounds(45)), reps: 12, completedAt: noon),
        SetLog(load: Load(pounds(135)), reps: 8, completedAt: noon), SetLog(load: Load(pounds(140)), reps: 6, completedAt: noon),
    ]
    let live = LiveWorkout(
        Session(name: "Push", start: noon, blocks: [block]),
        lastTimes: [exercise.id: LastPerformance(date: noon, gymName: nil, exercise: past, isSameMachine: true)]
    )
    #expect(live.order.map { live.entry(for: $0, setup: bar).load?.total.text } == ["45", "135", "140", "140"])
}

@Test func supersetsTakeTurnsAndRestOnce() throws {
    let block = SessionBlock(type: .superset, rounds: 2, exercises: ["Row", "Pull"].map { name in
        SessionExercise(name: name, targets: [SetTarget(reps: 8), SetTarget(reps: 8)])
    })
    var live = LiveWorkout(Session(name: "Back", start: noon, blocks: [block]))
    let names = live.order.map { live.exercise(ofSet: $0)?.name }
    #expect(names == ["Row", "Pull", "Row", "Pull"])
    try finish(&live, live.order[0])
    #expect(live.state.rest == nil && live.state.currentSetId == live.order[1])
    try finish(&live, live.order[1])
    #expect(live.state.rest != nil && live.state.rest?.seconds == nil, "No set rest, so it counts up")
    try finish(&live, live.order[2])
    try finish(&live, live.order[3])
    #expect(live.state.rest == nil && live.state.currentSetId == nil, "Nothing follows the last set")
}

@Test func skippedSetsComeBack() throws {
    var live = LiveWorkout(Session(name: "Push", start: noon, blocks: [lifting([SetTarget(reps: 8), SetTarget(reps: 8), SetTarget(reps: 8)])]))
    let ids = live.order
    try finish(&live, ids[1])
    #expect(live.state.currentSetId == ids[2])
    try finish(&live, ids[2])
    #expect(live.state.currentSetId == ids[0])
}

@Test func undoKeepsTheNumbers() throws {
    var live = LiveWorkout(Session(name: "Push", start: noon, blocks: [lifting([SetTarget(reps: 8), SetTarget(reps: 8)])]))
    let id = live.order[0]
    try finish(&live, id) { $0.load = Load(pounds(99)); $0.rpe = 9 }
    live.undo(id)
    #expect(!live.isDone(id) && live.state.rest == nil && live.state.currentSetId == id)
    #expect(live.entry(for: id, setup: bar).load == Load(pounds(99)) && live.entry(for: id, setup: bar).rpe == 9)
}

@Test func emptySetsAreNotSaved() {
    let live = LiveWorkout(Session(name: "Push", start: noon, blocks: [lifting([SetTarget(reps: 8)])]))
    #expect(live.finished(live.order[0], entry: SetEntry(load: Load(pounds(10)), reps: 0), at: noon) == nil)
    #expect(live.finished(UUID(), entry: SetEntry(reps: 5), at: noon) == nil)
}

@Test func eachSideCountsTowardVolume() throws {
    var live = LiveWorkout(Session(name: "Legs", start: noon, blocks: [lifting([SetTarget(reps: 10), SetTarget(reps: 10)])]))
    let id = live.order[0]
    try finish(&live, id) { $0.load = Load(pounds(50)); $0.reps = 10; $0.rightReps = 8 }
    #expect(live.log(id)?.reps == 18 && live.log(id)?.leftReps == 10 && live.volume(in: .lb).rounded() == 900)
    #expect(SetEntry(live.log(id)!).rightReps == 8)
}

@Test func copyingAndDeletingSets() throws {
    var live = LiveWorkout(Session(name: "Push", start: noon, blocks: [lifting([SetTarget(reps: 8), SetTarget(reps: 8)])]))
    let first = live.order[0]
    let copy = live.copy(first, entry: SetEntry(load: Load(pounds(80)), reps: 5, rpe: 9))
    #expect(live.order.count == 3 && live.order[1] == copy)
    #expect(live.entry(for: copy!, setup: bar) == SetEntry(load: Load(pounds(80)), reps: 5))
    live.delete(first)
    #expect(live.order.count == 2 && live.state.currentSetId == copy)
    live.addSet(to: live.exercises[0].id)
    #expect(live.progress == (0, 3) && !live.isComplete)
    live.order.forEach { live.delete($0) }
    #expect(live.state.currentSetId == nil)
    live.addSet(to: live.exercises[0].id)
    #expect(live.state.currentSetId == live.order[0])
}

@Test func undoPutsBackOnlyTheDeletedSet() throws {
    var live = LiveWorkout(Session(name: "Push", start: noon, blocks: [lifting((0..<3).map { _ in SetTarget(reps: 8) })]))
    let ids = live.order
    try finish(&live, ids[0]) { $0.reps = 5 }
    let first = live.delete(ids[0])
    try finish(&live, ids[1])
    live.restore(try #require(first))
    live.restore(try #require(first))
    #expect(live.order == ids && live.log(ids[0])?.reps == 5 && live.isDone(ids[1]), "A set done before Undo stays")
    let open = live.delete(ids[2])
    #expect(live.state.currentSetId == nil)
    live.restore(try #require(open))
    #expect(live.state.currentSetId == ids[2])
    let missing = live.delete(UUID())
    #expect(missing == nil)
}

@Test func clocksRead() {
    #expect([0, 45, 725, 3_725, -3].map(clockText) == ["0:00", "0:45", "12:05", "1:02:05", "0:00"])
}

@Test func pickingAMachineCorrectsOpenSets() throws {
    var live = LiveWorkout(Session(name: "Legs", start: noon, blocks: [lifting((0..<3).map { _ in SetTarget(reps: 8) }, name: "Leg press")]))
    let ids = live.order, exercise = live.exercises[0].id
    let unknown = LoadSetup(kind: .machine, unit: .lb)
    let first = try #require(live.finished(ids[0], entry: SetEntry(load: unknown.load(selected: pounds(120)), reps: 8), at: noon))
    live.apply(first)
    live.state.entries[ids[1]] = SetEntry(load: unknown.load(selected: pounds(130)), reps: 8)
    live.setMachine(Equipment(kind: .machine, name: "Press", baseWeight: pounds(75)), for: exercise, setup: unknown)
    let setup = live.setup(live.exercises[0], kind: .machine, unit: .lb)
    #expect(live.log(ids[0])?.load?.total == pounds(120), "What was done stays as it was logged")
    #expect(live.entry(for: ids[1], setup: setup).load?.total == pounds(205))
    let third = live.entry(for: ids[2], setup: setup).load
    #expect(third?.selected == pounds(120) && third?.total == pounds(195))
}

@Test func changingTheGymKeepsTheExerciseAndWhatWasLogged() throws {
    var live = LiveWorkout(Session(name: "Push", start: noon, blocks: [lifting([SetTarget(reps: 8)], name: "Shoulder Press")]))
    let id = live.order[0], planet = Gym(name: "Planet Fitness")
    live.apply(try #require(live.finished(id, entry: SetEntry(reps: 8), at: noon)))
    live.setGym(planet)
    #expect(live.session.gymId == planet.id && live.session.gymName == "Planet Fitness")
    #expect(live.exercises[0].name == "Shoulder Press" && live.log(id)?.reps == 8)
    live.setGym(nil)
    #expect(live.session.gymId == nil && live.session.gymName == nil)
}

@Test func oneDumbbellCountsOnce() throws {
    var live = LiveWorkout(Session(name: "Pull", start: noon, blocks: [lifting([SetTarget(reps: 10)])]))
    var setup = LoadSetup(kind: .dumbbell, unit: .lb)
    let id = live.order[0]
    live.state.entries[id] = SetEntry(load: setup.load(selected: pounds(50)), reps: 10, rightReps: 10)
    setup.hands = 1
    live.change(setup, of: live.exercises[0].id)
    live.apply(try #require(live.finished(id, entry: live.entry(for: id, setup: setup), at: noon)))
    #expect(live.volume(in: .lb).rounded() == 1_000)
}

@Test func bandsAndSidesCarryToTheNextSet() throws {
    var live = LiveWorkout(Session(name: "Push", start: noon, blocks: [lifting([SetTarget(reps: 8, load: pounds(135)), SetTarget(reps: 8, load: pounds(135))])]))
    let green = Equipment(kind: .band, name: "Green")
    try finish(&live, live.order[0]) { $0.load = $0.load?.with(bands: [green], isHelping: false); $0.rightReps = 8 }
    let next = live.entry(for: live.order[1], setup: bar)
    #expect(next.load?.parts?.band == "Green" && next.load?.selected == pounds(135) && next.rightReps == 8)
    #expect(next.load?.parts?.bandHelps == false, "The choice is kept without a known resistance")
    let past = live.exercises[0]
    let later = LiveWorkout(
        Session(name: "Push", start: noon, blocks: [lifting([SetTarget(reps: 8)])])
    )
    var again = later
    again.lastTimes = [later.exercises[0].id: LastPerformance(date: noon, gymName: nil, exercise: past, isSameMachine: true)]
    #expect(again.entry(for: again.order[0], setup: bar).load?.parts?.band == "Green")
}

@Test func aRestPausedByHandStaysPaused() throws {
    var live = LiveWorkout(Session(name: "Push", start: noon, blocks: [lifting([SetTarget(reps: 8), SetTarget(reps: 8)])]))
    try finish(&live, live.order[0])
    live.state.rest?.pause(at: noon + 10)
    live.pause(at: noon + 20)
    live.resume(at: noon + 50)
    #expect(live.state.rest?.isPaused == true && live.state.rest?.remaining(at: noon + 500) == 80)
}

// MARK: Alt (S9)

@Test func swappingKeepsSetsAndReps() throws {
    var live = LiveWorkout(Session(name: "Push", start: noon, blocks: [lifting([SetTarget(reps: 8, load: pounds(135)), SetTarget(reps: 6, load: pounds(135))])]))
    let bench = live.exercises[0]
    let press = Exercise(name: "Dumbbell Press", defaultEquipment: .dumbbell)
    var untouched = live
    untouched.swap(bench.id, for: press)
    #expect(untouched.exercises.map(\.name) == ["Dumbbell Press"] && untouched.exercises[0].targets.map(\.reps) == [8, 6])
    #expect(untouched.exercises[0].targets.allSatisfy { $0.load == nil } && untouched.exercises[0].backupExerciseId == bench.exerciseId)

    try finish(&live, live.order[0])
    live.swap(bench.id, for: press)
    #expect(live.exercises.map(\.name) == ["Bench", "Dumbbell Press"], "The finished set stays with the bench")
    #expect(live.exercises.map(\.targets.count) == [1, 1] && live.progress == (1, 2))
    #expect(live.state.currentSetId == live.exercises[1].targets[0].id)
}

// MARK: Compared with last time (S14)

@Test func changesCompareTheSameSet() throws {
    var live = LiveWorkout(Session(name: "Push", start: noon, blocks: [lifting([SetTarget(type: .warmUp, reps: 5)] + (0..<4).map { _ in SetTarget(reps: 8) })]))
    var past = live.session
    past.blocks[0].exercises[0].sets = [(SetType.warmUp, 45, 5), (.working, 100, 8), (.working, 100, 8), (.working, 100, 8)].map {
        SetLog(type: $0.0, load: Load(pounds(Double($0.1))), reps: $0.2, completedAt: noon)
    }
    live.lastSession = past
    let ids = live.order
    #expect(live.change(of: ids[1]) == nil)
    try finish(&live, ids[0]) { $0.load = Load(pounds(95)) }
    try finish(&live, ids[1]) { $0.load = Load(pounds(110)); $0.reps = 8 }
    try finish(&live, ids[2]) { $0.load = Load(pounds(100)); $0.reps = 6 }
    try finish(&live, ids[3]) { $0.load = Load(pounds(100)); $0.reps = 8 }
    try finish(&live, ids[4]) { $0.load = Load(pounds(100)); $0.reps = 8 }
    #expect(ids.map { live.change(of: $0)?.text } == [nil, "+10 lb", "−2 reps", "Same as last time", nil])
}

// MARK: The whole workout (M5)

@Test func pausingStopsEveryClock() throws {
    var live = LiveWorkout(Session(name: "Push", start: noon, blocks: [lifting([SetTarget(reps: 8), SetTarget(reps: 8)])]))
    try finish(&live, live.order[0], at: noon + 60)
    live.pause(at: noon + 70)
    #expect(live.isPaused && live.elapsed(at: noon + 7_200) == 70 && live.state.rest?.remaining(at: noon + 7_200) == 80)
    live.resume(at: noon + 7_200)
    #expect(live.elapsed(at: noon + 7_210) == 80 && live.state.rest?.remaining(at: noon + 7_210) == 70)
}

@Test func forceQuitLosesNothing() throws {
    var live = LiveWorkout(Session(name: "Push", start: noon, blocks: [lifting([SetTarget(reps: 8), SetTarget(reps: 8)]), block(.tabata)]))
    try finish(&live, live.order[0]) { $0.load = Load(pounds(135)) }
    live.state.entries[live.order[1]] = SetEntry(load: Load(pounds(150)), reps: 3)
    live.state.run = run(live.session.blocks[1])
    let state = try JSONDecoder().decode(LiveState.self, from: JSONEncoder().encode(live.state))
    #expect(LiveWorkout(live.session, state: state) == live)
    #expect(LiveWorkout(Session(name: "Other", start: noon), state: state).state.entries.isEmpty)
}

@Test func finishingPutsSetsInOrder() throws {
    var live = LiveWorkout(Session(name: "Push", start: noon, blocks: [lifting([SetTarget(reps: 8), SetTarget(reps: 8), SetTarget(reps: 8)])]))
    let ids = live.order
    try finish(&live, ids[1])
    try finish(&live, ids[0])
    live.pause(at: noon + 100)
    let done = live.finished(at: noon + 200, rpe: 8, notes: "Good")
    #expect(done.allSets.map(\.id) == [ids[0], ids[1]] && done.activeSeconds == 100 && done.rpe == 8)
}

@Test func amrapCountsRoundsAndExtraReps() {
    let amrap = block(.amrap, stations: 2)
    var live = LiveWorkout(Session(name: "AMRAP", start: noon, blocks: [amrap]))
    for round in 1...3 {
        for id in live.addRound(to: amrap.id) { live.apply(live.finished(id, entry: SetEntry(reps: 8), at: noon)!) }
        #expect(live.progress == (round * 2, round * 2))
    }
    #expect(LiveWorkout.spread(11, over: [8, 8]) == [8, 3])
    #expect(LiveWorkout.spread(3, over: [8, 8]) == [3, 0])
}

@Test func startKnowsWhatIsNext() {
    let push = UUID(), pull = UUID()
    let routine = Routine(name: "PPL", days: [
        RoutineDay(weekday: 2, workoutId: push), RoutineDay(weekday: 3, workoutId: nil), RoutineDay(weekday: 6, workoutId: pull),
    ])
    #expect(routine.nextUp(on: 2) == .workout(push))
    #expect(routine.nextUp(on: 2, isDone: true) == .rest(isActive: false, next: pull, weekday: 6))
    #expect(routine.nextUp(on: 3) == .rest(isActive: true, next: pull, weekday: 6))
    #expect(routine.nextUp(on: 7) == .rest(isActive: false, next: push, weekday: 2))
    #expect(Routine(name: "Empty").nextUp(on: 1) == .rest(isActive: false, next: nil, weekday: nil))
}

@Test func effortReadsAsRPEOrRIR() {
    #expect(EffortScale.rpe.text(8.5) == "RPE 8.5" && EffortScale.rir.text(8.5) == "1.5 RIR" && EffortScale.rir.short(10) == "0")
    #expect(Effort.sentence(9) == "One more rep possible" && Effort.sentence(6) == "Moderate, four or more reps left" && Effort.sentence(3) == "Easy, many reps left")
}

@Test func threeBeepsComeBeforeAChange() {
    let now = Date(timeIntervalSinceReferenceDate: 0)
    #expect(Countdown.beeps(before: now + 20, after: now) == [now + 17, now + 18, now + 19])
    // A rest cut to 2.5 seconds has two beeps left, and one that is over has none.
    #expect(Countdown.beeps(before: now + 2.5, after: now) == [now + 0.5, now + 1.5])
    #expect(Countdown.beeps(before: now, after: now).isEmpty)
}

@Test(arguments: Tone.allCases)
func tonesAreCleanSoundFiles(tone: Tone) {
    let file = tone.wav()
    let samples = stride(from: 44, to: file.count, by: 2).map { Int(Int16(bitPattern: UInt16(file[$0]) | UInt16(file[$0 + 1]) << 8)) }
    #expect(file.prefix(4) == Data("RIFF".utf8) && samples.count == Int(tone.seconds * Double(Tone.rate)))
    // Loud enough for a gym, never cut off at the top, and no click at either end.
    let loudest = samples.map(abs).max() ?? 0
    #expect(loudest > 12_000 && loudest < 32_000)
    #expect(abs(samples[0]) < 500 && abs(samples[samples.count - 1]) < 500)
}

// MARK: Timers that must end, reset and follow the clock

/// Pause, Resume and Done, as the interval UI test taps them.
@Test func doneAfterAPauseStartsTheRest() {
    var run = run(block(.circuit, stations: 3) { block in
        block.restSeconds = 15
        for index in block.exercises.indices { block.exercises[index].setMeasure(.time, workSeconds: 45) }
    })
    run.pause(at: noon + 7)
    run.resume(at: noon + 11)
    let done = run.done(at: noon + 13)
    #expect(done.map(\.seconds) == [9] && done.map(\.isDone) == [true])
    #expect(run.current?.kind == .rest && !run.isPaused && run.remaining(at: noon + 13) == 15)
    #expect(run.upcoming().first?.date == noon + 28)
}

@Test func aLateDoneDoesNotSkipTheRest() {
    var run = run(block(.tabata))
    let ended = run.done(at: noon + 20.2)
    #expect(ended.map(\.phase.kind) == [.work] && run.current?.kind == .rest && run.remaining(at: noon + 20.2)! > 9)
}

@Test(arguments: BlockType.allCases.filter { !Block(new: $0).timeline.isEmpty || $0.usesRounds })
func everyBlockEnds(type: BlockType) {
    var run = run(block(type, stations: 3) { $0.options.warmUpSeconds = 60; $0.options.coolDownSeconds = 60 })
    let phases = run.phases.count
    var now = noon, steps = 0
    while !run.isFinished, steps <= phases {
        let dates = run.upcoming().map(\.date)
        #expect(dates == dates.sorted() && dates.allSatisfy { $0 > now })
        now = dates.first ?? now + 30
        #expect(!(dates.isEmpty ? run.done(at: now) : run.advance(to: now)).isEmpty, "Every step must move on")
        steps += 1
    }
    #expect(phases > 0 && run.isFinished && steps == phases)
    #expect(run.upcoming().isEmpty && run.current == nil && run.done(at: now).isEmpty)
}

@Test func noRestIsLeftRunningWithNothingToDo() throws {
    var live = LiveWorkout(Session(name: "Push", start: noon, blocks: [lifting([SetTarget(reps: 8), SetTarget(reps: 8)], rest: nil)]))
    try finish(&live, live.order[0])
    #expect(live.state.rest != nil)
    live.delete(live.order[1])
    #expect(live.state.rest == nil)
}

@Test func stoppingABlockMovesOnToAnOpenSet() {
    let circuit = block(.circuit, stations: 2)
    var live = LiveWorkout(Session(name: "Engine", start: noon, blocks: [circuit]))
    let first = live.order[0]
    live.state.run = run(circuit)
    live.apply(live.finished(first, entry: SetEntry(reps: 8), at: noon)!)
    live.stopRun()
    #expect(live.state.run == nil && live.state.currentSetId == live.order.first { !live.isDone($0) } && live.state.currentSetId != first)
}

@Test func clockChangesAreNoticed() {
    func change(_ now: Date, _ passed: TimeInterval?) -> TimeInterval { LiveWorkout.clockChange(from: noon, to: now, passed: passed) }
    #expect(change(noon + 7_200, 7_200) == 0, "Two hours in a pocket")
    #expect(change(noon + 60.5, 60) == 0, "Small corrections by the network")
    #expect(change(noon + 3_660, 60) == 3_600 && change(noon - 3_540, 60) == -3_600)
    // After a restart, a later time is just time that has passed.
    #expect(change(noon + 3_600, nil) == 0 && change(noon - 3_600, nil) == -3_600)
}

@Test(arguments: [-3_600.0, 3_600])
func everyClockSurvivesAClockChange(moved: TimeInterval) throws {
    var live = LiveWorkout(Session(name: "Push", start: noon, blocks: [lifting([SetTarget(reps: 8), SetTarget(reps: 8)]), block(.tabata)]))
    live.pause(at: noon + 10)
    live.resume(at: noon + 30)
    try finish(&live, live.order[0], at: noon + 60)
    live.state.run = run(live.session.blocks[1])
    live.state.run?.pause(at: noon + 5)
    let before = live, now = noon + 70
    live.shiftClocks(by: moved)
    #expect(live.elapsed(at: now + moved) == before.elapsed(at: now) && before.elapsed(at: now) == 50)
    #expect(live.state.rest?.remaining(at: now + moved) == 80)
    #expect(live.state.run?.remaining(at: now + moved) == 15 && live.state.run?.isPaused == true)
}

@Test func liveStatesSavedBeforeTheLastTickStillOpen() throws {
    var state = LiveState(sessionId: UUID())
    state.lastTick = noon
    var json = try #require(try JSONSerialization.jsonObject(with: JSONEncoder().encode(state)) as? [String: Any])
    json["lastTick"] = nil
    let old = try JSONDecoder().decode(LiveState.self, from: JSONSerialization.data(withJSONObject: json))
    #expect(old.lastTick == nil && old.sessionId == state.sessionId)
}
