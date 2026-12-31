import FlexCore
import Foundation
import GRDB
import Testing
@testable import FlexStore

private let now = Date(milliseconds: 1_798_400_000_123)

/// An iPhone with sample data and an empty Watch.
private struct Pair {
    let phone: FlexStore
    let watch: FlexStore

    init() throws {
        phone = try FlexStore.inMemory()
        try phone.fillWithDemoData(now: now)
        watch = try FlexStore(writer: DatabaseQueue(), addsLibrary: false)
    }

    func plan(at date: Date = now, settings: WatchSettings = .init()) throws -> WatchPlan {
        try phone.numbered(phone.watchPlan(settings: settings), at: date)
    }

    @discardableResult
    func sync(at date: Date = now) throws -> Bool { try watch.apply(plan(at: date)) }

    /// A whole workout on the Watch, with one set.
    func train(_ workoutId: UUID, at date: Date = now) throws -> Session {
        var session = try #require(try watch.startSession(workoutId: workoutId, at: date, owner: .watch))
        session.blocks[0].exercises[0].sets = [
            SetLog(type: .working, load: Load(Weight(hundredths: 13_500, unit: .lb)), reps: 8, completedAt: date + 60),
        ]
        session.end = date + 600
        try watch.save(session)
        return session
    }

    func workout() throws -> Workout {
        try #require(try watch.workouts().first { !$0.blocks.isEmpty && !$0.blocks[0].exercises.isEmpty })
    }
}

