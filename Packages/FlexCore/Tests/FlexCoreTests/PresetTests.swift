@testable import FlexCore
import Foundation
import Testing

private func ids(_ preset: PlanPreset) -> [String: UUID] { Dictionary(uniqueKeysWithValues: preset.exerciseNames.map { ($0, UUID()) }) }

@Test(arguments: PlanPreset.all.map(\.id))
func everyPresetIsReadyToUse(id: String) throws {
    let preset = try #require(PlanPreset.all.first { $0.id == id })
    let (routine, workouts) = preset.made(ids: ids(preset))
    #expect(workouts.count == preset.workouts.count && workouts.allSatisfy { $0.problem == nil })
    #expect(Set(routine.workoutIds) == Set(workouts.map(\.id)), "Every workout has a day")
    #expect(routine.sourcePreset == id && !routine.isActive && !routine.isAdjusted && routine.createdBy == .flex)
    for block in workouts.flatMap(\.blocks) where block.type.usesRounds {
        #expect(block.exercises.allSatisfy { $0.targets.count == block.rounds }, "\(preset.name): one target a round")
        if let work = block.workSeconds, block.type != .emom { #expect(block.exercises.flatMap(\.targets).allSatisfy { $0.seconds == work }) }
    }
    #expect(workouts.flatMap(\.blocks).allSatisfy { $0.type.maximumExercises.map { $0 >= 1 } ?? true })
    #expect(preset.made(ids: ids(preset)).routine.id != routine.id)
}

@Test func presetsAreTheOnesInThePRD() {
    #expect(PlanPreset.all.map(\.name) == ["PPL", "Upper/Lower", "Full body", "5×5", "French Contrast", "HIIT", "Hyrox"])
    #expect(Set(PlanPreset.all.map(\.id)).count == 7)
}

@Test func anAdjustedCopyLeavesTheOriginalAlone() throws {
    let preset = PlanPreset.all[0], made = preset.made(ids: ids(preset))
    var original = made.routine
    original.isActive = true
    let known = Dictionary(uniqueKeysWithValues: made.workouts.map { ($0.id, $0) })
    let copy = original.adjusted(workouts: known, taken: ["PPL"])
    #expect(copy.routine.name == "PPL Adjusted" && copy.routine.isAdjusted && !copy.routine.isActive && copy.routine.sourcePreset == "ppl6")
    #expect(copy.routine.days.map(\.weekday) == original.days.map(\.weekday))
    #expect(copy.workouts.map(\.name) == ["Push", "Pull", "Legs"] && copy.workouts.allSatisfy { $0.createdBy == .user })
    #expect(Set(copy.routine.workoutIds) == Set(copy.workouts.map(\.id)))
    func parts(_ workouts: [Workout]) -> Set<UUID> {
        Set(workouts.flatMap { [$0.id] + $0.blocks.map(\.id) + $0.blocks.flatMap(\.exercises).flatMap { [$0.id] + $0.targets.map(\.id) } })
    }
    #expect(parts(copy.workouts).isDisjoint(with: parts(made.workouts)), "A change to the copy never reaches the original")
    #expect(original.isReadyMade && !copy.routine.isReadyMade)
    #expect(Routine.adjustedName("PPL", taken: ["PPL Adjusted"]) == "PPL Adjusted 2")
    #expect(Routine.adjustedName("PPL Adjusted", taken: ["PPL Adjusted", "PPL Adjusted 2"]) == "PPL Adjusted 3")
}

@Test func aProgramKeepsARoutineForEachWeek() {
    let start = Date(timeIntervalSince1970: 1_800_000_000), base = UUID(), peak = UUID()
    var draft = ProgramDraft(start: start)
    #expect(draft.weeks.count == 8 && draft.problem == "Give the program a name.")
    draft.name = " Preseason "
    #expect(draft.problem == "Pick a routine for at least one week.")
    draft.plan(1...6, routineId: base)
    draft.plan(1...6, phase: .build)
    draft.plan([7, 8, 9], routineId: peak)
    draft.plan([7, 8], phase: .peak)
    #expect(draft.problem == nil)
    let program = draft.program
    #expect(program.name == "Preseason" && program.phases.map(\.type) == [.build, .peak] && program.phases.map(\.weeks.count) == [6, 2])
    #expect(program.phases.flatMap(\.weeks).map(\.number) == Array(1...8))
    var edited = ProgramDraft(editing: program, now: start)
    let again = edited.program
    #expect(again == program.keeping(again.phases.map(\.id)) && !edited.isNew)
    edited.setCount(10)
    #expect(edited.weeks.last?.routineId == peak && edited.weeks.count == 10)
    edited.setCount(0)
    #expect(edited.weeks.count == 1)
    edited.target = start - 86_400
    #expect(edited.problem == "The target date is before the start.")
    #expect(LocalDay(program.startDate!, in: .current) == LocalDay(start, in: .current) && Calendar.current.component(.hour, from: program.startDate!) == 12)
    #expect(PhaseType.general.title == nil && PhaseType.peak.title == "Peak")
}

extension Program {
    /// Phases get a new id every time they are built from weeks.
    fileprivate func keeping(_ ids: [UUID]) -> Program {
        var copy = self
        for (index, id) in ids.enumerated() { copy.phases[index].id = id }
        return copy
    }
}

@Test func spreadsheetsHoldEverySet() {
    let start = Date(timeIntervalSince1970: 1_700_000_000) // 22:13 on November 14, 2023 in UTC
    let set = SetLog(load: Load(Weight(hundredths: 13_550, unit: .lb)), reps: 8, rpe: 8.5, completedAt: start, note: "felt \"heavy\", slow")
    let session = Session(name: "Push, A", start: start, end: start + 3_600, timeZone: "America/New_York", notes: "=1+1", blocks: [
        SessionBlock(exercises: [SessionExercise(name: "Bench", sets: [set, SetLog(seconds: 40, meters: 200, completedAt: start)])]),
    ])
    let rows = Spreadsheet.sets([session]).components(separatedBy: "\r\n")
    #expect(rows.count == 4 && rows[0].hasPrefix("\u{FEFF}Date,Start,Workout"))
    #expect(rows[1] == "2023-11-14,17:13,\"Push, A\",60,,Straight sets,Bench,,1,Working,135.5,lb,8,,,,8.5,,\"felt \"\"heavy\"\", slow\",,'=1+1,,")
    #expect(rows[2].contains(",40,200,"))
    #expect(Spreadsheet.cell("-5") == "-5" && Spreadsheet.cell("-a") == "'-a" && Spreadsheet.cell("a\nb") == "\"a\nb\"")
    let body = Spreadsheet.body([BodyWeight(date: start, weight: Weight(hundredths: 8_000, unit: .kg))], [BodyFat(date: start - 86_400, percent: 15)], timeZone: .gmt)
    #expect(body == "\u{FEFF}Date,Measure,Value,Unit\r\n2023-11-13,Body fat,15,%\r\n2023-11-14,Body weight,80,kg\r\n")
}
