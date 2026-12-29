import FlexCore
import FlexStore
import Foundation
import Observation
import UIKit
import WidgetKit

/// What the screens show. Every change is saved to the database first, then
/// updated in memory, so screens never wait for the whole library to reload.
@MainActor @Observable
final class AppModel: LiveHost {
    /// The whole library by name, with archived exercises.
    private(set) var exercises: [Exercise] { didSet { planChanged() } }
    private(set) var workouts: [Workout] { didSet { planChanged() } }
    private(set) var routines: [Routine] { didSet { planChanged(); shareGrid() } }
    /// Every gym, with archived ones, so old workouts keep their gym's name.
    private(set) var gyms: [Gym] { didSet { planChanged() } }
    private(set) var equipment: [Equipment] { didSet { planChanged() } }
    private var machines: [GymMachine] { didSet { planChanged() } }
    /// The muscles each workout works, for its tiny map. Filled in the background.
    private(set) var workoutMuscles: [UUID: [MuscleUse]] = [:]
    /// What the user was still building when FLEX closed.
    private(set) var workoutDraft: Workout?
    private(set) var routineDraft: RoutineDraft?
    /// The running workout, or nil.
    private(set) var live: LiveModel?
    /// Whether the running workout fills the screen.
    var showsLive = false
    private var isStarting = false
    /// Changes when a workout is finished, so Logs knows to load again.
    private(set) var historyVersion = 0 { didSet { planChanged() } }
    private(set) var profile: Profile
    /// The newest entries, or nil when the user has none.
    private(set) var bodyWeight: BodyWeight?
    private(set) var bodyFat: BodyFat?
    private var exercisesById: [UUID: Exercise]
    private var lastKilograms: [UUID: Double]?
    private var muscleWork: Task<Void, Never>?
    let store: FlexStore
    /// Whether FLEX uses Apple Health (M8). Off until the user turns it on.
    private(set) var usesHealth: Bool
    let health: any HealthReader
    /// The newest heart rate of the running workout. Nil without a sensor.
    private(set) var pulse: HeartReading?
    private var pulseEnd: Task<Void, Never>?
    private let sensor: any WorkoutSensor
    private let lockScreen: any LockScreen
    private var finished: Session?
    private var gridWork: Task<Void, Never>?
    private var gridStart: WeekStart?

    /// Everything the first screen needs, read away from the main thread.
    struct Loaded: Sendable {
        let store: FlexStore
        let exercises: [Exercise]
        let workouts: [Workout]
        let routines: [Routine]
        let gyms: [Gym]
        let equipment: [Equipment]
        let machines: [GymMachine]
        let workoutDraft: Workout?
        let routineDraft: RoutineDraft?
        let live: LiveWorkout?
        let profile: Profile
        let bodyWeight: BodyWeight?
        let bodyFat: BodyFat?

        nonisolated init(store: FlexStore) throws {
            self.store = store
            exercises = try store.exercises(includeArchived: true).sorted(by: AppModel.byName)
            workouts = try store.workouts()
            routines = try store.routines()
            gyms = try store.gyms(includeArchived: true)
            equipment = try store.equipment()
            machines = try store.gymMachines()
            workoutDraft = try store.draft(.workout)
            routineDraft = try store.draft(.routine)
            live = try store.unfinishedSession().map { try LiveModel.load($0, from: store) }
            profile = try store.profile()
            bodyWeight = try store.bodyWeights().last
            bodyFat = try store.bodyFats().last
        }
    }

    init(_ loaded: Loaded) {
        store = loaded.store
        exercises = loaded.exercises
        workouts = loaded.workouts
        routines = loaded.routines
        gyms = loaded.gyms
        equipment = loaded.equipment
        machines = loaded.machines
        workoutDraft = loaded.workoutDraft
        routineDraft = loaded.routineDraft
        profile = loaded.profile
        bodyWeight = loaded.bodyWeight
        bodyFat = loaded.bodyFat
        exercisesById = Dictionary(uniqueKeysWithValues: loaded.exercises.map { ($0.id, $0) })
        let options = LaunchOptions.current, isDemo = options.usesDemoData
        usesHealth = isDemo || UserDefaults.standard.bool(forKey: Self.healthKey)
        health = isDemo ? FakeHealth() : AppleHealth()
        sensor = isDemo ? FakeSensor() : HealthSensor()
        lockScreen = options.showsOutside ? LiveActivityScreen() : NoLockScreen()
        sensor.onReading = { [weak self] in self?.receive($0) }
        refreshMuscles()
        if let running = loaded.live { open(running) } else { lockScreen.show(nil, of: nil) } // one may be left from before
        shareGrid()
    }

