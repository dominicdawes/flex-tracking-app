import Foundation
import Testing
@testable import FlexCore

private let bench = Exercise(name: "Bench Press", defaultEquipment: .barbell, createdBy: .flex, muscles: [MuscleUse(.chest, .primary)], bar: ExerciseBar(.barbell, weight: Weight(hundredths: 4_400, unit: .lb)))
private let own = Exercise(name: "Grant Rows", defaultEquipment: .machine, muscles: [MuscleUse(.lats, .primary)], equipmentId: UUID(), bookmarkedAt: .now)

private func plan() -> (Routine, [Workout]) {
    let target = SetTarget(reps: 8, load: Weight(hundredths: 18_500, unit: .lb))
    let workout = Workout(name: "Push", notes: "Slow down", gymId: UUID(), blocks: [
        Block(restSeconds: 90, exercises: [BlockExercise(exerciseId: bench.id, equipmentId: UUID(), backupExerciseId: own.id, targets: [target, target])]),
    ])
    let routine = Routine(name: "Two days", isActive: true, details: "For my friend", days: [RoutineDay(weekday: 2, workoutId: workout.id), RoutineDay(weekday: 5, workoutId: workout.id), RoutineDay(weekday: 7, workoutId: nil)])
    return (routine, [workout, Workout(name: "Not in the plan")])
}

@Test func planFilesHoldNothingPersonal() throws {
    let (routine, workouts) = plan()
    let data = try PlanFile(routine, workouts: workouts, exercises: [bench, own, Exercise(name: "Unused")]).encoded()
    let text = try #require(String(data: data, encoding: .utf8)), file = try PlanFile(data: data)
    #expect(file.workouts.map(\.name) == ["Push"] && Set(file.exercises.map(\.name)) == ["Bench Press", "Grant Rows"])
    // Random ids can hold any digits, so look for the weights without them.
    let facts = text.replacing(/[0-9A-Fa-f]{8}(-[0-9A-Fa-f]{4}){3}-[0-9A-Fa-f]{12}/, with: "")
    #expect(!facts.contains("18500") && !facts.contains("4400") && !text.contains("gymId") && !text.contains("equipmentId") && !text.contains("bookmarkedAt"), "No weights, gyms, machines or bookmarks")
    #expect(!file.routines[0].isActive && file.workouts[0].blocks[0].exercises[0].targets.map(\.reps) == [8, 8])
}

@Test func aPlanIsAddedWithItsOwnCopies() throws {
    let (routine, workouts) = plan()
    let file = PlanFile(routine, workouts: workouts, exercises: [bench, own])
    let mine = Exercise(name: "bench press", defaultEquipment: .barbell)
    #expect(file.newExercises(for: [mine]).map(\.name) == ["Grant Rows"])
    let copies = file.copies(library: [mine], takenRoutines: ["Two days"], takenPrograms: [])
    #expect(copies.routines[0].name == "Two days 2" && copies.routines[0].id != routine.id)
    #expect(copies.workouts[0].id != workouts[0].id && copies.routines[0].days.map(\.workoutId) == [copies.workouts[0].id, copies.workouts[0].id, nil])
    let planned = copies.workouts[0].blocks[0].exercises[0]
    #expect(planned.exerciseId == mine.id && planned.backupExerciseId == own.id && copies.exercises.map(\.id) == [own.id])
    // The same file again finds everything.
    #expect(file.newExercises(for: [mine] + copies.exercises).isEmpty)
}

@Test func programsTravelWithTheirRoutines() {
    let (routine, workouts) = plan()
    let program = Program(name: "Peak", isActive: true, startDate: .now, targetDate: .now, phases: [ProgramPhase(type: .peak, weeks: [ProgramWeek(number: 1, routineId: routine.id), ProgramWeek(number: 2)])])
    let file = PlanFile(program, routines: [routine, Routine(name: "Other")], workouts: workouts, exercises: [bench, own])
    #expect(file.routines.map(\.name) == ["Two days"] && file.program?.startDate == nil && file.program?.targetDate == nil)
    let copies = file.copies(library: [bench, own], takenRoutines: [], takenPrograms: ["Peak"])
    #expect(copies.program?.name == "Peak 2" && copies.program?.phases[0].weeks.map(\.routineId) == [copies.routines[0].id, nil])
    #expect(file.lines(weekdays: []).contains(PlanLine(.name, "Week 1 · Peak", "Two days")))
}

/// A file can come from anyone.
@Test func hostilePlansAreRefusedOrCleaned() throws {
    #expect(throws: PlanFile.ReadError.notAPlan) { try PlanFile(data: Data("{}".utf8)) }
    #expect(throws: PlanFile.ReadError.notAPlan) { try PlanFile(data: Data("not json".utf8)) }
    #expect(throws: PlanFile.ReadError.notAPlan) { try PlanFile(data: try Archive().encoded()) }
    #expect(throws: PlanFile.ReadError.tooLarge) { try PlanFile(data: Data(count: PlanFile.largestFile + 1)) }
    var (routine, workouts) = plan()
    var file = PlanFile(routine, workouts: workouts, exercises: [bench, own])
    file.formatVersion = PlanFile.currentVersion + 1
    #expect(throws: PlanFile.ReadError.tooNew) { try PlanFile(data: try file.encoded()) }
    file.formatVersion = 1
    file.workouts.append(file.workouts[0])
    #expect(throws: PlanFile.ReadError.notAPlan, "Two workouts with one id") { try PlanFile(data: try file.encoded()) }

    routine.days.append(RoutineDay(weekday: 99, workoutId: nil))
    workouts.removeLast()
    file = PlanFile(routine, workouts: workouts, exercises: [bench, own])
    file.routines[0].name = "Evil\u{202E}txt\n\u{0}name 💪🏽"
    file.workouts[0].name = String(repeating: "x", count: 10_000)
    file.workouts[0].blocks[0].rounds = 1_000_000_000
    file.workouts[0].blocks[0].exercises[0].targets[0] = SetTarget(reps: -5, load: Weight(hundredths: 1, unit: .lb), seconds: Int.max)
    file.exercises[0].muscles += file.exercises[0].muscles
    file.workouts[0].blocks[0].exercises.append(BlockExercise(exerciseId: UUID()))
    let clean = try PlanFile(data: try file.encoded())
    #expect(clean.routines[0].name == "Eviltxt name 💪🏽" && clean.workouts[0].name.count == 200 && clean.routines[0].days.count == 3)
    #expect(clean.workouts[0].blocks[0].rounds == 100 && clean.exercises[0].muscles.count == 1)
    let target = clean.workouts[0].blocks[0].exercises[0].targets[0]
    #expect(target.reps == 1 && target.seconds == 86_400 && target.load == nil)
    let copies = clean.copies(library: [bench], takenRoutines: [], takenPrograms: [])
    #expect(copies.workouts[0].blocks[0].exercises.count == 1, "An exercise without a name is left out")
}

