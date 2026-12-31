import Foundation
import Testing
@testable import FlexCore

// Dec 28, 2026, a Monday.
private let today = LocalDay(number: 20_815)

@Test func gridEndsTodayAndHidesDaysToCome() {
    #expect(today.weekday == 2)
    let sunday = ActivityGrid(today: today, start: .sunday, weeks: 3), monday = ActivityGrid(today: today, start: .monday, weeks: 3)
    #expect(sunday.day(week: 2, row: 1) == today && sunday.day(week: 2, row: 2) == nil)
    #expect(monday.day(week: 2, row: 0) == today && monday.day(week: 2, row: 1) == nil)
    #expect(monday.day(week: 0, row: 0) == today - 14 && monday.day(week: 0, row: 0) == monday.first)
    for (week, row) in [(-1, 0), (3, 0), (0, -1), (0, 7)] { #expect(monday.day(week: week, row: row) == nil) }
}

@Test func gridFindsTheDayUnderATap() {
    let grid = ActivityGrid(today: today, start: .monday, weeks: 3)
    #expect(grid.day(atX: 2 * 26 + 5, y: 3, pitch: 26) == today)
    #expect(grid.day(atX: 26 + 1, y: 6 * 26 + 1, pitch: 26) == today - 1)
    #expect(grid.day(atX: -1, y: 3, pitch: 26) == nil && grid.day(atX: 5, y: 3, pitch: 0) == nil)
}

@Test func gridNamesEachNewMonthOnce() {
    let months = ActivityGrid(today: today, start: .sunday).months
    #expect(months.count == 12)
    #expect(Set(months.map(\.week)).count == 12)
    #expect(months.last.map { $0.day.weekday } == 1)
}

@Test func dateOfADayIsRight() {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = .gmt
    #expect(calendar.dateComponents([.year, .month, .day], from: today.utcDate) == DateComponents(year: 2026, month: 12, day: 28))
}

@Test func weekFollowsTheUsersFirstDay() {
    #expect(WeekStart.sunday.weekdays == [1, 2, 3, 4, 5, 6, 7] && WeekStart.monday.weekdays == [2, 3, 4, 5, 6, 7, 1])
    let a = UUID(), b = UUID()
    var routine = Routine(name: "", days: [RoutineDay(weekday: 1, workoutId: a), RoutineDay(weekday: 2, workoutId: b)])
    #expect(routine.week(from: .monday).map(\.weekday) == [2, 3, 4, 5, 6, 7, 1])
    // Sunday is last here. Dragging it to the top moves every other day down by one.
    routine.moveWeekday(at: 6, toOffset: 0, from: .monday)
    #expect(routine.days.map(\.weekday) == [2, 3] && routine.days.map(\.workoutId) == [a, b])
    #expect(routine.week().map(\.weekday) == Array(1...7))
}

@Test func setsReadAsText() {
    let now = Date(timeIntervalSince1970: 0)
    let weight = Load(Weight(hundredths: 15_500, unit: .lb))
    #expect(SetLog(load: weight, reps: 8, completedAt: now).text == "155 lb × 8 reps")
    #expect(SetLog(load: Load(Weight(hundredths: 0, unit: .lb)), reps: 1, completedAt: now).text == "1 rep")
    #expect(SetLog(seconds: 45, completedAt: now).text == "45 s" && SetLog(meters: 400, completedAt: now).text == "400 m")
    // A machine shows the weight that was picked, without its own.
    #expect(SetLog(load: Load(parts: LoadParts(plates: 12_000, base: 1_500), unit: .lb), reps: 9, completedAt: now).text == "120 lb × 9 reps")
}

@Test func summariesReadAsText() {
    func text(_ seconds: Int, _ sets: Int, _ gym: String? = nil) -> String {
        SessionSummary(id: UUID(), name: "", day: today, activeSeconds: seconds, sets: sets, gymName: gym).details
    }
    #expect(text(3_300, 14, "Home") == "55 min · 14 sets · Home")
    #expect(text(3_359, 1) == "55 min · 1 set" && text(40, 1) == "40 s · 1 set")
}

@Test func finishedSessionLightsUpWhatWasDone() {
    let now = Date(timeIntervalSince1970: 0)
    func exercise(_ muscle: Muscle, _ sets: [SetLog]) -> SessionExercise { SessionExercise(name: "", muscles: [MuscleUse(muscle, .primary)], sets: sets) }
    func set(_ pounds: Int, _ type: SetType = .working) -> SetLog {
        SetLog(type: type, load: Load(Weight(hundredths: pounds * 100, unit: .lb)), reps: 10, completedAt: now)
    }
    let session = Session(name: "", start: now, blocks: [SessionBlock(exercises: [
        exercise(.chest, [set(100), set(100)]), exercise(.biceps, [set(40), set(40)]), exercise(.calves, []), exercise(.neck, [set(100, .warmUp)]),
    ])])
    #expect(Training.muscleShares(of: session).uses() == [MuscleUse(.chest, .primary), MuscleUse(.biceps, .secondary)])
    #expect(Training.muscleShares(of: Session(name: "", start: now)).isEmpty)
}

// MARK: Dot art

@Test(arguments: Pose.allCases, BodySide.allCases)
func everyPoseHasDotsForItsMuscles(pose: Pose, side: BodySide) throws {
    let figure = try #require(DotFigure.figure(pose, side, .male)), female = try #require(DotFigure.figure(pose, side, .female))
    #expect(female.dots.count > 500 && female.dots != figure.dots && Set(female.dots.compactMap(\.muscle)).contains(side == .front ? .quadriceps : .glutes))
    #expect(figure.dots.count > 500)
    #expect(figure.dots.allSatisfy { (0...figure.width).contains($0.x) && (0...figure.height).contains($0.y) })
    let muscles = Set(figure.dots.compactMap(\.muscle))
    #expect(muscles.contains(side == .front ? .quadriceps : .glutes))
    #expect(figure.dots.contains { $0.muscle == nil })
    #expect(figure.dots.allSatisfy { $0.part == nil || $0.part?.muscle == $0.muscle })
}

/// The map on iPhone is lit, stays in the frame of the flat one, and answers taps.
@Test(arguments: BodySide.allCases, Sex.allCases)
func standingMapHasLightAndMuscles(side: BodySide, sex: Sex) throws {
    let figure = try #require(DotFigure.standing(side, sex)), middle = BodyMap.width / 2
    #expect(figure.width == BodyMap.width && figure.height == 1)
    #expect(figure.dots.allSatisfy { (0...figure.width).contains($0.x) && (0...1).contains($0.y) && (0...1).contains($0.light) })
    #expect(Set(figure.dots.map(\.light)).count >= 8, "Many levels, for smooth shadows")
    let flat = Set(BodyMap.dots(for: side, sex, .low).compactMap(\.muscle))
    #expect(flat.isSubset(of: figure.dots.compactMap(\.muscle)), "Every muscle can be tapped")
    #expect(figure.muscle(atX: middle + 0.05, y: side == .front ? 0.225 : 0.50) == (side == .front ? .chest : .glutes))
    #expect(figure.muscle(atX: middle, y: 0.05) == nil && figure.muscle(atX: 0, y: 0.9) == nil)
}

@Test(arguments: [true, false])
func dotsFollowTheLightOrTheShadow(isLit: Bool) {
    func shade(_ light: Double, _ isOnDark: Bool) -> DotShade { DotShade(light: light, isLit: isLit, isOnDark: isOnDark) }
    #expect(shade(1, true).opacity > shade(0.5, true).opacity && shade(0.5, true).opacity > shade(0, true).opacity)
    #expect(shade(1, true).radius > shade(0, true).radius)
    #expect(shade(1, false) == shade(0, true) && shade(0, false) == shade(1, true))
    #expect(shade(1, true).radius <= 0.5, "Dots never overlap")
    #expect(shade(1, true).opacity <= 1)
}

@Test func artFollowsTheKindOfWorkout() {
    func workout(_ type: WorkoutType, _ blocks: BlockType..., activity: Activity? = nil) -> Pose {
        Workout(name: "", type: type, activity: activity, blocks: blocks.map { Block(type: $0) }).pose
    }
    #expect(workout(.lifting, .straight, .superset, .tabata) == .classic)
    #expect(workout(.circuit, .circuit) == .run && workout(.sprints, .tempoSprint) == .run && workout(.hiit) == .run)
    #expect(workout(.lifting, .straight, activity: .rowing) == .run)
    #expect(Session(name: "", start: .now, activity: .functionalStrength, blocks: [SessionBlock(type: .hyrox)]).pose == .run)
}

@Test func exercisePicturesAreFoundByName() {
    #expect(ExerciseArt(exercise: "Leg Press") == .legPress && ExerciseArt(exercise: "cable crunch ") == .crunch)
    #expect(ExerciseArt(exercise: "Narrow Stance Leg Press") == nil)
}

@Test func dumbbellsTurnInPlace() {
    for step in 0..<24 {
        let dots = DotDumbbell.dots(turn: Double(step) * .pi / 12)
        #expect((2_000...3_200).contains(dots.count), "\(dots.count) at step \(step)")
        #expect(dots.allSatisfy { (0...1).contains($0.light) })
        // Nothing is cut off at the edge of the picture.
        let edge = DotDumbbell.spacing / 2
        #expect(dots.allSatisfy { abs($0.x) < DotDumbbell.width / 2 - edge && abs($0.y) < DotDumbbell.height / 2 - edge }, "step \(step)")
        // Bright steel and dark rubber, from every side.
        #expect(dots.count { $0.light > 0.8 } > 250 && dots.count { $0.light < 0.4 } > 1_000)
    }
    // Six equal sides: after a sixth of a circle it looks the same. A few dots on an edge may differ.
    let (now, later) = (Set(DotDumbbell.dots(turn: 0.3).map { [$0.x, $0.y] }), Set(DotDumbbell.dots(turn: 0.3 + .pi / 3).map { [$0.x, $0.y] }))
    #expect(now.symmetricDifference(later).count < 20)
}

@Test func aLongNoteShowsThePartThatWasFound() {
    func text(_ note: String, _ search: String) -> String {
        NoteMatch(id: UUID(), sessionId: UUID(), sessionName: "", day: LocalDay(number: 0), note: note, search: search).text
    }
    #expect(text("Short\nnote", "note") == "Short note")
    let long = String(repeating: "word ", count: 60) + "elbow " + String(repeating: "more ", count: 60)
    let part = text(long, "ELBOW")
    #expect(part.hasPrefix("…word ") && part.contains("elbow") && part.hasSuffix("…") && part.count <= 162)
    #expect(text(long, "word").hasPrefix("word "))
}
