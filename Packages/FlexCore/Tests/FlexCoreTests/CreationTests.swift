import Foundation
import Testing
@testable import FlexCore

// MARK: Timeline (S49)

private func circuit(_ stations: Int, rounds: Int, seconds: Int? = 40, rest: Int? = 20) -> Block {
    var block = Block(new: .circuit)
    for _ in 0..<stations { block.add(UUID()) }
    block.setRounds(rounds)
    block.restSeconds = rest
    if let seconds {
        for index in block.exercises.indices { block.exercises[index].setMeasure(.time, workSeconds: seconds) }
    }
    return block
}

@Test func circuitTimelineAddsUp() {
    var block = circuit(3, rounds: 2)
    #expect(block.length == PlannedLength(block.timeline))
    #expect(block.length.seconds == 6 * 40 + 5 * 20)
    block.options.roundRestSeconds = 60
    block.options.warmUpSeconds = 300
    block.options.coolDownSeconds = 120
    block.options.startDelaySeconds = 5
    #expect(block.timeline.map(\.kind) == [
        .startDelay, .warmUp, .work, .rest, .work, .rest, .work, .roundRest,
        .work, .rest, .work, .rest, .work, .coolDown,
    ])
    #expect(block.length.seconds == 5 + 300 + 6 * 40 + 4 * 20 + 60 + 120)
    #expect(block.length.text == "13 min 25 s")
}

@Test func groupedStationsFinishOneExerciseFirst() {
    var block = circuit(2, rounds: 2)
    let ids = block.exercises.map(\.exerciseId)
    func order() -> [UUID?] { block.timeline.filter { $0.kind == .work }.map(\.exerciseId) }
    #expect(order() == [ids[0], ids[1], ids[0], ids[1]])
    block.options.order = .grouped
    #expect(order() == [ids[0], ids[0], ids[1], ids[1]])
    #expect(block.timeline.filter { $0.kind == .work }.map(\.round) == [1, 2, 1, 2])
}

@Test func timelineSaysAboutWhenItGuesses() {
    let block = circuit(2, rounds: 3, seconds: nil)
    #expect(block.length.isEstimate)
    #expect(block.length.text?.hasPrefix("about ") == true)
    #expect(Workout(name: "Empty").length.text == nil)
    var lifting = Block(new: .straight)
    lifting.add(UUID())
    #expect(lifting.length.isEstimate, "Rest counts up, so its length is a guess")
}

@Test func clockBlocksHaveExactLengths() {
    func length(_ type: BlockType) -> PlannedLength {
        var block = Block(new: type)
        block.add(UUID())
        return block.length
    }
    #expect(length(.tabata).text == "3 min 50 s") // no rest after the last round
    #expect(length(.emom).text == "10 min")
    #expect(length(.amrap).text == "10 min")
}

@Test func supersetsRestAfterBothExercises() {
    var block = Block(new: .superset)
    block.add(UUID())
    block.add(UUID())
    block.restSeconds = 90
    #expect(block.timeline.map(\.kind) == [.work, .work, .rest, .work, .work, .rest, .work, .work])
}

@Test func aSetsOwnRestWins() {
    var block = Block(new: .pyramid)
    block.add(UUID())
    block.restSeconds = 120
    block.exercises[0].targets[0].restSeconds = 45
    #expect(block.timeline.filter { $0.kind == .rest }.map(\.seconds) == [45, 120, 120])
}

@Test func routineLengthIsTheAverageWorkout() {
    func workout(_ rounds: Int) -> Workout { Workout(name: "A", blocks: [circuit(1, rounds: rounds, seconds: 60, rest: 0)]) }
    let short = workout(10), long = workout(20)
    let known = [short.id: short, long.id: long]
    func routine(_ ids: UUID?...) -> Routine {
        Routine(name: "R", days: ids.enumerated().map { RoutineDay(weekday: $0.offset + 1, workoutId: $0.element) })
    }
    #expect(routine(short.id, long.id, nil).usualLength(known)?.text == "about 15 min")
    #expect(routine(short.id, short.id).usualLength(known)?.text == "10 min")
    #expect(routine(nil).usualLength(known) == nil)
    #expect(routine(short.id, long.id).usualLength(known, past: [short.id: 3_600])?.text == "about 40 min", "Real sessions beat the guess")
}

// MARK: Creating workouts (S23)

@Test func liftingRestIsOffUntilAskedFor() {
    #expect([BlockType.straight, .pyramid, .superset, .triSet, .giantSet].allSatisfy { Block(new: $0).restSeconds == nil })
    #expect([BlockType.hiit, .tabata, .tempoSprint, .circuit].allSatisfy { Block(new: $0).restSeconds != nil })
    #expect(BlockType.allCases.allSatisfy { $0.usualRestSeconds > 0 })
}

