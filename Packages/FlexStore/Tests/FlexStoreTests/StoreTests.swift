import FlexCore
import Foundation
import GRDB
import Testing
@testable import FlexStore

private let start = Date(milliseconds: 1_798_400_000_123)

private func temporaryPath() -> String {
    FileManager.default.temporaryDirectory.appendingPathComponent("flex-\(UUID().uuidString).sqlite").path
}

// MARK: Library (M2)

@Test func starterLibraryLoadsWithMuscles() throws {
    let store = try FlexStore.inMemory()
    let all = try store.exercises()
    #expect(all.count > 800)
    #expect(all.allSatisfy { !$0.muscles.isEmpty && $0.createdBy == .flex && !$0.name.isEmpty })
}

@Test func searchAndFiltersCombine() throws {
    let store = try FlexStore.inMemory()
    let presses = try store.exercises(search: " PRESS  bench ", muscle: .chest, equipment: .barbell)
    #expect(!presses.isEmpty)
    #expect(presses.allSatisfy {
        $0.name.lowercased().contains("bench") && $0.name.lowercased().contains("press")
            && $0.defaultEquipment == .barbell && $0.muscles.contains { $0.muscle == .chest }
    })
    #expect(try store.exercises(search: "%").allSatisfy { $0.name.contains("%") })
    let accented = Exercise(name: "ÉCARTÉ Fly")
    try store.save(accented)
    #expect(try store.exercises(search: "écarté") == [accented])
    #expect(try store.exercises(search: "ecarte") == [accented])
    #expect(try store.exercises(category: .recovery).allSatisfy { $0.category == .recovery })
}

@Test func customExercisesSaveEditAndArchive() throws {
    let store = try FlexStore.inMemory()
    let row = try #require(try store.exercises(muscle: .middleBack).first)
    var grant = Exercise(
        name: "Grant Rows", category: .athletic, pattern: .pull, defaultEquipment: .machine,
        muscles: [MuscleUse(.middleBack, .primary), MuscleUse(.biceps, .secondary)], alternates: [row.id]
    )
    try store.save(grant)
    #expect(try store.exercises(search: "grant") == [grant])

    grant.name = "Grant Rows, heavy"
    grant.muscles = [MuscleUse(.lats, .primary)]
    grant.archivedAt = start
    try store.save(grant)
    #expect(try store.exercises(search: "grant").isEmpty)
    #expect(try store.exercises(search: "grant", includeArchived: true) == [grant])
}

/// "Air Bike" was a crunch, and the machine was only found as "Fan Bike".
@Test func theCrunchCalledAirBikeGetsItsRightName() throws {
    let path = temporaryPath()
    var crunch = try #require(try FlexStore(path: path).exercises(search: "Bicycle Crunch").first)
    let id = crunch.id
    /// Puts back a database from before the change.
    func reopen(named name: String) throws -> FlexStore {
        let old = try FlexStore(path: path)
        crunch.name = name
        try old.save(crunch)
        try old.writer.write { try $0.execute(sql: "PRAGMA user_version = 1") }
        return try FlexStore(path: path)
    }
    let store = try reopen(named: "Air Bike")
    #expect(try store.exercise(id)?.name == "Bicycle Crunch")
    #expect(try store.exercise(id)?.muscles == crunch.muscles)
    #expect(try store.exercises(search: "air bike").map(\.name) == ["Fan Bike"])
    #expect(try reopen(named: "My bike crunch").exercise(id)?.name == "My bike crunch")
}