    /// The Watch gets a new copy of whatever it needs from all this.
    private func planChanged() { WatchSync.shared?.planChanged() }

    var activeExercises: [Exercise] {
        exercises.filter { $0.archivedAt == nil }
    }

    func exercise(_ id: UUID) -> Exercise? {
        exercisesById[id]
    }

    func save(_ exercise: Exercise) throws {
        try store.save(exercise)
        exercisesById[exercise.id] = exercise
        var changed = exercises.filter { $0.id != exercise.id }
        let place = changed.firstIndex { Self.byName(exercise, $0) } ?? changed.endIndex
        changed.insert(exercise, at: place)
        exercises = changed
        refreshMuscles()
    }

    func save(_ workout: Workout) throws {
        try store.save(workout)
        workouts = try store.workouts()
        refreshMuscles()
    }

    func workout(_ id: UUID) -> Workout? {
        workouts.first { $0.id == id }
    }

    /// Also takes the workout out of every routine.
    func deleteWorkout(_ id: UUID) throws {
        try store.deleteWorkout(id)
        workouts.removeAll { $0.id == id }
        workoutMuscles[id] = nil
        routines = try store.routines()
    }

    // MARK: Routines and drafts

    /// Making one routine active makes the others inactive.
    func save(_ routine: Routine) throws {
        try store.save(routine)
        routines = try store.routines()
    }

    func deleteRoutine(_ id: UUID) throws {
        try store.deleteRoutine(id)
        routines.removeAll { $0.id == id }
    }

    /// Keeps unfinished changes to a workout, or clears them with nil. Another
    /// unfinished workout is never replaced. A draft that cannot be saved is not
    /// worth an alert while the user types: saving the finished plan reports errors.
    func keepWorkout(_ workout: Workout?, of id: UUID) {
        guard workout != workoutDraft, workoutDraft == nil || workoutDraft?.id == id else { return }
        try? store.saveDraft(workout, as: .workout)
        workoutDraft = workout
    }

    func keepRoutine(_ routine: RoutineDraft?, of id: UUID) {
        guard routine != routineDraft, routineDraft == nil || routineDraft?.id == id else { return }
        try? store.saveDraft(routine, as: .routine)
        routineDraft = routine
    }

    /// A saved workout with its unfinished changes, if it has any.
    func unfinished(_ workout: Workout) -> Workout? {
        workoutDraft?.id == workout.id ? workoutDraft : nil
    }

    // MARK: The running workout

    /// Copies a workout into a new session and opens it. Only one runs at a time.
    func start(_ workoutId: UUID, at gymId: UUID? = nil) async throws {
        if let live, !live.isClosed {
            showsLive = true
            return
        }
        guard !isStarting else { return }
        isStarting = true
        defer { isStarting = false }
        let store = store
        let started = try await Task.detached {
            try store.startSession(workoutId: workoutId, gymId: gymId, at: .now).map { try LiveModel.load($0, from: store) }
        }.value
        if let started { open(started) }
    }

    private func open(_ workout: LiveWorkout) {
        let alerts: any WorkoutAlerts = LaunchOptions.current.usesDemoData ? SilentAlerts() : SystemAlerts()
        live = LiveModel(workout, store: store, app: self, alerts: alerts)
        showsLive = true
        showOnLockScreen()
        if usesHealth { measure(workout.session) }
    }

    /// Starts Apple's workout session. FLEX runs the same without it.
    private func measure(_ session: Session) {
        Task { [weak self, sensor] in
            await sensor.start(session)
            // The user may have paused or finished while the sensor started.
            guard let self, let live = running, live.session.id == session.id else { return }
            sensor.setPaused(live.isPaused)
        }
    }

    private func receive(_ reading: HeartReading) {
        guard running != nil else { return }
        pulse = reading
        pulseEnd?.cancel()
        // An old number is worse than none.
        pulseEnd = Task { [weak self] in
            try? await Task.sleep(for: .seconds(20))
            if !Task.isCancelled { self?.pulse = nil }
        }
    }

