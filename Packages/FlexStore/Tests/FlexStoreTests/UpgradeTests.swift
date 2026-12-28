import FlexCore
import Foundation
import GRDB
import Testing
@testable import FlexStore

private let start = Date(milliseconds: 1_798_400_000_123)

/// Files saved by version 1 of the code, before version 2 existed. Never remake them.
private enum Fixture {
    static let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures")

    static func database(_ name: String) throws -> String {
        let copy = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID()).sqlite")
        try FileManager.default.copyItem(at: folder.appendingPathComponent(name), to: copy)
        return copy.path
    }
}

@Test func version1DatabaseUpgradesWithNothingLost() throws {
    let store = try FlexStore(path: Fixture.database("v1.sqlite"))
    let upgraded = try store.exportArchive()
    #expect(upgraded.sessions.count == 6)
    #expect(upgraded.sessions.flatMap(\.allSets).count == 144)
    #expect(upgraded.exercises.filter { $0.createdBy == .user }.map(\.name) == ["Grant Rows"])
    #expect(upgraded.routines[0].days.map(\.weekday) == [2, 5])
    #expect(upgraded.workouts[0].type == .lifting && upgraded.workouts[0].visibility == .onlyMe)
    // An export made by version 1 says the same thing in another format.
    let file = try Data(contentsOf: Fixture.folder.appendingPathComponent("v1-export.json"))
    #expect(try Archive(data: file) == upgraded)
    // And it restores on a new phone.
    let phone = try FlexStore.inMemory()
    try phone.restore(Archive(data: file))
    #expect(try phone.exportArchive() == upgraded)
}

@Test func upgradedDatabaseMatchesANewOne() throws {
    func columns(_ path: String) throws -> [String: Set<String>] {
        let queue = try DatabaseQueue(path: path)
        return try queue.write { db in
            #expect(try Row.fetchAll(db, sql: "PRAGMA foreign_key_check").isEmpty)
            #expect(try String.fetchOne(db, sql: "PRAGMA integrity_check") == "ok")
            let tables = try String.fetchAll(db, sql: "SELECT name FROM sqlite_master WHERE type = 'table' AND name NOT LIKE 'sqlite%'")
            return try Dictionary(uniqueKeysWithValues: tables.map { ($0, Set(try db.columns(in: $0).map(\.name))) })
        }
    }
    let old = try Fixture.database("v1.sqlite")
    _ = try FlexStore(path: old)
    let new = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID()).sqlite").path
    _ = try FlexStore(path: new)
    #expect(try columns(old) == columns(new))
}

@Test func onlyOneScheduleIsActiveAcrossRoutinesAndPrograms() throws {
    let store = try FlexStore.inMemory()
    let routine = Routine(name: "PPL6", isActive: true), program = Program(name: "Hyrox", isActive: true)
    func active() throws -> [String] {
        try store.routines().filter(\.isActive).map(\.name) + store.programs().filter(\.isActive).map(\.name)
    }
    try store.save(routine)
    try store.save(program)
    #expect(try active() == ["Hyrox"])
    try store.save(routine)
    #expect(try active() == ["PPL6"])

    let queue = try DatabaseQueue()
    try Schema.migrator.migrate(queue)
    try queue.write { try $0.write(routine) }
    #expect(throws: DatabaseError.self) {
        try queue.write { try $0.execute(sql: "INSERT INTO program (id, name, is_active) VALUES (?, 'x', 1)", arguments: [UUID()]) }
    }
}

/// Dominic's example: the same leg press, two gyms, two sled weights.
@Test func eachGymRemembersItsOwnMachine() throws {
    let store = try FlexStore.inMemory()
    let press = Exercise(name: "Leg Press", muscles: [MuscleUse(.quadriceps, .primary)])
    let matrix = Equipment(kind: .machine, brand: "Matrix", name: "Leg Press", baseWeight: Weight(hundredths: 7_500, unit: .lb))
    let hammer = Equipment(kind: .machine, brand: "Hammer Strength", name: "Leg Press", baseWeight: Weight(hundredths: 11_800, unit: .lb))
    let home = Gym(name: "Home Planet Fitness"), college = Gym(name: "College Gym")
    let workout = Workout(name: "Legs", gymId: home.id, blocks: [
        Block(exercises: [BlockExercise(exerciseId: press.id, targets: [SetTarget(reps: 8)])]),
    ])
    try store.save(press)
    for machine in [matrix, hammer] { try store.save(machine) }
    for gym in [home, college] { try store.save(gym) }
    try store.save(workout)
    try store.save(GymMachine(gymId: home.id, exerciseId: press.id, equipmentId: hammer.id))
    try store.save(GymMachine(gymId: home.id, exerciseId: press.id, equipmentId: matrix.id))
    try store.save(GymMachine(gymId: college.id, exerciseId: press.id, equipmentId: hammer.id))
    #expect(try store.machines(at: home.id).map(\.equipmentId) == [matrix.id])

    func train(at gym: UUID?, plates: Int, _ days: Double) throws -> SessionExercise {
        let session = try #require(try store.startSession(workoutId: workout.id, gymId: gym, at: start + days * 86_400))
        let exercise = session.blocks[0].exercises[0]
        let load = Load(parts: LoadParts(plates: plates, base: exercise.equipmentBaseWeight?.hundredths), unit: .lb)
        try store.log(SetLog(load: load, reps: 8, completedAt: session.start), in: exercise.id)
        return exercise
    }
    #expect(try train(at: nil, plates: 36_000, 0).equipmentName == "Matrix Leg Press")
    #expect(try train(at: college.id, plates: 54_000, 1).equipmentName == "Hammer Strength Leg Press")

    let atHome = try #require(try store.lastPerformance(of: press.id, on: matrix.id))
    #expect(atHome.isSameMachine && atHome.gymName == "Home Planet Fitness")
    #expect(atHome.exercise.sets[0].load?.total.text == "435")
    let anywhere = try #require(try store.lastPerformance(of: press.id))
    #expect(anywhere.gymName == "College Gym")
    #expect(try store.lastPerformance(of: press.id, on: UUID())?.isSameMachine == false)
    #expect(try store.lastPerformance(of: press.id, before: start) == nil)
}

@Test func profileStartsEmptyAndSaves() throws {
    let store = try FlexStore.inMemory()
    #expect(try store.profile() == Profile())
    let profile = Profile(name: "Sam", height: Height(tenths: 1_780, unit: .centimeters), goals: [.loseFat])
    try store.save(Profile(name: "Old"))
    try store.save(profile)
    #expect(try store.profile() == profile)
    #expect(throws: DatabaseError.self) { try store.save(BodyFat(date: start, percent: 0)) }
}