@Test(arguments: WorkoutType.allCases)
func everyBlockTypeIsOfferedOnce(type: WorkoutType) {
    let offered = type.suggestedBlocks + type.otherBlocks
    #expect(offered.count == BlockType.allCases.count && Set(offered) == Set(BlockType.allCases))
}

@Test func measuresSwitchAndKeepTheWeight() {
    let load = Weight(hundredths: 5_000, unit: .lb)
    var exercise = BlockExercise(exerciseId: UUID(), targets: [SetTarget(type: .warmUp, reps: 10, load: load)])
    exercise.setMeasure(.distance)
    #expect(exercise.summary == "1 × 200 m")
    exercise.setMeasure(.time, workSeconds: 30)
    #expect((exercise.targets[0].seconds, exercise.targets[0].meters, exercise.targets[0].reps) == (30, nil, nil))
    #expect(exercise.targets[0].load == load && exercise.targets[0].type == .warmUp)
}

@Test func quickAddUsesLastTimesSets() {
    let id = UUID(), machine = UUID()
    #expect(Block(quickAdding: id).exercises[0].summary == "3 × 8")
    let last = SessionExercise(exerciseId: id, name: "Leg Press", equipmentId: machine, sets: [
        SetLog(type: .warmUp, load: Load(parts: LoadParts(plates: 9_000, base: 7_500), unit: .lb), reps: 12, completedAt: .now),
        SetLog(load: Load(parts: LoadParts(plates: 14_500, base: 7_500), unit: .lb), reps: 8, rpe: 9, completedAt: .now),
    ])
    let block = Block(quickAdding: id, last: last)
    #expect(block.exercises[0].targets.map(\.reps) == [12, 8])
    #expect(block.exercises[0].targets.map(\.load?.text) == ["90", "145"], "The machine's own weight is not selected")
    #expect(block.exercises[0].equipmentId == machine)
    #expect(Set(block.exercises[0].targets.map(\.id)).isDisjoint(with: last.sets.map(\.id)))
}

// MARK: Muscle shares (S28)

@Test func sharesFollowVolume() {
    let squat = Exercise(name: "Squat", muscles: [MuscleUse(.quadriceps, .primary), MuscleUse(.glutes, .secondary)])
    let curl = Exercise(name: "Curl", muscles: [MuscleUse(.biceps, .primary)])
    let library = [squat.id: squat, curl.id: curl]
    func block(_ exercise: Exercise, _ kilograms: Int?, sets: Int = 2) -> Block {
        Block(exercises: [BlockExercise(exerciseId: exercise.id, targets:
            [SetTarget(type: .warmUp, reps: 50, load: Weight(hundredths: 50_000, unit: .kg))]
                + (0..<sets).map { _ in SetTarget(reps: 10, load: kilograms.map { Weight(hundredths: $0 * 100, unit: .kg) }) }
        )])
    }
    func shares(_ blocks: [Block], last: [UUID: Double] = [:]) -> [Muscle: Double] {
        Dictionary(uniqueKeysWithValues: Training.muscleShares(of: blocks, exercises: library, lastKilograms: last).map { ($0.muscle, $0.share) })
    }
    #expect(shares([block(squat, 100), block(curl, 20)]) == [.quadriceps: 1, .glutes: 0.5, .biceps: 0.2])
    #expect(shares([block(squat, 100), block(curl, nil)], last: [curl.id: 50])[.biceps] == 0.5)
    #expect(shares([block(squat, 100), block(curl, nil)])[.biceps] == 1, "No weight counts as an average set")
    #expect(shares([block(squat, nil, sets: 4), block(curl, nil)])[.biceps] == 0.5, "With no weights, sets are counted")
    #expect(shares([Block()]).isEmpty)
    let uses = Training.muscleShares(of: [block(squat, 100), block(curl, 20)], exercises: library).uses()
    #expect(uses == [MuscleUse(.quadriceps, .primary), MuscleUse(.glutes, .secondary), MuscleUse(.biceps, .auxiliary)])
}

@Test(arguments: Sex.allCases)
func tinyMapShowsEveryMuscle(sex: Sex) {
    for density in BodyMap.Density.allCases {
        let dots = BodySide.allCases.map { BodyMap.dots(for: $0, sex, density) }
        #expect(Set(dots.joined().compactMap(\.muscle)) == Set(Muscle.allCases), "\(density)")
        #expect(dots.allSatisfy { $0.count < (DotFigure.standing(.front, sex)?.dots.count ?? 0) / 2 }, "Fewer dots than the large map")
    }
}

// MARK: Creating routines (S24)