    func didSave(_ workout: LiveWorkout) {
        sensor.setPaused(workout.isPaused)
        showOnLockScreen()
    }

    func didFinish(_ session: Session) { finished = session }

    private func showOnLockScreen() {
        guard let live = running else { return }
        lockScreen.show(live.card, of: live.session.id)
    }

    /// FLEX is on screen again.
    func enterForeground() {
        running?.enterForeground()
        lockScreen.refresh()
        shareGrid() // the day may have changed
    }

    func enterBackground() { running?.enterBackground(runsOn: sensor.isRunning) }

    /// A button on the Lock Screen (S5). One that belongs to an old card does nothing.
    func run(_ command: LiveCommand) async {
        if let live = running {
            live.catchUp()
            if command.applies(to: live.workout) {
                switch command {
                case .log(let id): live.toggleDone(id)
                case .skipRest: live.skipRest()
                case .nextExercise: if let next = live.workout.nextExercise { live.focus(next.id) }
                }
            }
            showOnLockScreen()
            if UIApplication.shared.applicationState == .background { enterBackground() }
            await live.alertsSettled()
        }
        await lockScreen.settled()
    }

    /// Called by the running workout once it is saved or thrown away.
    func closeLive() {
        let done = finished
        finished = nil
        pulseEnd?.cancel()
        pulse = nil
        lockScreen.show(nil, of: nil)
        if !usesHealth { sensor.discard() } else if let done { Task { [sensor] in await sensor.finish(done) } } else { sensor.discard() }
        if showsLive { showsLive = false } else { live = nil } // `forgetLive` runs once the screen is gone
        historyChanged()
    }

    /// A workout from the Watch was saved.
    func didReceiveWorkout() { historyChanged() }

    private func historyChanged() {
        lastKilograms = nil
        historyVersion += 1
        shareGrid()
        refreshMuscles()
    }

    /// The workout under way. Nil as soon as it is finished or thrown away.
    var running: LiveModel? { live?.isClosed == false ? live : nil }

    /// The finished workout stays until its screen has closed, so that nothing blanks out.
    func forgetLive() {
        if live?.isClosed == true { live = nil }
    }

    struct StartList: Sendable {
        var recent: [UUID] = []
        var doneToday: Set<UUID> = []
    }

    func startList() async -> StartList {
        let store = store
        return await Task.detached {
            let today = LocalDay(.now, in: .current)
            let done = (try? store.sessions(from: today, through: today)) ?? []
            return StartList(
                recent: (try? store.recentWorkouts()) ?? [],
                doneToday: Set(done.filter { $0.end != nil }.compactMap(\.workoutId))
            )
        }.value
    }

    // MARK: History

    struct History: Equatable, Sendable {
        var today = LocalDay(.now, in: .current)
        var days: Set<LocalDay> = []
        /// The newest ones. The rest load as the user scrolls.
        var sessions: [SessionSummary] = []
    }

    struct SessionDetails: Sendable {
        let session: Session
        let muscles: [MuscleUse]
        /// From the Watch, or from Apple Health for an iPhone workout. Nil when nothing measured it.
        let heart: HeartLog?
    }

    /// `count` is how many workouts the list already shows, so loading again never shortens it.
    func history(count: Int) async -> History {
        let store = store
        return await Task.detached {
            History(
                days: Set(((try? store.trainedDays()) ?? [:]).keys),
                sessions: (try? store.sessionSummaries(limit: max(count, 50))) ?? []
            )
        }.value
    }

    func olderSessions(skip: Int) async -> [SessionSummary] {
        let store = store
        return await Task.detached { (try? store.sessionSummaries(skip: skip)) ?? [] }.value
    }

    func sessions(on day: LocalDay) async -> [SessionSummary] {
        let store = store
        return await Task.detached { (try? store.sessionSummaries(on: day)) ?? [] }.value
    }

    func sessionDetails(_ id: UUID) async -> SessionDetails? {
        let store = store, health = usesHealth ? health : nil
        return await Task.detached {
            guard let session = try? store.session(id) else { return nil }
            var heart = await HeartFiles.shared.load(id)
            if heart == nil, let health, let end = session.end {
                heart = HeartLog(of: session, readings: await health.heartRates(from: session.start, to: end))
            }
            return SessionDetails(session: session, muscles: Training.muscleShares(of: session).uses(), heart: heart)
        }.value
    }