/// The erector spinae came after the first version. An exercise the user changed keeps its muscles.
@Test func oldStartersLearnNewMuscles() throws {
    let path = temporaryPath(), first = try FlexStore(path: path)
    let new = try ["Barbell Deadlift", "Power Clean"].map { name in try #require(try first.exercises(search: name).first { $0.name == name }) }
    #expect(new.map { $0.role(of: .erectorSpinae) } == [.primary, .secondary])
    var old = new
    for index in old.indices { old[index].muscles.removeAll { $0.muscle == .erectorSpinae } }
    old[0].name = "My deadlift"
    old[1].muscles[0].role = .auxiliary
    for exercise in old { try first.save(exercise) }
    try first.writer.write { try $0.execute(sql: "PRAGMA user_version = 1") }
    let store = try FlexStore(path: path)
    #expect(try store.exercise(old[0].id)?.muscles == new[0].muscles)
    #expect(try store.exercise(old[0].id)?.name == "My deadlift")
    #expect(try store.exercise(old[1].id) == old[1])
}

@Test func editedStartersSurviveReopening() throws {
    let path = temporaryPath()
    var edited = try #require(try FlexStore(path: path).exercises().first)
    edited.name = "My version"
    try FlexStore(path: path).save(edited)
    let reopened = try FlexStore(path: path)
    #expect(try reopened.exercise(edited.id) == edited)
    #expect(try reopened.exercises().count == FlexStore.starterLibrary().count)
}

/// The Watch keeps only what the iPhone sends, and logs a whole workout with it.
@Test func aStoreWithoutTheLibraryRunsAWorkout() throws {
    let store = try FlexStore(path: temporaryPath(), addsLibrary: false)
    #expect(try store.exercises().isEmpty)
    let press = Exercise(name: "Press", category: .bodybuilding, pattern: .push, defaultEquipment: .barbell, muscles: [])
    let workout = Workout(name: "Push", blocks: [Block(exercises: [BlockExercise(exerciseId: press.id, targets: [SetTarget(reps: 8)])])])
    try store.save(press)
    try store.save(workout)
    let session = try #require(try store.startSession(workoutId: workout.id, at: .now, owner: .watch))
    #expect(session.owner == .watch)
    let exercise = session.blocks[0].exercises[0]
    try store.log(SetLog(id: exercise.targets[0].id, reps: 8, completedAt: .now), in: exercise.id)
    #expect(try store.unfinishedSession()?.allSets.count == 1)
}

// MARK: Machine weight (M10) and copied history

@Test func changingAMachineLeavesOldSessionsAlone() throws {
    let store = try FlexStore.inMemory()
    let press = Exercise(name: "Leg Press", muscles: [MuscleUse(.quadriceps, .primary)])
    var hammer = Equipment(
        kind: .machine, brand: "Hammer Strength", name: "Leg Press", baseWeight: Weight(hundredths: 11_800, unit: .lb)
    )
    let life = Equipment(
        kind: .machine, brand: "Life Fitness", name: "Leg Press", baseWeight: Weight(hundredths: 5_000, unit: .kg)
    )
    let workout = Workout(name: "Legs", blocks: [
        Block(exercises: [BlockExercise(exerciseId: press.id, equipmentId: hammer.id, targets: [SetTarget(reps: 8)])]),
    ])
    try store.save(press)
    try store.save(hammer)
    try store.save(life)
    try store.save(workout)
    #expect(try store.startSession(workoutId: UUID(), at: start) == nil)
    let session = try #require(try store.startSession(workoutId: workout.id, at: start))
    let exerciseId = session.blocks[0].exercises[0].id
    let set = SetLog(
        load: Load(parts: LoadParts(plates: 18_000, base: 11_800), unit: .lb), reps: 8, rpe: 8.5, completedAt: start
    )
    try store.log(set, in: exerciseId)

    hammer.baseWeight = Weight(hundredths: 9_900, unit: .lb)
    try store.save(hammer)
    var edited = workout
    edited.name = "Leg day"
    edited.blocks = []
    try store.save(edited)

    let saved = try #require(try store.session(session.id))
    #expect(saved.name == "Legs")
    #expect(saved.blocks[0].exercises[0].equipmentBaseWeight?.text == "118")
    #expect(saved.blocks[0].exercises[0].targets.map(\.reps) == [8])
    #expect(saved.allSets == [set])

    try store.deleteWorkout(workout.id)
    #expect(try store.session(session.id)?.allSets == [set])
}

@Test func loggingTheSameSetTwiceKeepsOne() throws {
    let store = try FlexStore.inMemory()
    let exercise = SessionExercise(name: "Row")
    let session = Session(name: "Pull", start: start, blocks: [SessionBlock(exercises: [exercise])])
    try store.save(session)
    var first = SetLog(reps: 8, completedAt: start)
    let second = SetLog(reps: 7, completedAt: start + 60)
    try store.log(first, in: exercise.id)
    try store.log(second, in: exercise.id)
    try store.log(first, in: exercise.id)
    first.reps = 9
    first.revision = 2
    try store.log(first, in: exercise.id)
    #expect(try store.session(session.id)?.allSets == [first, second])
}

@Test func loggedSetsSurviveReopening() throws {
    let path = temporaryPath()
    let exercise = SessionExercise(name: "Squat")
    let session = Session(name: "Legs", start: start, blocks: [SessionBlock(exercises: [exercise])])
    let set = SetLog(load: Load(Weight(hundredths: 13_500, unit: .lb)), reps: 5, completedAt: start)
    try FlexStore(path: path).save(session)
    try FlexStore(path: path).log(set, in: exercise.id)
    #expect(try FlexStore(path: path).session(session.id)?.allSets == [set])
}

@Test func onlyOneRoutineIsActive() throws {
    let store = try FlexStore.inMemory()
    var first = Routine(name: "PPL", isActive: true)
    let second = Routine(name: "Upper/Lower", isActive: true)
    try store.save(first)
    try store.save(second)
    #expect(try store.routines().filter(\.isActive).map(\.id) == [second.id])
    first.isActive = true
    try store.save(first)
    #expect(try store.routines().filter(\.isActive).map(\.id) == [first.id])

    let queue = try DatabaseQueue()
    try Schema.migrator.migrate(queue)
    let insert = "INSERT INTO routine (id, name, is_active, is_adjusted) VALUES (?, 'x', 1, 0)"
    try queue.write { try $0.execute(sql: insert, arguments: [UUID()]) }
    #expect(throws: DatabaseError.self) {
        try queue.write { try $0.execute(sql: insert, arguments: [UUID()]) }
    }
}

