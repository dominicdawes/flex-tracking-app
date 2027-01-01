import FlexCore
import Foundation
import GRDB
import Testing
@testable import FlexStore

private let start = Date(milliseconds: 1_798_400_000_123)

/// Files saved by older versions of the code, before the next one existed. Never remake them.
private enum Fixture {
    static let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures")

    static func database(_ name: String) throws -> String {
        let copy = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID()).sqlite")
        try FileManager.default.copyItem(at: folder.appendingPathComponent(name), to: copy)
        return copy.path
    }
}

/// Leaves out starter exercises that FLEX added after the file was made, and
/// undoes the renames and new muscles that FLEX adds itself. Any other difference still fails,
/// also another change to an exercise the file has.
private func withoutNewStarters(_ archive: Archive, since file: Data) throws -> Archive {
    let before = try Archive(data: file).exercises, library = try FlexStore.starterLibrary()
    let old = Set(before.map(\.id)), starters = Set(library.map(\.id))
    var copy = archive
    copy.exercises.removeAll { !old.contains($0.id) && starters.contains($0.id) }
    let muscles = Dictionary(before.map { ($0.id, $0.muscles) }) { first, _ in first }
    for index in copy.exercises.indices where starters.contains(copy.exercises[index].id) {
        let known = copy.exercises[index].muscles.filter { !FlexStore.newMuscles.contains($0.muscle) }
        if known == muscles[copy.exercises[index].id] { copy.exercises[index].muscles = known }
    }
    for name in FlexStore.renamedStarters {
        let id = library.first { $0.name == name.new }?.id
        guard before.contains(where: { $0.id == id && $0.name == name.old }),
              let index = copy.exercises.firstIndex(where: { $0.id == id && $0.name == name.new }) else { continue }
        // Exports list exercises by name, so it also goes back to its old place.
        var renamed = copy.exercises.remove(at: index)
        renamed.name = name.old
        copy.exercises.insert(renamed, at: before.firstIndex { $0.id == id } ?? index)
    }
    return copy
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
    #expect(try Archive(data: file) == withoutNewStarters(upgraded, since: file))
    // And it restores on a new phone.
    let phone = try FlexStore.inMemory()
    try phone.restore(Archive(data: file))
    #expect(try phone.exportArchive() == upgraded)
}

@Test func version2DatabaseUpgradesWithNothingLost() throws {
    let store = try FlexStore(path: Fixture.database("v2.sqlite"))
    let upgraded = try store.exportArchive()
    #expect(upgraded.sessions.flatMap(\.allSets).count == 144)
    #expect(upgraded.profile.name == "Sam" && upgraded.gyms.count == 1 && upgraded.gymMachines.count == 1)
    #expect(upgraded.workouts[0].blocks.allSatisfy { $0.options == BlockOptions() })
    #expect(upgraded.workouts[0].blocks[0].restSeconds == 90, "Rest the user already had stays")
    let file = try Data(contentsOf: Fixture.folder.appendingPathComponent("v2-export.json"))
    #expect(try Archive(data: file) == withoutNewStarters(upgraded, since: file))
    let phone = try FlexStore.inMemory()
    try phone.restore(Archive(data: file))
    #expect(try phone.exportArchive() == upgraded)
}

@Test func version3DatabaseUpgradesWithNothingLost() throws {
    let store = try FlexStore(path: Fixture.database("v3.sqlite"))
    let upgraded = try store.exportArchive()
    #expect(upgraded.sessions.flatMap(\.allSets).count == 144)
    #expect(upgraded.sessions.flatMap(\.allSets).allSatisfy { $0.leftReps == nil })
    #expect(upgraded.workouts[0].blocks[0].options.roundRestSeconds == 75)
    let file = try Data(contentsOf: Fixture.folder.appendingPathComponent("v3-export.json"))
    #expect(try Archive(data: file) == withoutNewStarters(upgraded, since: file))
}