    // MARK: Apple Health and the Home Screen

    private static let healthKey = "usesHealth"

    /// Asks iOS, then uses Apple Health from here on, also in a workout under way.
    func useHealth() async throws {
        try await health.askPermission()
        setHealth(true)
        if let live = running { measure(live.session) }
    }

    /// Only Apple can take the permission back. FLEX just stops using it.
    func stopUsingHealth() {
        setHealth(false)
        sensor.discard()
        pulse = nil
    }

    private func setHealth(_ isOn: Bool) {
        usesHealth = isOn
        if !LaunchOptions.current.usesDemoData { UserDefaults.standard.set(isOn, forKey: Self.healthKey) }
    }

    func gridSnapshot() async -> GridSnapshot {
        let store = store
        let start = UserDefaults.standard.string(forKey: "weekStart").flatMap(WeekStart.init) ?? .local
        return await Task.detached(priority: .utility) {
            GridSnapshot(days: ((try? store.trainedDays()) ?? [:]).keys, start: start, today: LocalDay(.now, in: .current))
        }.value
    }

    /// Writes the days for the Home Screen grid (M9) and the streak (S16), and wakes only what changed.
    private func shareGrid() {
        keepWeeklyGoal()
        guard LaunchOptions.current.showsOutside else { return }
        gridStart = UserDefaults.standard.string(forKey: "weekStart").flatMap(WeekStart.init) ?? .local
        gridWork?.cancel()
        gridWork = Task { [weak self] in
            guard let grid = await self?.gridSnapshot(), let streak = await self?.streak(), !Task.isCancelled else { return }
            let changed = await Task.detached(priority: .utility) {
                [SharedFile.write(grid, as: SharedFile.grid) ? SharedFile.grid : nil, SharedFile.write(streak, as: SharedFile.streak) ? SharedFile.streak : nil]
            }.value
            for kind in changed.compactMap(\.self) { WidgetCenter.shared.reloadTimelines(ofKind: kind) }
        }
    }

    /// iOS reports every change to any setting, so most calls end here.
    func settingsMayHaveChanged() {
        let start = UserDefaults.standard.string(forKey: "weekStart").flatMap(WeekStart.init) ?? .local
        if start != gridStart { shareGrid() }
    }

    // MARK: Gyms and machines

    func gym(_ id: UUID?) -> Gym? {
        id.flatMap { id in gyms.first { $0.id == id } }
    }

    func save(_ gym: Gym) throws {
        try store.save(gym)
        gyms = try store.gyms(includeArchived: true)
    }

    /// The machine for an exercise at a gym, or the one planned when the gym has none.
    func machine(for exercise: BlockExercise, at gymId: UUID?) -> Equipment? {
        let picked = machines.first { $0.gymId == gymId && $0.exerciseId == exercise.exerciseId }?.equipmentId
        return machine(picked)
            ?? [machine(exercise.equipmentId), usualMachine(for: exercise.exerciseId)].compactMap(\.self).first { $0.canFillIn(at: gymId) }
    }

    func machine(_ id: UUID?) -> Equipment? {
        id.flatMap { id in equipment.first { $0.id == id } }
    }

    /// The machine for any gym that has no pick of its own.
    func usualMachine(for exerciseId: UUID) -> Equipment? {
        machine(exercise(exerciseId)?.equipmentId)
    }

    /// The machine picked at one gym, or the usual one when there is no gym.
    func pickedMachine(for exerciseId: UUID, at gymId: UUID?) -> Equipment? {
        guard let gymId else { return usualMachine(for: exerciseId) }
        return machine(machines.first { $0.gymId == gymId && $0.exerciseId == exerciseId }?.equipmentId)
    }

    func setMachine(_ id: UUID?, for exerciseId: UUID, at gymId: UUID?) throws {
        if let gymId { return try remember(machine: id, for: exerciseId, at: gymId) }
        guard var changed = exercise(exerciseId) else { return }
        changed.equipmentId = id
        try save(changed)
    }

    var activeGyms: [Gym] { gyms.filter { $0.archivedAt == nil } }

    var activeMachines: [Equipment] { equipment.filter { $0.kind == .machine && $0.archivedAt == nil } }