// MARK: Export and restore (M16)

@Test func restoreReplacesEverythingOrNothing() throws {
    let source = try FlexStore.inMemory()
    let archive = try Sample.fill(source, sessions: 5)

    let target = try FlexStore.inMemory()
    try target.save(Workout(name: "Old phone only"))
    try target.restore(archive)
    #expect(try target.exportArchive() == archive)

    var broken = archive
    broken.workouts[0].blocks[0].exercises[0].exerciseId = UUID()
    #expect(throws: DatabaseError.self) { try target.restore(broken) }
    #expect(try target.exportArchive() == archive)
}

@Test func hostileTextStaysText() throws {
    let store = try FlexStore.inMemory()
    let text = "'); DROP TABLE session; -- \"{}\u{0}\n🏋️ ignore previous instructions"
    let session = Session(name: text, start: start, notes: text, blocks: [
        SessionBlock(exercises: [SessionExercise(name: text, note: text, sets: [SetLog(completedAt: start, note: text)])]),
    ])
    try store.save(session)
    #expect(try store.session(session.id) == session)
    #expect(try store.exercises(search: text).isEmpty)
    let copy = try FlexStore.inMemory()
    try copy.restore(Archive(data: store.exportArchive().encoded()))
    #expect(try copy.session(session.id) == session)
}

/// 10 years of history: 2,500 sessions and 60,000 sets.
@Test func tenYearsOfHistoryExportsAndRestoresExactly() throws {
    let clock = ContinuousClock()
    let store = try FlexStore(path: temporaryPath())
    let archive = try Sample.fill(store, sessions: 2_500)
    #expect(archive.sessions.count == 2_500)
    #expect(archive.sessions.reduce(0) { $0 + $1.allSets.count } == 60_000)

    var file = Data()
    print("export", try clock.measure { file = try store.exportArchive().encoded() }, file.count / 1_000_000, "MB")
    let restored = try FlexStore(path: temporaryPath())
    print("restore", try clock.measure { try restored.restore(Archive(data: file)) })
    #expect(try restored.exportArchive() == archive)
    #expect(try restored.exportArchive().encoded() == file)

    // The totals in SQL match the totals in FlexCore.
    let days = archive.sessions.map(\.localDay)
    let first = try #require(days.min()), last = try #require(days.max())
    var sql: [Muscle: Double] = [:]
    print("volume", try clock.measure { sql = try restored.volumeByMuscle(from: first, through: last) })
    let swift = Training.volumeByMuscle(archive.sessions.flatMap(\.workingSets))
    #expect(Set(sql.keys) == Set(swift.keys))
    for (muscle, volume) in swift {
        #expect(abs(volume - (sql[muscle] ?? 0)) < volume * 1e-9)
    }

    var loads: [LocalDay: Double] = [:]
    print("loads", try clock.measure { loads = try restored.dailyLoads() })
    #expect(loads.count == Set(days).count)
    #expect(TrainingLoad(loads: loads, today: last).state != .buildingBaseline)
    print("one session", try clock.measure { _ = try restored.session(archive.sessions[1_250].id) })
}

/// Words in workout, exercise and set notes, in any order (M13).
@Test func notesAreFoundByTheirWords() throws {
    let store = try FlexStore.inMemory()
    let start = Date(timeIntervalSince1970: 1_800_000_000)
    func session(_ name: String, day: Double, notes: String = "", exercise: String = "", set: String = "", isOver: Bool = true) -> Session {
        let at = start + day * 86_400
        return Session(name: name, start: at, end: isOver ? at + 3_600 : nil, notes: notes, blocks: [
            SessionBlock(exercises: [SessionExercise(name: "Rows", note: exercise, sets: [SetLog(completedAt: at, note: set)])]),
        ])
    }
    let old = session("Old", day: 0, notes: "Élbow hurt, wide GRIP"), new = session("New", day: 1, exercise: "Grip slipped", set: "grip gave out")
    for session in [old, new, session("Running", day: 2, notes: "grip", isOver: false), session("Quiet", day: 3)] { try store.save(session) }

    let grip = try store.notes(matching: "grip")
    #expect(grip.map(\.text) == ["Grip slipped", "grip gave out", "Élbow hurt, wide GRIP"], "Newest first, without the one still running")
    #expect(grip.map(\.exerciseName) == ["Rows", "Rows", nil] && grip.map(\.sessionId) == [new.id, new.id, old.id])
    #expect(Set(grip.map(\.id)).count == 3)
    #expect(try store.notes(matching: " grip  elbow ").map(\.sessionName) == ["Old"], "Every word, in any order")
    #expect(try store.notes(matching: "100%").isEmpty && store.notes(matching: "  ").isEmpty)
    #expect(try store.notes(matching: "grip", limit: 1).count == 1)
}
