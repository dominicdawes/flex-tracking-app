import Foundation
import Testing
@testable import FlexCore

@Test func aSplitShowsTheWholeWeekWithItsRestDays() {
    let heavy = UUID(), light = UUID(), names = [heavy: "Upper heavy", light: "Lower"]
    let routine = Routine(name: "R", days: [RoutineDay(weekday: 2, workoutId: heavy), RoutineDay(weekday: 2, workoutId: light), RoutineDay(weekday: 4, workoutId: nil)])
    let split = routine.split(names, from: .monday)
    #expect(split.map(\.day) == ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"])
    #expect(split.map(\.plan) == ["Upper heavy, Lower", nil, "Active rest", nil, nil, nil, nil])
    #expect(split[0].spokenDay == "Monday" && !split.contains(where: \.isNext))
}

@Test func aSplitWithoutFixedDaysShowsTheOrder() {
    let a = UUID(), b = UUID(), gone = UUID()
    var routine = Routine(name: "R", days: [a, b, a, gone].map { RoutineDay(weekday: 1, workoutId: $0) })
    routine.rotation = 3
    let split = routine.split([a: "A", b: "B"], next: b)
    #expect(split.map(\.day) == ["Day 1", "Day 2", "Day 3", "Day 4"] && split.map(\.plan) == ["A", "B", "A", "Pick a workout"])
    #expect(split.map(\.isNext) == [false, true, false, false])
}

@Test func equalWeeksInARowAreOneSpan() {
    let routine = UUID(), other = UUID()
    func phase(_ type: PhaseType, _ ids: [UUID?]) -> ProgramPhase { ProgramPhase(type: type, weeks: ids.map { ProgramWeek(number: 1, routineId: $0) }) }
    let program = Program(name: "P", phases: [phase(.base, [routine, routine]), phase(.base, [routine]), phase(.build, [routine, other]), phase(.taper, [nil])])
    #expect(program.spans.map(\.weeks) == ["Weeks 1 to 3", "Week 4", "Week 5", "Week 6"])
    #expect(program.spans.map(\.type) == [.base, .build, .build, .taper] && program.spans.last?.routineId == nil)
    #expect(Program(name: "Empty").spans.isEmpty)
}
