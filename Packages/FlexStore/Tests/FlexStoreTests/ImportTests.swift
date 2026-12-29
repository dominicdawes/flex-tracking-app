import FlexCore
import Foundation
import Testing
@testable import FlexStore

private func localDay(_ year: Int, _ month: Int, _ day: Int) -> LocalDay {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = .gmt
    return LocalDay(calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12))!, in: .gmt)
}

private let file = """
    Date,Workout Name,Duration,Exercise Name,Set Order,Weight,Reps,Distance,Seconds,Notes,Workout Notes,RPE
    2024-09-15 11:22:57,"Chest",1h 43m,"Bench Press (Barbell)",1,135,5,0,0,"","",
    2024-09-15 11:22:57,"Chest",1h 43m,"Grant's Odd Row",1,95,12,0,0,"","",
    2024-09-16 09:00:00,"Legs",38min,"Squat (Barbell)",1,225,5,0,0,"","",
    """

@Test func anImportIsAddedOnceAndUndoneWhole() throws {
    let store = try FlexStore.inMemory()
    _ = try Sample.fill(store, sessions: 2)
    let before = try store.exportArchive()
    let old = try HistoryImport(Data(file.utf8)), matcher = ExerciseMatcher(try store.exercises(), remembered: try store.importPicks())
    #expect(matcher.match("Bench Press (Barbell)")?.name == "Barbell Bench Press - Medium Grip" && matcher.match("Grant's Odd Row") == nil)
    let own = ExerciseMatcher.newExercise("Grant's Odd Row")
    let picks = Dictionary(uniqueKeysWithValues: old.names.map { ($0.name, matcher.match($0.name) ?? own) })
    let sessions = old.sessions(unit: .lb, exercises: picks)
    func add() throws -> ImportBatch? { try store.add(sessions, from: old.app, exercises: [own], picks: picks.mapValues(\.id)) }

    let batch = try #require(try add())
    #expect(batch.workouts == 2 && batch.app == .strong)
    #expect(try store.sessions(from: localDay(2024, 9, 1), through: localDay(2024, 9, 30)) == sessions)
    #expect(try store.exerciseSets(own.id).map(\.reps) == [12], "It counts in every chart")
    #expect(try add() == nil, "The same file twice adds nothing")
    #expect(try store.imports() == [batch] && store.importPicks()["grant's odd row"] == own.id)

    try store.undoImport(batch.id)
    #expect(try store.exportArchive() == before && store.imports().isEmpty)
    #expect(try add() != nil, "It can come back")
}

/// An exercise that the user has used since stays after an undo.
@Test func undoKeepsWhatIsInUse() throws {
    let store = try FlexStore.inMemory()
    let own = Exercise(name: "Grant's Odd Row"), start = Date(milliseconds: 1_798_400_000_000)
    func session(_ date: Date) -> Session {
        Session(name: "Pull", start: date, end: date + 600, blocks: [SessionBlock(exercises: [SessionExercise(exerciseId: own.id, name: own.name, sets: [SetLog(reps: 5, completedAt: date + 60)])])])
    }
    let batch = try #require(try store.add([session(start)], from: .hevy, exercises: [own]))
    try store.save(session(start + 86_400))
    try store.undoImport(batch.id)
    #expect(try store.exercise(own.id) == own && store.sessionSummaries().count == 1)
}

@Test func tenYearsImportInOneGo() throws {
    let store = try FlexStore.inMemory(), start = Date(milliseconds: 1_400_000_000_000), library = Array(try store.exercises().prefix(6))
    let sessions = (0..<1_000).map { day in
        let date = start + Double(day) * 86_400
        return Session(name: "Day", start: date, end: date + 3_600, blocks: library.map { exercise in
            SessionBlock(exercises: [SessionExercise(exerciseId: exercise.id, name: exercise.name, muscles: exercise.muscles, sets: (1...4).map {
                SetLog(load: Load(Weight(hundredths: 10_000, unit: .lb)), reps: 5, completedAt: date + Double($0 * 60))
            })])
        })
    }
    let clock = Date()
    #expect(try store.add(sessions, from: .hevy)?.workouts == 1_000)
    print("IMPORT: 24,000 sets saved in \(Date().timeIntervalSince(clock)) s")
}