@Test func version4DatabaseUpgradesWithNothingLost() throws {
    let store = try FlexStore(path: Fixture.database("v4.sqlite"))
    let file = try Data(contentsOf: Fixture.folder.appendingPathComponent("v4-export.json"))
    let upgraded = try store.exportArchive()
    #expect(upgraded.sessions.flatMap(\.allSets).count == 144)
    #expect(upgraded.exercises.contains { $0.bar?.kind == .trapBar })
    let uses = try withoutNewStarters(upgraded, since: file).exercises.flatMap(\.muscles) + upgraded.sessions.flatMap(\.blocks).flatMap(\.exercises).flatMap(\.muscles)
    #expect(uses.count > 900 && uses.allSatisfy(\.parts.isEmpty), "Old exercises work the whole muscle")
    #expect(try Archive(data: file) == withoutNewStarters(upgraded, since: file))
    let phone = try FlexStore.inMemory()
    try phone.restore(Archive(data: file))
    #expect(try phone.exportArchive() == upgraded)
}

@Test func version5DatabaseUpgradesWithNothingLost() throws {
    let store = try FlexStore(path: Fixture.database("v5.sqlite"))
    let upgraded = try store.exportArchive()
    #expect(upgraded.sessions.flatMap(\.allSets).count == 144)
    #expect(upgraded.exercises.flatMap(\.muscles).contains { !$0.parts.isEmpty })
    let file = try Data(contentsOf: Fixture.folder.appendingPathComponent("v5-export.json"))
    #expect(try Archive(data: file) == withoutNewStarters(upgraded, since: file))
    #expect(try store.waitingSessions().count == 2, "Nothing from the Watch was confirmed before version 6")
}

@Test func version6DatabaseUpgradesWithNothingLost() throws {
    let store = try FlexStore(path: Fixture.database("v6.sqlite"))
    let upgraded = try store.exportArchive()
    #expect(upgraded.sessions.flatMap(\.allSets).count == 144)
    #expect(upgraded.profile.name == "Sam" && upgraded.profile.weightGoal == nil && upgraded.profile.weeklyGoals == nil)
    let file = try Data(contentsOf: Fixture.folder.appendingPathComponent("v6-export.json"))
    #expect(try Archive(data: file) == withoutNewStarters(upgraded, since: file))
    let phone = try FlexStore.inMemory()
    try phone.restore(Archive(data: file))
    #expect(try phone.exportArchive() == upgraded)
}

@Test func version7DatabaseUpgradesWithNothingLost() throws {
    let store = try FlexStore(path: Fixture.database("v7.sqlite"))
    let upgraded = try store.exportArchive()
    #expect(upgraded.sessions.flatMap(\.allSets).count == 144 && upgraded.programs.count == 2)
    #expect(upgraded.moves == nil && upgraded.profile.equipment == nil && upgraded.routines.allSatisfy { !$0.isRotation } && upgraded.gyms.allSatisfy { $0.gear == nil })
    let file = try Data(contentsOf: Fixture.folder.appendingPathComponent("v7-export.json"))
    #expect(try Archive(data: file) == withoutNewStarters(upgraded, since: file))
    let phone = try FlexStore.inMemory()
    try phone.restore(Archive(data: file))
    #expect(try phone.exportArchive() == upgraded)
}

@Test func version8DatabaseUpgradesWithNothingLost() throws {
    let store = try FlexStore(path: Fixture.database("v8.sqlite"))
    let upgraded = try store.exportArchive()
    #expect(upgraded.sessions.flatMap(\.allSets).count == 144 && upgraded.moves?.count == 1 && upgraded.routines.contains { $0.rotation == 3 })
    #expect(upgraded.gyms[0].gear?.dumbbells?.sizes.count == 10 && upgraded.equipment[0].stack?.sizes.last == 11_500 && upgraded.profile.equipment == [.dumbbell, .machine])
    #expect(try store.imports().isEmpty)
    let file = try Data(contentsOf: Fixture.folder.appendingPathComponent("v8-export.json"))
    #expect(try Archive(data: file) == withoutNewStarters(upgraded, since: file))
    let phone = try FlexStore.inMemory()
    try phone.restore(Archive(data: file))
    #expect(try phone.exportArchive() == upgraded)
}

/// History is a copy: editing the exercise later never changes it.
@Test func sessionsKeepTheirOwnParts() throws {
    let store = try FlexStore.inMemory()
    var raise = Exercise(name: "Leg Raise", muscles: [MuscleUse(.abdominals, .primary, parts: [.lowerAbs])])
    try store.save(raise)
    let workout = Workout(name: "Core", blocks: [Block(exercises: [BlockExercise(exerciseId: raise.id)])])
    try store.save(workout)
    let session = try #require(try store.startSession(workoutId: workout.id, at: start))
    raise.toggle(.obliques)
    try store.save(raise)
    #expect(try store.exercises().first { $0.id == raise.id }?.muscles[0].parts == [.lowerAbs, .obliques])
    #expect(try store.unfinishedSession()?.blocks[0].exercises[0].muscles == session.blocks[0].exercises[0].muscles)
    #expect(session.blocks[0].exercises[0].muscles[0].parts == [.lowerAbs])
}