    /// The machines that stand in a gym, or were picked there.
    func machines(at gymId: UUID) -> [Equipment] {
        let picked = Set(machines.filter { $0.gymId == gymId }.map(\.equipmentId))
        return activeMachines.filter { $0.gymId == gymId || ($0.gymId == nil && picked.contains($0.id)) }
    }

    func exerciseIds(on machineId: UUID, at gymId: UUID?) -> [UUID] {
        machines.filter { $0.gymId == gymId && $0.equipmentId == machineId }.map(\.exerciseId)
    }

    func save(_ machine: Equipment) throws {
        try store.save(machine)
        equipment = try store.equipment()
    }

    /// Saves a machine and the exercises it is used for at its gym. `old` is the gym it stood in before.
    func save(_ machine: Equipment, usedFor exerciseIds: [UUID], before old: UUID?) throws {
        try save(machine)
        if let old {
            for id in self.exerciseIds(on: machine.id, at: old) where machine.gymId != old || !exerciseIds.contains(id) {
                try remember(machine: nil, for: id, at: old)
            }
        }
        guard let gymId = machine.gymId else { return }
        for id in exerciseIds { try remember(machine: machine.id, for: id, at: gymId) }
    }

    var bands: [Equipment] { equipment.filter { $0.kind == .band && $0.archivedAt == nil } }

    /// Nil forgets the machine, for when the user does not know.
    func remember(machine: UUID?, for exerciseId: UUID, at gymId: UUID) throws {
        if let machine {
            try store.save(GymMachine(gymId: gymId, exerciseId: exerciseId, equipmentId: machine))
        } else {
            try store.forgetMachine(at: gymId, for: exerciseId)
        }
        machines = try store.gymMachines()
    }

    /// How long each workout usually takes, from past sessions.
    func usualSeconds() async -> [UUID: Int] {
        let store = store
        return await Task.detached { (try? store.usualSeconds()) ?? [:] }.value
    }

    // MARK: Quick add

    func lastTime(_ exerciseId: UUID) async -> LastPerformance? {
        let store = store
        return await Task.detached { try? store.lastPerformance(of: exerciseId) }.value
    }

    // MARK: Muscle maps

    /// The week's muscles together, for a routine's page.
    func muscles(of routine: Routine) async -> [MuscleUse] {
        let blocks = routine.days.compactMap { $0.workoutId.flatMap(workout) }.flatMap(\.blocks)
        let exercises = exercisesById, last = lastKilograms ?? [:]
        return await Task.detached {
            Training.muscleShares(of: blocks, exercises: exercises, lastKilograms: last).uses()
        }.value
    }

    /// Works out every tiny map away from the main thread, so scrolling never waits.
    private func refreshMuscles() {
        muscleWork?.cancel()
        let workouts = workouts, exercises = exercisesById, known = lastKilograms, store = store
        muscleWork = Task { [weak self] in
            let (last, maps) = await Task.detached(priority: .utility) {
                let last = known ?? (try? store.lastKilograms()) ?? [:]
                let maps = workouts.map { workout in
                    (workout.id, Training.muscleShares(of: workout.blocks, exercises: exercises, lastKilograms: last).uses())
                }
                return (last, Dictionary(uniqueKeysWithValues: maps))
            }.value
            guard !Task.isCancelled, let self else { return }
            lastKilograms = last
            if workoutMuscles != maps { workoutMuscles = maps }
        }
    }

    func save(_ profile: Profile) throws {
        try store.save(profile)
        self.profile = profile
    }

    /// A second entry on the same day corrects the first one.
    func save(_ weight: Weight) throws {
        let id = bodyWeight.flatMap { Calendar.current.isDateInToday($0.date) ? $0.id : nil }
        let entry = BodyWeight(id: id ?? UUID(), date: .now, weight: weight)
        try store.save(entry)
        bodyWeight = entry
    }

    func saveBodyFat(_ percent: Double) throws {
        let id = bodyFat.flatMap { Calendar.current.isDateInToday($0.date) ? $0.id : nil }
        let entry = BodyFat(id: id ?? UUID(), date: .now, percent: percent)
        try store.save(entry)
        bodyFat = entry
    }

    nonisolated private static func byName(_ a: Exercise, _ b: Exercise) -> Bool {
        a.name.localizedStandardCompare(b.name) == .orderedAscending
    }
}