@Test func thePrintedPlanSaysWhatToDo() {
    let (routine, workouts) = plan()
    let lines = PlanFile(routine, workouts: workouts, exercises: [bench, own]).lines(weekdays: ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"])
    #expect(lines.first == PlanLine(.title, "Two days") && lines.contains(PlanLine(.name, "Monday", "Push")) && lines.contains(PlanLine(.name, "Saturday", "Active rest")))
    #expect(lines.contains { $0.text == "Bench Press" && $0.value.hasPrefix("2 × 8, rest ") } && lines.last == PlanLine(.text, "Slow down"))
}

@Test func aSplitStartsWithTheUsersWeek() {
    let (routine, workouts) = plan(), known = Dictionary(uniqueKeysWithValues: workouts.map { ($0.id, $0) })
    let days = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]
    let card = ShareCard(routine, workouts: known, muscles: [], weekdays: days, firstWeekday: 5)
    #expect(card.split.map(\.id) == ["Thu", "Sat", "Mon"] && card.overlays == [.name, .split])
    #expect(card.caption(in: .lb) == "Two days\nThu: Push\nSat: Active rest\nMon: Push")
}

// MARK: Strength balance (S42)

@Test func liftsCompareWithPublishedRatios() throws {
    func best(_ name: String, _ kilograms: Double) -> LiftBest { LiftBest(id: UUID(), name: name, kilograms: kilograms) }
    let lifts = [best("Barbell Squat", 140), best("Barbell Full Squat", 150), best("Front Barbell Squat", 114), best("Barbell Deadlift", 185), best("Romanian Deadlift", 140)]
    let tables = StrengthBalance.tables(lifts, bodyWeight: Weight(hundredths: 10_000, unit: .kg))
    #expect(tables.map(\.title) == ["Lower body", "ATG standards"])
    let front = try #require(tables[0].rows.first)
    #expect(tables[0].referenceKilograms == 150 && front.target == 85 && abs(front.actual - 76) < 0.01 && front.verdict == .below && abs(front.targetKilograms - 127.5) < 0.01)
    #expect(tables[0].rows[1].verdict == .near)
    let romanian = try #require(tables[1].rows.last)
    #expect(abs(romanian.target - 140) < 0.01 && romanian.verdict == .near && romanian.note == "100% for 12 reps")
    #expect(StrengthBalance.tables(lifts, bodyWeight: nil).count == 1 && StrengthBalance.tables([], bodyWeight: nil).isEmpty)
}

/// A workout travels without a routine (S66).
@Test func oneWorkoutTravelsByItself() throws {
    let (_, workouts) = plan()
    let file = try PlanFile(data: PlanFile(workouts[0], exercises: [bench, own, Exercise(name: "Unused")]).encoded())
    #expect(file.name == "Push" && file.routines.isEmpty && file.formatVersion == 4 && Set(file.exercises.map(\.name)) == ["Bench Press", "Grant Rows"])
    #expect(file.workouts[0].gymId == nil && file.workouts[0].blocks[0].exercises[0].targets.allSatisfy { $0.load == nil })
    let copies = file.copies(library: [bench], takenRoutines: [], takenPrograms: [])
    #expect(copies.workouts[0].receivedAt != nil && PlanFile(copies.workouts[0], exercises: []).workouts[0].receivedAt == nil, "Sent on, it does not say so")
    #expect(copies.routines.isEmpty && copies.program == nil && copies.workouts.map(\.name) == ["Push"] && copies.workouts[0].id != workouts[0].id)
    #expect(file.lines(weekdays: []).filter { $0.text == "Push" } == [PlanLine(.title, "Push")])
    // Without a routine there is exactly one workout.
    var two = file
    two.workouts.append(Workout(name: "Pull"))
    #expect(throws: PlanFile.ReadError.notAPlan) { try PlanFile(data: try two.encoded()) }
    two.workouts = []
    #expect(throws: PlanFile.ReadError.notAPlan) { try PlanFile(data: try two.encoded()) }
}

/// Favorites belong to the user, so neither a copy nor a shared file has them (S64).
@Test func aFavoriteStaysWithItsOwner() throws {
    let workout = Workout(name: "Hill day", favoritedAt: .now), routine = Routine(name: "Hills", days: [RoutineDay(weekday: 2, workoutId: workout.id)])
    #expect(workout.copied().favoritedAt == nil)
    #expect(PlanFile(routine, workouts: [workout], exercises: []).workouts.map(\.favoritedAt) == [nil])
}