/// What the app does when it opens after a force-quit in a workout.
@Test func aRunningWorkoutOpensAsItWas() throws {
    let path = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID()).sqlite").path
    let store = try FlexStore(path: path)
    let row = Exercise(name: "Grant Rows")
    let workout = Workout(name: "Pull", activity: .rowing, blocks: [Block(restSeconds: 90, exercises: [
        BlockExercise(exerciseId: row.id, targets: [SetTarget(reps: 8), SetTarget(reps: 8)]),
    ])])
    try store.save(row)
    try store.save(workout)
    #expect(try store.unfinishedSession() == nil)
    var live = LiveWorkout(try #require(try store.startSession(workoutId: workout.id, at: start)))
    let sets = live.order
    let load = Load(parts: LoadParts(bar: 4_500, plates: 11_000, stack: [4_500, 1_000], loading: .bothSides), unit: .lb)
    let log = try #require(live.finished(sets[0], entry: SetEntry(load: load, reps: 9, rightReps: 7), at: start))
    try store.log(log, in: live.exercises[0].id)
    live.apply(log)
    live.moveOn(from: sets[0], at: start)
    live.state.entries[sets[1]] = SetEntry(reps: 4)
    try store.saveDraft(live.state, as: .live)

    let reopened = try FlexStore(path: path)
    let session = try #require(try reopened.unfinishedSession())
    #expect(LiveWorkout(session, state: try reopened.draft(.live)) == live)
    #expect(session.activity == .rowing)
    #expect(session.allSets[0].reps == 16 && session.allSets[0].leftReps == 9)

    try reopened.deleteSet(sets[0])
    #expect(try reopened.unfinishedSession()?.allSets.isEmpty == true)
    try reopened.save(live.finished(at: start + 600, rpe: nil, notes: ""))
    #expect(try reopened.unfinishedSession() == nil)
    #expect(try reopened.lastSession(of: workout.id, before: start + 60)?.id == session.id)
    #expect(try reopened.lastSession(of: workout.id, before: start) == nil)
    #expect(try reopened.usualSeconds() == [workout.id: 600])
    for (index, minutes) in [40, 50].enumerated() {
        let day = start + Double(index + 1) * 86_400
        var next = try #require(try reopened.startSession(workoutId: workout.id, at: day))
        next.pauses = [Pause(start: day + 60, end: day + 120)]
        next.end = day + Double(minutes) * 60 + 60
        try reopened.save(next)
    }
    #expect(try reopened.usualSeconds() == [workout.id: 2_400], "The middle session, without its pause")
    #expect(try reopened.recentWorkouts() == [workout.id])
}

@Test func draftsAreKeptUntilCleared() throws {
    let path = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID()).sqlite").path
    var draft = RoutineDraft()
    draft.routine.name = "PPL6"
    draft.advance()
    try FlexStore(path: path).saveDraft(draft, as: .routine)
    let store = try FlexStore(path: path)
    #expect(try store.draft(.routine) == draft)
    #expect(try store.draft(.workout, as: Workout.self) == nil)
    #expect(try store.draft(.routine, as: Workout.self) == nil, "An unreadable draft counts as none")
    try store.saveDraft(RoutineDraft?.none, as: .routine)
    #expect(try store.draft(.routine, as: RoutineDraft.self) == nil)
}

@Test func lastWeightsComeFromTheNewestSession() throws {
    let store = try FlexStore.inMemory()
    let row = Exercise(name: "Grant Rows")
    try store.save(row)
    for (day, weights) in [(0, [200]), (2, [100, 120]), (1, [300])] {
        try store.save(Session(name: "Pull", start: start + Double(day) * 86_400, blocks: [SessionBlock(exercises: [
            SessionExercise(exerciseId: row.id, name: "Grant Rows", sets: weights.map {
                SetLog(load: Load(Weight(hundredths: $0 * 100, unit: .kg)), reps: 8, completedAt: start)
            }),
        ])]))
    }
    #expect(try store.lastKilograms() == [row.id: 120])
}