@Test func fillingADayMovesOnToTheNext() {
    var draft = RoutineDraft()
    draft.advance()
    #expect(draft.step == .name, "A routine needs a name")
    draft.routine.name = "Planet Fitness PPL6"
    draft.advance()
    for weekday in [4, 2, 3] { draft.toggle(weekday: weekday) }
    #expect(draft.routine.days.map(\.weekday) == [2, 3, 4])
    draft.advance()
    let push = UUID(), pull = UUID()
    #expect(draft.step == .fill && draft.currentDay?.weekday == 2)
    draft.newWorkout = Workout(name: "Push")
    draft.fill(with: push)
    #expect(draft.newWorkout == nil && draft.currentDay?.weekday == 3)
    draft.fill(with: pull)
    draft.fill(with: nil)
    #expect(draft.step == .arrange && draft.routine.days.map(\.workoutId) == [push, pull, nil])
    #expect(draft.routine.trainingDays == 2 && draft.routine.workoutIds == [push, pull])
    #expect(draft.routine.weekSummary == "2 workouts a week · 1 active rest day")
    draft.advance()
    #expect(draft.step == .finish)
}

@Test func goingBackKeepsAnswers() {
    var draft = RoutineDraft()
    let wentBack = draft.goBack()
    #expect(!wentBack)
    draft.routine.name = "A"
    draft.advance()
    [2, 3].forEach { draft.toggle(weekday: $0) }
    draft.advance()
    let push = UUID()
    draft.fill(with: push)
    draft.goBack()
    #expect(draft.currentDay?.weekday == 2 && draft.currentDay?.workoutId == push)
    draft.fill(with: push)
    #expect(draft.currentDay?.weekday == 3)
    draft.fill(with: nil)
    // From the week, a day opens and closes without going through the others.
    draft.open(weekday: 6)
    #expect(draft.currentDay?.weekday == 6)
    draft.fill(with: push)
    #expect(draft.step == .arrange && draft.routine.days.count == 3)
    draft.open(weekday: 2)
    draft.goBack()
    #expect(draft.step == .arrange)
}

@Test func removingDaysMakesThemRest() {
    var draft = RoutineDraft()
    draft.routine.name = "A"
    draft.advance()
    [2, 3].forEach { draft.toggle(weekday: $0) }
    draft.advance()
    draft.remove(day: draft.currentDayId!)
    #expect(draft.currentDay?.weekday == 3)
    draft.remove(day: draft.currentDayId!)
    #expect(draft.step == .days && !draft.canContinue)
}

@Test func draggingADayMovesTheOthersOver() {
    let ids = (0..<3).map { _ in UUID() }
    var routine = Routine(name: "PPL", days: [
        RoutineDay(weekday: 2, workoutId: ids[0]), RoutineDay(weekday: 3, workoutId: ids[1]), RoutineDay(weekday: 4, workoutId: ids[2]),
    ])
    let dayIds = routine.days.map(\.id)
    func plan() -> [UUID?] { routine.week().map { $0.days.first?.workoutId } }
    routine.moveWeekday(at: 1, toOffset: 4) // Monday below Wednesday
    #expect(plan() == [nil, ids[1], ids[2], ids[0], nil, nil, nil])
    routine.moveWeekday(at: 3, toOffset: 1)
    #expect(plan() == [nil, ids[0], ids[1], ids[2], nil, nil, nil])
    #expect(routine.days.map(\.id) == dayIds)
    routine.moveWeekday(at: 3, toOffset: 7)
    #expect(plan() == [nil, ids[0], ids[1], nil, nil, nil, ids[2]])
    routine.moveWeekday(at: 9, toOffset: 0)
    #expect(routine.days.count == 3)
    #expect(Set(routine.week().map(\.id)).count == 7)
}

@Test func draftsSurviveQuittingAndDeletedWorkouts() throws {
    let kept = UUID(), deleted = UUID()
    var draft = RoutineDraft(editing: Routine(name: "PPL", days: [
        RoutineDay(weekday: 2, workoutId: kept), RoutineDay(weekday: 3, workoutId: deleted), RoutineDay(weekday: 4, workoutId: nil),
    ]))
    #expect(try JSONDecoder().decode(RoutineDraft.self, from: JSONEncoder().encode(draft)) == draft)
    draft.forgetWorkouts(notIn: [kept])
    #expect(draft.step == .fill && draft.currentDay?.weekday == 3)
    draft.fill(with: kept)
    #expect(draft.step == .arrange)
}

@Test func weekdaysMatchTheCalendar() {
    #expect((1...7).map(Weekday.letter) == ["S", "M", "T", "W", "Th", "F", "Sa"])
    #expect(Weekday.name(1) == "Sunday" && Weekday.name(7) == "Saturday")
}

@Test func aHybridWorkoutOffersLiftsAndSprints() {
    let first = WorkoutType.hybrid.suggestedBlocks
    #expect(first.contains(.straight) && first.contains(.tempoSprint) && first.contains(.hiit))
    #expect(WorkoutType.allCases.count == 9 && Set(WorkoutType.allCases.map(\.title)).count == 9)
    #expect(WorkoutType.recovery.usualActivity == .recovery && WorkoutType.hybrid.usualActivity == .crossTraining)
}