@Test func theWatchGetsAllItNeedsToTrainAlone() throws {
    let pair = try Pair()
    #expect(try pair.sync())
    let phone = pair.phone, watch = pair.watch
    let routine = try #require(try phone.routines().first(where: \.isActive))
    #expect(try watch.routines() == [routine])
    let ids = Set(try watch.workouts().map(\.id))
    #expect(ids.isSuperset(of: try phone.recentWorkouts()))
    #expect(ids.isSuperset(of: routine.days.compactMap(\.workoutId)))
    #expect(try watch.recentWorkouts() == phone.recentWorkouts())
    #expect(try watch.gyms() == phone.gyms() && watch.equipment() == phone.equipment())

    let used = Set(try watch.workouts().flatMap(\.blocks).flatMap(\.exercises).map(\.exerciseId))
    #expect(!used.isEmpty)
    for id in used {
        let mine = try #require(try watch.exercise(id)), theirs = try #require(try phone.exercise(id))
        #expect(mine.name == theirs.name && mine.muscles == theirs.muscles && mine.bar == theirs.bar)
        // The last time is the same on both, also on one machine.
        #expect(try watch.lastPerformance(of: id)?.exercise.sets == phone.lastPerformance(of: id)?.exercise.sets)
        for machine in try phone.equipment() {
            #expect(try watch.lastPerformance(of: id, on: machine.id)?.exercise.sets == phone.lastPerformance(of: id, on: machine.id)?.exercise.sets)
        }
    }
    for id in ids { #expect(try watch.lastSession(of: id, before: now)?.id == phone.lastSession(of: id, before: now)?.id) }
}

@Test func aPlanSurvivesTheTrip() throws {
    let pair = try Pair()
    let plan = try pair.plan(settings: WatchSettings(weightUnit: .kg, effortScale: .hidden))
    let data = try FlexJSON.encode(plan)
    #expect(try FlexJSON.decode(WatchPlan.self, from: data) == plan)
    print("A demo plan is \(data.count) bytes with \(plan.history.count) past workouts")
}

@Test func plansThatComeTwiceOrLateChangeNothing() throws {
    let pair = try Pair()
    let old = try pair.plan()
    var workout = try #require(old.workouts.first)
    workout.name = "Renamed"
    try pair.phone.save(workout)
    let new = try pair.plan() // the same moment: the number still goes up
    #expect(new.number > old.number && new.source == old.source && !new.matches(old))
    #expect(try pair.watch.apply(new))
    let applied = try pair.watch.exportArchive()
    #expect(try !pair.watch.apply(old), "A late one is ignored")
    #expect(try !pair.watch.apply(new), "The same one again is ignored")
    #expect(try pair.watch.exportArchive() == applied)
    #expect(applied.workouts.contains { $0.name == "Renamed" })
    #expect(try pair.phone.watchPlan(settings: .init()).matches(new), "Nothing changed, so nothing needs sending")

    var future = try pair.plan(at: now + 60)
    future.formatVersion = WatchPlan.currentVersion + 1
    #expect(try !pair.watch.apply(future), "Made by a FLEX this one cannot read")
}

@Test func theWatchKnowsTheWeekAndTheStreak() throws {
    let pair = try Pair(), today = LocalDay(.now, in: .current)
    try pair.sync()
    #expect(try pair.watch.trainingWeek(on: today) == nil, "An older iPhone app sends none")
    let plan = try pair.plan(at: now + 1, settings: .init(weekStart: .monday))
    #expect(try pair.watch.apply(plan))
    let sent = try #require(plan.training), week = try #require(try pair.watch.trainingWeek(on: today))
    #expect(week == sent)
    #expect(try pair.phone.watchPlan(settings: .init(weekStart: .monday)).matches(plan), "Nothing changed, so nothing needs sending")

    // A workout done on the Watch counts at once, and still once after the iPhone has it.
    let session = try pair.train(pair.workout().id, at: .now - 700)
    let own = try #require(try pair.watch.trainingWeek(on: today))
    #expect(own.done.contains { $0.id == session.id } && own.streak.days.count == sent.streak.days.count + 1)
    #expect(try pair.phone.receive(session))
    #expect(try pair.watch.apply(pair.plan(at: now + 2, settings: .init(weekStart: .monday))))
    #expect(try pair.watch.trainingWeek(on: today) == own)
}

@Test func aWatchWorkoutArrivesExactlyOnce() throws {
    let pair = try Pair()
    try pair.sync()
    let before = try pair.phone.exportArchive().sessions.count
    let session = try pair.train(pair.workout().id)
    #expect(try pair.watch.waitingSessions() == [session])

    let message = try FlexJSON.encode(WatchWorkout(session: session))
    let received = try FlexJSON.decode(WatchWorkout.self, from: message).session
    #expect(received == session)
    #expect(try pair.phone.receive(received))
    #expect(try !pair.phone.receive(received), "The same message again")
    #expect(try pair.phone.session(session.id) == session)
    #expect(try pair.phone.exportArchive().sessions.count == before + 1)

    // The reply got lost, but the next plan confirms it.
    #expect(try !pair.watch.waitingSessions().isEmpty)
    try pair.sync(at: now + 700)
    #expect(try pair.watch.waitingSessions().isEmpty)
    #expect(try pair.watch.lastSession(of: session.workoutId!, before: now + 700)?.id == session.id)
}

@Test func aReplyConfirmsAWorkout() throws {
    let pair = try Pair()
    try pair.sync()
    let session = try pair.train(pair.workout().id)
    try pair.watch.confirm(Receipt(sessionId: session.id, revision: 0))
    #expect(try pair.watch.waitingSessions().count == 1, "An older revision is not this one")
    try pair.watch.confirm(Receipt(sessionId: session.id, revision: session.revision))
    #expect(try pair.watch.waitingSessions().isEmpty)
}

@Test func olderCopiesNeverReplaceNewerOnes() throws {
    let pair = try Pair()
    try pair.sync()
    let first = try pair.train(pair.workout().id)
    var second = first
    second.notes = "Better notes"
    second.revision = 2
    #expect(try pair.phone.receive(second))
    #expect(try !pair.phone.receive(first), "Out of order")
    #expect(try pair.phone.session(first.id)?.notes == "Better notes")
    var running = first
    (running.id, running.end) = (UUID(), nil)
    #expect(try !pair.phone.receive(running), "Only finished workouts travel")
    #expect(try pair.phone.unfinishedSession() == nil)
}

@Test func aWorkoutDeletedOnTheIPhoneStaysDeleted() throws {
    let pair = try Pair()
    try pair.sync()
    let session = try pair.train(pair.workout().id)
    #expect(try pair.phone.receive(session))
    try pair.phone.deleteSession(session.id)
    #expect(try !pair.phone.receive(session), "A late copy must not bring it back")
    #expect(try pair.phone.session(session.id) == nil)
    try pair.sync(at: now + 700)
    #expect(try pair.watch.session(session.id) == nil)
}

@Test func aNewPlanNeverTouchesARunningOrUnsentWorkout() throws {
    let pair = try Pair()
    try pair.sync()
    let workout = try pair.workout()
    let unsent = try pair.train(workout.id)
    let running = try #require(try pair.watch.startSession(workoutId: workout.id, at: now + 700, owner: .watch))
    // The iPhone deletes the workout meanwhile, and all its exercises leave the plan.
    try pair.phone.deleteWorkout(workout.id)
    try pair.sync(at: now + 800)
    #expect(try pair.watch.session(unsent.id) == unsent)
    #expect(try pair.watch.unfinishedSession() == running)
    for id in Set(running.blocks.flatMap(\.exercises).compactMap(\.exerciseId)) { #expect(try pair.watch.exercise(id) != nil) }

    // The iPhone keeps the workout's history without its plan.
    #expect(try pair.phone.receive(unsent))
    let saved = try #require(try pair.phone.session(unsent.id))
    #expect(saved.workoutId == nil && saved.name == unsent.name && saved.allSets == unsent.allSets)

    // Once both are over, the Watch lets the deleted workout go.
    var done = running
    done.end = now + 900
    try pair.watch.save(done)
    #expect(try pair.phone.receive(done))
    try pair.sync(at: now + 1_000)
    #expect(try pair.watch.workouts().allSatisfy { $0.id != workout.id })
}

@Test func theWatchKeepsOnlyWhatThePlanNeeds() throws {
    let pair = try Pair()
    try pair.sync()
    let workout = try pair.workout()
    for day in 1...8 {
        let session = try pair.train(workout.id, at: now + Double(day) * 86_400)
        #expect(try pair.phone.receive(session))
        try pair.sync(at: now + Double(day) * 86_400 + 700)
    }
    let plan = try pair.plan(at: now + 9 * 86_400)
    #expect(try pair.watch.apply(plan))
    #expect(Set(try pair.watch.exportArchive().sessions.map(\.id)) == Set(plan.history.map(\.id)))
    #expect(try pair.watch.exportArchive().sessions.count < 25)
}

/// The iPhone goes back to an older backup, in place or through an export.
@Test(arguments: [false, true]) func theWatchFillsAGapInAnOldBackup(isRestored: Bool) throws {
    let path = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID()).sqlite").path
    let pair = try Pair()
    try pair.sync()
    let backup = try pair.phone.exportArchive()
    try pair.phone.writer.writeWithoutTransaction { try $0.execute(sql: "VACUUM INTO ?", arguments: [path]) }
    let session = try pair.train(pair.workout().id)
    #expect(try pair.phone.receive(session))
    try pair.sync(at: now + 700)
    #expect(try pair.watch.waitingSessions().isEmpty)

    let older = isRestored ? pair.phone : try FlexStore(path: path)
    if isRestored { try older.restore(backup) }
    #expect(try older.session(session.id) == nil)
    let plan = try older.numbered(older.watchPlan(settings: .init()), at: now + 800)
    #expect(try pair.watch.apply(plan), "Its number is higher than the last one")
    #expect(try pair.watch.waitingSessions().map(\.id) == [session.id])
    let again = try pair.watch.waitingSessions()[0]
    #expect(try older.receive(again))
    #expect(try older.session(session.id)?.allSets == session.allSets)
}

/// Deleting the plan while its workout runs must not lose a set.
@Test func aSessionSurvivesDeletedPlansAndGear() throws {
    let store = try FlexStore.inMemory()
    try store.fillWithDemoData(now: now)
    let workout = try #require(try store.workouts().first)
    var session = try #require(try store.startSession(workoutId: workout.id, at: now))
    try store.deleteWorkout(workout.id)
    session.gymId = UUID()
    session.blocks[0].exercises[0].equipmentId = UUID()
    session.end = now + 60
    try store.save(session)
    let saved = try #require(try store.session(session.id))
    #expect(saved.workoutId == nil && saved.gymId == nil && saved.end == session.end)
    #expect(saved.blocks[0].exercises[0].exerciseId == session.blocks[0].exercises[0].exerciseId)
}

@Test func aFreshWatchUsesTheSamePlanTwiceWithoutLeftovers() throws {
    let pair = try Pair()
    let plan = try pair.plan()
    #expect(try pair.watch.apply(plan))
    let other = try FlexStore(writer: DatabaseQueue(), addsLibrary: false)
    #expect(try other.apply(plan))
    #expect(try other.exportArchive() == pair.watch.exportArchive())
    let broken = try pair.watch.writer.read { try Row.fetchAll($0, sql: "PRAGMA foreign_key_check") }
    #expect(broken.isEmpty)
}

@Test func theWatchKnowsTheFastestSprint() throws {
    let pair = try Pair()
    let hill = try #require(try pair.phone.exercises(search: "Hill Sprints").first)
    let workout = Workout(name: "Hills", type: .sprints, blocks: [
        Block(type: .straight, exercises: [BlockExercise(exerciseId: hill.id, targets: [SetTarget(meters: 60), SetTarget(calories: 15, watts: 300)])]),
    ])
    try pair.phone.save(workout)
    func run(_ store: FlexStore, _ seconds: Int, _ tenths: Int, daysAgo: Double, owner: Device = .iPhone) throws {
        let start = now - daysAgo * 86_400
        var session = try #require(try store.startSession(workoutId: workout.id, at: start, owner: owner))
        session.blocks[0].exercises[0].sets = [
            SetLog(seconds: seconds, tenths: tenths, meters: 60, completedAt: start + 60),
            SetLog(seconds: 40, calories: 15, watts: 310, completedAt: start + 120),
        ]
        session.end = start + 600
        try store.save(session)
        #expect(try store.sessions(from: session.localDay, through: session.localDay).contains(session), "Tenths, calories and watts are kept")
    }
    try run(pair.phone, 9, 2, daysAgo: 30)
    try run(pair.phone, 9, 8, daysAgo: 3) // the Watch only gets this workout
    #expect(try pair.sync())
    #expect(try pair.watch.exportArchive().sessions.allSatisfy { $0.allSets.first?.tenths != 2 })
    func best() throws -> [Int] { try pair.watch.bestEfforts().filter { $0.exerciseId == hill.id }.map(\.tenths) }
    #expect(try Set(best()) == [92, 400])
    // A faster one on the Watch counts at once.
    try run(pair.watch, 8, 9, daysAgo: 0, owner: .watch)
    #expect(try Set(best()) == [89, 400])
}