@Test func deletingAWorkoutOrExerciseLeavesPlansWhole() throws {
    let store = try FlexStore.inMemory()
    let library = try store.exercises()
    let workout = Workout(name: "Push", blocks: [Block(exercises: [
        BlockExercise(exerciseId: library[0].id, backupExerciseId: library[1].id, targets: [SetTarget(reps: 8)]),
    ])])
    let routine = Routine(name: "PPL6", days: [RoutineDay(weekday: 2, workoutId: workout.id), RoutineDay(weekday: 3, workoutId: nil)])
    try store.save(workout)
    try store.save(routine)
    try store.deleteWorkout(workout.id)
    #expect(try store.routines()[0].days.map(\.weekday) == [3])
    try store.deleteRoutine(routine.id)
    #expect(try store.routines().isEmpty)
}

@Test(arguments: ["v1.sqlite", "v2.sqlite", "v3.sqlite", "v4.sqlite", "v5.sqlite", "v6.sqlite"])
func upgradedDatabaseMatchesANewOne(from file: String) throws {
    func columns(_ path: String) throws -> [String: Set<String>] {
        let queue = try DatabaseQueue(path: path)
        return try queue.write { db in
            #expect(try Row.fetchAll(db, sql: "PRAGMA foreign_key_check").isEmpty)
            #expect(try String.fetchOne(db, sql: "PRAGMA integrity_check") == "ok")
            let tables = try String.fetchAll(db, sql: "SELECT name FROM sqlite_master WHERE type = 'table' AND name NOT LIKE 'sqlite%'")
            return try Dictionary(uniqueKeysWithValues: tables.map { ($0, Set(try db.columns(in: $0).map(\.name))) })
        }
    }
    let old = try Fixture.database(file)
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
@Test func theUsualMachineFillsInAtOtherGyms() throws {
    let store = try FlexStore.inMemory()
    let matrix = Equipment(kind: .machine, brand: "Matrix", name: "Leg Press"), hammer = Equipment(kind: .machine, name: "Hammer")
    let home = Gym(name: "Home"), college = Gym(name: "College")
    for machine in [matrix, hammer] { try store.save(machine) }
    for gym in [home, college] { try store.save(gym) }
    let press = Exercise(name: "Leg Press", defaultEquipment: .machine, equipmentId: matrix.id)
    try store.save(press)
    let workout = Workout(name: "Legs", blocks: [Block(exercises: [BlockExercise(exerciseId: press.id)])])
    try store.save(workout)
    try store.save(GymMachine(gymId: college.id, exerciseId: press.id, equipmentId: hammer.id))
    func machine(at gym: UUID, _ day: Double) throws -> UUID? {
        try store.startSession(workoutId: workout.id, gymId: gym, at: start + day * 86_400)?.blocks[0].exercises[0].equipmentId
    }
    #expect(try machine(at: home.id, 0) == matrix.id)
    #expect(try machine(at: college.id, 1) == hammer.id)
}

/// Shoulder press on a 15 lb Hammer at Gold's, then on a 25 lb Matrix elsewhere.
@Test func anotherGymsMachineNeverFillsIn() throws {
    let store = try FlexStore.inMemory()
    let golds = Gym(name: "Gold's Gym"), planet = Gym(name: "Planet Fitness")
    for gym in [golds, planet] { try store.save(gym) }
    let hammer = Equipment(kind: .machine, brand: "Hammer", name: "Shoulder Press", baseWeight: Weight(hundredths: 1_500, unit: .lb), gymId: golds.id)
    let matrix = Equipment(kind: .machine, brand: "Matrix", name: "Shoulder Press", baseWeight: Weight(hundredths: 2_500, unit: .lb), gymId: planet.id)
    for machine in [hammer, matrix] { try store.save(machine) }
    let press = Exercise(name: "Shoulder Press", defaultEquipment: .machine)
    try store.save(press)
    let workout = Workout(name: "Push", blocks: [Block(exercises: [BlockExercise(exerciseId: press.id, equipmentId: hammer.id)])])
    try store.save(workout)
    func exercise(at gym: Gym, _ day: Double) throws -> SessionExercise? {
        try store.startSession(workoutId: workout.id, gymId: gym.id, at: start + day * 86_400)?.blocks[0].exercises[0]
    }
    #expect(try exercise(at: golds, 0)?.equipmentBaseWeight == hammer.baseWeight)
    #expect(try exercise(at: planet, 1)?.equipmentId == nil, "The plan's machine stands in another gym")
    try store.save(GymMachine(gymId: planet.id, exerciseId: press.id, equipmentId: matrix.id))
    let next = try exercise(at: planet, 2)
    #expect(next?.name == "Shoulder Press" && next?.equipmentName == "Matrix Shoulder Press" && next?.equipmentBaseWeight == matrix.baseWeight)
}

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

@Test func version9DatabaseUpgradesWithNothingLost() throws {
    let store = try FlexStore(path: Fixture.database("v9.sqlite"))
    let upgraded = try store.exportArchive()
    #expect(upgraded.sessions.flatMap(\.allSets).count == 145 && upgraded.routines.allSatisfy { $0.progression == nil })
    #expect(try store.imports().map(\.workouts) == [1] && store.importPicks().count == 1, "An older import can still be undone")
    let file = try Data(contentsOf: Fixture.folder.appendingPathComponent("v9-export.json"))
    #expect(try Archive(data: file) == withoutNewStarters(upgraded, since: file))
    let phone = try FlexStore.inMemory()
    try phone.restore(Archive(data: file))
    #expect(try phone.exportArchive() == upgraded)
}

@Test func version10DatabaseUpgradesWithNothingLost() throws {
    let store = try FlexStore(path: Fixture.database("v10.sqlite"))
    let upgraded = try store.exportArchive()
    #expect(upgraded.sessions.flatMap(\.allSets).count == 145 && upgraded.routines.contains { $0.progression != nil })
    #expect(upgraded.progress == nil)
    let file = try Data(contentsOf: Fixture.folder.appendingPathComponent("v10-export.json"))
    #expect(try Archive(data: file) == withoutNewStarters(upgraded, since: file))
    try store.save(ProgressEntry(date: start, kind: .physique, thumbnail: Data([1])), picture: Data([2]))
    #expect(try store.progressEntries().count == 1)
}

@Test func version11DatabaseUpgradesWithNothingLost() throws {
    let store = try FlexStore(path: Fixture.database("v11.sqlite"))
    let upgraded = try store.exportArchive()
    #expect(upgraded.sessions.flatMap(\.allSets).count == 145 && upgraded.progress?.count == 1)
    var hill = try #require(upgraded.workouts.first { $0.name == "Hill day" })
    #expect(hill.blocks[0].exercises[0].goal == "350 watts" && hill.blocks[0].exercises[0].targets.map(\.measure) == [.time, .distance])
    let file = try Data(contentsOf: Fixture.folder.appendingPathComponent("v11-export.json"))
    #expect(try Archive(data: file) == withoutNewStarters(upgraded, since: file))
    let phone = try FlexStore.inMemory()
    try phone.restore(Archive(data: file))
    #expect(try phone.exportArchive() == upgraded)
    // The new numbers fit in the old file.
    hill.blocks[0].exercises[0].targets = [SetTarget(seconds: 20, watts: 400, easyWatts: 120), SetTarget(calories: 15), SetTarget(seconds: 45, sides: 2)]
    try store.save(hill)
    #expect(try store.workouts().first { $0.id == hill.id } == hill)
}

@Test func version12DatabaseUpgradesWithNothingLost() throws {
    let store = try FlexStore(path: Fixture.database("v12.sqlite"))
    let upgraded = try store.exportArchive()
    #expect(upgraded.sessions.flatMap(\.allSets).count == 145 && upgraded.profile.name == "Sam" && upgraded.profile.sex == nil)
    #expect(upgraded.workouts.first { $0.name == "Hill day" }?.blocks[0].exercises[0].targets[0].watts == 400)
    let file = try Data(contentsOf: Fixture.folder.appendingPathComponent("v12-export.json"))
    #expect(try Archive(data: file) == withoutNewStarters(upgraded, since: file))
    let phone = try FlexStore.inMemory()
    try phone.restore(Archive(data: file))
    #expect(try phone.exportArchive() == upgraded)
    // The new answer saves, and a backup carries it.
    var profile = upgraded.profile
    profile.sex = .female
    try store.save(profile)
    try phone.restore(Archive(data: store.exportArchive().encoded()))
    #expect(try phone.profile().sex == .female)
}

@Test(arguments: [13, 14]) func databasesOfVersions13And14UpgradeWithNothingLost(version: Int) throws {
    let store = try FlexStore(path: Fixture.database("v\(version).sqlite"))
    let upgraded = try store.exportArchive()
    #expect(upgraded.sessions.flatMap(\.allSets).count == 145 && upgraded.profile.sex == .female && upgraded.progress?.count == 1)
    #expect(upgraded.exercises.first { $0.name == "Grant Rows" }?.notes == (version == 14 ? "Down for 3 seconds" : nil))
    #expect(upgraded.stories == nil && upgraded.exercises.allSatisfy { $0.bookmarkedAt == nil })
    let file = try Data(contentsOf: Fixture.folder.appendingPathComponent("v\(version)-export.json"))
    #expect(try Archive(data: file) == withoutNewStarters(upgraded, since: file))
    let phone = try FlexStore.inMemory()
    try phone.restore(Archive(data: file))
    #expect(try phone.exportArchive() == upgraded)
    #expect(try store.save(StoryRecord(id: upgraded.sessions[0].id, date: start, thumbnail: Data([1]), picture: Data([2]))))
}

@Test func version15DatabaseUpgradesWithNothingLost() throws {
    let store = try FlexStore(path: Fixture.database("v15.sqlite"))
    let upgraded = try store.exportArchive()
    #expect(upgraded.sessions.flatMap(\.allSets).count == 145 && upgraded.stories?.count == 1)
    #expect(upgraded.exercises.filter { $0.bookmarkedAt != nil }.map(\.name) == ["Grant Rows"] && upgraded.workouts.allSatisfy { $0.favoritedAt == nil })
    let file = try Data(contentsOf: Fixture.folder.appendingPathComponent("v15-export.json"))
    #expect(try Archive(data: file) == withoutNewStarters(upgraded, since: file))
    let phone = try FlexStore.inMemory()
    try phone.restore(Archive(data: file))
    #expect(try phone.exportArchive() == upgraded)
    // A heart saves, and a backup carries it.
    var hill = try #require(upgraded.workouts.first { $0.name == "Hill day" })
    hill.favoritedAt = start
    try store.save(hill)
    try phone.restore(Archive(data: store.exportArchive().encoded()))
    #expect(try phone.workouts().filter { $0.favoritedAt != nil } == [hill])
    hill.favoritedAt = nil
    try store.save(hill)
    #expect(try store.exportArchive() == upgraded)
}

@Test func version16DatabaseUpgradesWithNothingLost() throws {
    let store = try FlexStore(path: Fixture.database("v16.sqlite"))
    let upgraded = try store.exportArchive()
    #expect(upgraded.sessions.flatMap(\.allSets).count == 145 && upgraded.workouts.filter { $0.favoritedAt != nil }.map(\.name) == ["Hill day"])
    #expect(upgraded.workouts.allSatisfy { $0.receivedAt == nil } && upgraded.routines.allSatisfy { $0.receivedAt == nil } && upgraded.programs.allSatisfy { $0.receivedAt == nil })
    let file = try Data(contentsOf: Fixture.folder.appendingPathComponent("v16-export.json"))
    #expect(try Archive(data: file) == withoutNewStarters(upgraded, since: file))
    let phone = try FlexStore.inMemory()
    try phone.restore(Archive(data: file))
    #expect(try phone.exportArchive() == upgraded)
    // A received plan is saved as one, and a backup carries that.
    let day = Workout(name: "Sent day"), routine = Routine(name: "Sent week", days: [RoutineDay(weekday: 2, workoutId: day.id)])
    let program = Program(name: "Sent camp", phases: [ProgramPhase(type: .base, weeks: [ProgramWeek(number: 1, routineId: routine.id)])])
    try store.save(PlanFile(program, routines: [routine], workouts: [day], exercises: []).copies(library: [], takenRoutines: [], takenPrograms: [], now: start))
    try phone.restore(Archive(data: store.exportArchive().encoded()))
    #expect(try phone.workouts().filter { $0.receivedAt == start }.map(\.name) == ["Sent day"])
    #expect(try phone.routines().filter { $0.receivedAt == start }.map(\.name) == ["Sent week"] && phone.programs().filter { $0.receivedAt == start }.map(\.name) == ["Sent camp"])
}
