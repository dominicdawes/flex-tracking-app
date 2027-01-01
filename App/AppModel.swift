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
    private(set) var workouts: [Workout] { didSet { refreshToday(); planChanged() } }
    private(set) var routines: [Routine] { didSet { refreshToday(); planChanged(); shareGrid() } }
    private(set) var programs: [Program]
    /// The routine in use today, active itself or through a program.
    private(set) var routineToday: Routine?
    /// Today's plan with everything that was done and moved. Start, Dash and the
    /// calendar all read it, so they always agree.
    private(set) var today: PlanCalendar
    /// Sessions on another day than planned (S30).
    private(set) var moves: [PlanMove]
    private var past: Past
    /// Goes up whenever a calendar would look different, so an open one loads again.
    private(set) var planVersion = 0
    /// Everything was erased, so the welcome shows again.
    var wasErased = false
    /// Every gym, with archived ones, so old workouts keep their gym's name.
    private(set) var gyms: [Gym] { didSet { planChanged(); finder.gyms = Set(activeGyms.map(\.id)) } }
    private(set) var equipment: [Equipment] { didSet { planChanged() } }
    private var machines: [GymMachine] { didSet { planChanged() } }
    /// The muscles each workout works, for its tiny map. Filled in the background.
    private(set) var workoutMuscles: [UUID: [MuscleUse]] = [:]
    /// The ready-made single workouts (S69), with this library's exercises. Not in the database until the user uses one.
    let onDemand: [OnDemandWorkout.Group: [Workout]]
    /// The workout the user made last since FLEX opened. It leads the list while FLEX stays open.
    private(set) var justMade: UUID?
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
    /// Goes up when a shared picture is kept or removed, so the calendar shows it.
    var storyVersion = 0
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
    let music: MusicModel
    /// The timers on the Start tab, outside any workout.
    let quick = QuickTimer()
    /// Which gym the user is in (S38).
    let finder: GymFinder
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
        let programs: [Program]
        let moves: [PlanMove]
        let past: Past
        let gyms: [Gym]
        let equipment: [Equipment]
        let machines: [GymMachine]
        let workoutDraft: Workout?
        let routineDraft: RoutineDraft?
        let live: LiveWorkout?
        let profile: Profile
        let bodyWeight: BodyWeight?
        let bodyFat: BodyFat?
        let places: GymPlaces

        nonisolated init(store: FlexStore) throws {
            self.store = store
            exercises = try store.exercises(includeArchived: true).sorted(by: AppModel.byName)
            workouts = try store.workouts()
            routines = try store.routines()
            programs = try store.programs()
            moves = try store.moves()
            past = try Past(store)
            gyms = try store.gyms(includeArchived: true)
            equipment = try store.equipment()
            machines = try store.gymMachines()
            workoutDraft = try store.draft(.workout)
            routineDraft = try store.draft(.routine)
            live = try store.unfinishedSession().map { try LiveModel.load($0, from: store) }
            profile = try store.profile()
            bodyWeight = try store.bodyWeights().last
            bodyFat = try store.bodyFats().last
            places = PlaceFile.load()
        }
    }

    /// What today's plan needs to know about finished workouts.
    struct Past: Sendable {
        /// Their plans, oldest first, for a rotation.
        let finished: [UUID]
        let today: [SessionSummary]

        nonisolated init(_ store: FlexStore) throws {
            let day = LocalDay(.now, in: .current)
            finished = try store.finishedWorkoutIds()
            today = try store.sessionSummaries(from: day, through: day)
        }
    }

    init(_ loaded: Loaded) {
        store = loaded.store
        exercises = loaded.exercises
        workouts = loaded.workouts
        routines = loaded.routines
        programs = loaded.programs
        moves = loaded.moves
        past = loaded.past
        today = PlanCalendar(routines: [], workouts: [], done: [], today: LocalDay(.now, in: .current))
        gyms = loaded.gyms
        equipment = loaded.equipment
        machines = loaded.machines
        workoutDraft = loaded.workoutDraft
        routineDraft = loaded.routineDraft
        profile = loaded.profile
        bodyWeight = loaded.bodyWeight
        bodyFat = loaded.bodyFat
        exercisesById = Dictionary(uniqueKeysWithValues: loaded.exercises.map { ($0.id, $0) })
        let ids = Dictionary(loaded.exercises.filter { $0.createdBy == .flex }.map { ($0.name, $0.id) }, uniquingKeysWith: { first, _ in first })
        onDemand = Dictionary(grouping: OnDemandWorkout.all, by: \.group).mapValues { $0.map { $0.made(ids: ids) } }
        let options = LaunchOptions.current, isDemo = options.usesDemoData
        usesHealth = isDemo || UserDefaults.standard.bool(forKey: Self.healthKey)
        health = isDemo ? FakeHealth() : AppleHealth()
        music = MusicModel(isDemo ? FakeMusic() : AppleMusic())
        finder = GymFinder(isDemo: isDemo, places: loaded.places)
        sensor = isDemo ? FakeSensor() : HealthSensor()
        lockScreen = options.showsOutside ? LiveActivityScreen() : NoLockScreen()
        sensor.onReading = { [weak self] in self?.receive($0) }
        finder.gyms = Set(activeGyms.map(\.id)) // `didSet` does not run in here
        refreshToday()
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

    /// Neither its name nor its muscles change, so nothing is sorted or drawn again.
    func setBookmark(_ id: UUID, _ isOn: Bool) throws {
        guard var changed = exercisesById[id], let place = exercises.firstIndex(where: { $0.id == id }) else { return }
        changed.bookmarkedAt = isOn ? .now : nil
        try store.save(changed)
        exercisesById[id] = changed
        exercises[place] = changed
    }

    func save(_ workout: Workout) throws {
        if workout.createdBy == .user, self.workout(workout.id) == nil { justMade = workout.id }
        var workout = workout
        if let known = self.workout(workout.id) { workout.favoritedAt = known.favoritedAt } // a draft can be older than the heart
        try store.save(workout)
        workouts = try store.workouts()
        refreshMuscles()
    }

    /// Neither its name nor its muscles change, so nothing is sorted or drawn again.
    func setFavorite(_ id: UUID, _ isOn: Bool) throws {
        try keepOnDemand(id)
        guard let place = workouts.firstIndex(where: { $0.id == id }) else { return }
        var changed = workouts[place]
        changed.favoritedAt = isOn ? .now : nil
        try store.save(changed)
        workouts[place] = changed
    }

    func workout(_ id: UUID) -> Workout? {
        workouts.first { $0.id == id }
    }

    /// A saved workout, or a ready-made one that the user has not used yet.
    func anyWorkout(_ id: UUID) -> Workout? {
        workout(id) ?? onDemand.values.lazy.flatMap(\.self).first { $0.id == id }
    }

    /// A ready-made workout becomes one of the user's once they start or like it.
    private func keepOnDemand(_ id: UUID) throws {
        guard workout(id) == nil, let ready = anyWorkout(id) else { return }
        try save(ready)
    }

    /// Also takes the workout out of every routine.
    func deleteWorkout(_ id: UUID) throws {
        try store.deleteWorkout(id)
        workouts.removeAll { $0.id == id }
        workoutMuscles[id] = nil
        try loadPlans()
    }

    // MARK: Routines and drafts

    /// Making one routine active makes the others inactive.
    func save(_ routine: Routine) throws {
        try store.save(routine)
        try loadPlans()
    }

    func deleteRoutine(_ id: UUID) throws {
        try store.deleteRoutine(id)
        try loadPlans()
    }

    /// Making a program active makes every routine and other program inactive.
    func save(_ program: Program) throws {
        try store.save(program)
        try loadPlans()
    }

    func deleteProgram(_ id: UUID) throws {
        try store.deleteProgram(id)
        try loadPlans()
    }

    /// Programs first, because a change to `routines` is what everything else follows.
    private func loadPlans() throws {
        programs = try store.programs()
        moves = try store.moves()
        routines = try store.routines()
    }

    private func refreshToday() {
        today = calendar(done: past.today)
        planVersion += 1
        routineToday = today.routine(on: today.today)
    }

    private func calendar(done: [SessionSummary]) -> PlanCalendar {
        PlanCalendar(
            routines: routines, programs: programs, workouts: workouts, done: done, moves: moves, finished: past.finished, today: LocalDay(.now, in: .current)
        )
    }

    /// The plan for any days, with what was done on them.
    func calendar(from first: LocalDay, through last: LocalDay) async -> PlanCalendar {
        let store = store
        return calendar(done: await Task.detached { (try? store.sessionSummaries(from: first, through: last)) ?? [] }.value)
    }

    private func loadPast() {
        Task { [weak self, store] in
            guard let past = try? await Task.detached(operation: { try Past(store) }).value, let self else { return }
            self.past = past
            refreshToday()
            planChanged() // a rotation goes on
        }
    }

    // MARK: Moving a session

    func move(_ workoutId: UUID, from: LocalDay, to: LocalDay) throws { try keep(moves.moving(workoutId, from: from, to: to)) }

    func resetWeek(_ first: LocalDay) throws { try keep(moves.resetting(week: first)) }

    private func keep(_ changed: [PlanMove]) throws {
        guard changed != moves else { return }
        try store.save(changed)
        moves = changed
        refreshToday()
        planChanged()
    }

    /// The days of a routine's page, with the names of their workouts.
    func split(of routine: Routine, from start: WeekStart) -> [SplitDay] {
        let ids = Set(routine.workoutIds)
        let names = Dictionary(uniqueKeysWithValues: workouts.filter { ids.contains($0.id) }.map { ($0.id, $0.name) })
        return routine.split(names, from: start, next: routine.isRotation ? next(of: routine) : nil)
    }

    /// The next workout of a rotation, also of one that is not active.
    func next(of routine: Routine) -> UUID? {
        if routine.id == routineToday?.id {
            switch today.nextUp {
            case .workout(let id): return id
            case .rest(_, let id, _): return id
            }
        }
        if routine.isRotation { return routine.nextInRotation(after: past.finished) }
        switch routine.nextUp(on: today.today.weekday) {
        case .workout(let id): return id
        case .rest(_, let id, _): return id
        }
    }

    // MARK: Equipment and generated plans

    /// What the user can train with. Nil means everything.
    var kinds: Set<EquipmentKind>? { profile.equipment.map(Set.init) }

    func setKinds(_ kinds: Set<EquipmentKind>) throws {
        var changed = profile
        changed.equipment = kinds.isSuperset(of: EquipmentKind.checklist) ? nil : EquipmentKind.checklist.filter(kinds.contains)
        if changed != profile { try save(changed) }
    }

    /// Saves the workouts of a generated plan (S11). Returns one workout for each day.
    func generate(_ split: Split, days: Int, replacing old: [UUID] = []) async throws -> (order: [UUID], made: [UUID]) {
        let ids = try await Task.detached { try FlexStore.starterIds() }.value
        let plan = PlanGenerator.workouts(for: split, days: days, equipment: kinds, goals: profile.goals, ids: ids, library: exercises)
        var taken = Set(workouts.filter { !old.contains($0.id) }.map(\.name))
        for var workout in plan.workouts {
            workout.name = Routine.freeName(workout.name, taken: taken)
            taken.insert(workout.name)
            try store.save(workout)
        }
        workouts = try store.workouts()
        refreshMuscles()
        return (plan.order, plan.workouts.map(\.id))
    }

    /// Generated workouts go with a routine that was thrown away, unless something uses them by now.
    func dropGenerated(_ ids: [UUID]) {
        let used = Set(routines.flatMap(\.workoutIds)).union(past.finished)
        for id in ids where !used.contains(id) && running?.session.workoutId != id { try? deleteWorkout(id) }
    }

    /// A plan file that waits for the Workouts tab.
    var planToOpen: URL?

    var activeProgram: Program? { programs.first(where: \.isActive) }

    // MARK: Ready-made plans

    /// Adds a plan with its workouts. A taken name gets a number.
    func add(_ routine: Routine, with workouts: [Workout]) throws -> Routine {
        var routine = routine
        routine.name = Routine.freeName(routine.name, taken: Set(routines.map(\.name)))
        try store.save(routine, with: workouts)
        self.workouts = try store.workouts()
        try loadPlans()
        refreshMuscles()
        return routine
    }

    /// Adds a plan from another FLEX user (S43). It returns the page to open.
    func add(_ plan: PlanFile) throws -> WorkoutsView.Route? {
        let copies = plan.copies(library: exercises, takenRoutines: Set(routines.map(\.name)), takenPrograms: Set(programs.map(\.name)))
        try store.save(copies)
        for exercise in copies.exercises where self.exercise(exercise.id) == nil { try save(exercise) }
        workouts = try store.workouts()
        try loadPlans()
        refreshMuscles()
        if let program = copies.program { return .program(program.id) }
        return copies.routines.first.map { .routine($0.id) } ?? copies.workouts.first.map { .workout($0.id) }
    }

    /// Adds a season plan (S2), all of it or nothing.
    func add(_ made: SeasonPlan.Made) throws {
        try store.save(PlanFile.Copies(program: made.program, routines: made.routines, workouts: made.workouts))
        workouts = try store.workouts()
        try loadPlans()
        refreshMuscles()
    }

    /// Routines for the list. Those of a season plan are on the program's page.
    var listedRoutines: [Routine] {
        let used = Set(programs.flatMap(\.phases).flatMap(\.weeks).compactMap(\.routineId))
        return routines.filter { !($0.isSeasonPart && used.contains($0.id)) }
    }

    var listedWorkouts: [Workout] {
        let listed = Set(listedRoutines.map(\.id)), hidden = Set(routines.filter { !listed.contains($0.id) }.flatMap(\.workoutIds))
        return workouts.filter { $0.favoritedAt != nil || !(hidden.contains($0.id) && $0.createdBy == .flex) }
    }

    func planFile(_ workout: Workout) -> PlanFile { PlanFile(workout, exercises: exercises) }
    func planFile(_ routine: Routine) -> PlanFile { PlanFile(routine, workouts: workouts, exercises: exercises) }
    func planFile(_ program: Program) -> PlanFile { PlanFile(program, routines: routines, workouts: workouts, exercises: exercises) }

    /// Makes the user's own copy, such as "PPL Adjusted" (S10). It takes over
    /// from an original in use. The original itself never changes.
    func modify(_ routine: Routine) throws -> Routine {
        let known = Dictionary(uniqueKeysWithValues: workouts.map { ($0.id, $0) })
        var copy = routine.adjusted(workouts: known, taken: Set(routines.map(\.name)))
        copy.routine.isActive = routine.isActive
        let made = try add(copy.routine, with: copy.workouts)
        if var program = activeProgram, program.phases.flatMap(\.weeks).contains(where: { $0.routineId == routine.id }) {
            for phase in program.phases.indices {
                for week in program.phases[phase].weeks.indices where program.phases[phase].weeks[week].routineId == routine.id {
                    program.phases[phase].weeks[week].routineId = made.id
                }
            }
            try save(program)
        }
        return made
    }

    /// A workout the user may change. A ready-made one stays as it is, so this
    /// makes a copy of its plan, or of the workout alone, and returns that one.
    /// The copy of a favorite is a favorite too.
    func editable(_ workout: Workout) throws -> Workout {
        guard workout.createdBy == .flex else { return workout }
        let copy = try ownCopy(of: workout)
        guard workout.favoritedAt != nil else { return copy }
        try setFavorite(copy.id, true)
        return self.workout(copy.id) ?? copy
    }

    private func ownCopy(of workout: Workout) throws -> Workout {
        if let routine = routines.first(where: { $0.isReadyMade && $0.workoutIds.contains(workout.id) }),
           let place = routine.days.firstIndex(where: { $0.workoutId == workout.id }),
           let copy = try modify(routine).days[place].workoutId.flatMap(self.workout) { return copy }
        let copy = workout.copied(name: Routine.adjustedName(workout.name, taken: Set(workouts.map(\.name))))
        try save(copy)
        for var routine in routines where !routine.isReadyMade && routine.workoutIds.contains(workout.id) {
            for day in routine.days.indices where routine.days[day].workoutId == workout.id { routine.days[day].workoutId = copy.id }
            try save(routine)
        }
        return copy
    }

    // MARK: All data

    /// Reads everything again, after a restore or an erase.
    func reload() async throws {
        let store = store
        let loaded = try await Task.detached { try Loaded(store: store) }.value
        exercisesById = Dictionary(uniqueKeysWithValues: loaded.exercises.map { ($0.id, $0) })
        (exercises, workouts, gyms, equipment, machines) = (loaded.exercises, loaded.workouts, loaded.gyms, loaded.equipment, loaded.machines)
        (workoutDraft, routineDraft, profile) = (loaded.workoutDraft, loaded.routineDraft, loaded.profile)
        (bodyWeight, bodyFat, programs, moves, past) = (loaded.bodyWeight, loaded.bodyFat, loaded.programs, loaded.moves, loaded.past)
        workoutMuscles = [:]
        routines = loaded.routines
        historyChanged()
        if live == nil, let running = loaded.live { open(running) }
    }

    /// Adds workouts from another app (S8). Nil when all of them are here already.
    func importHistory(_ sessions: [Session], from app: OldApp, exercises: [Exercise], picks: [String: UUID]) async throws -> ImportBatch? {
        let store = store
        let batch = try await Task.detached { try store.add(sessions, from: app, exercises: exercises, picks: picks) }.value
        if batch != nil { try await reload() }
        return batch
    }

    func undoImport(_ id: UUID) async throws {
        let store = store
        try await Task.detached { try store.undoImport(id) }.value
        try await reload()
    }

    /// Takes away everything FLEX keeps on this iPhone (N6). Apple Health keeps its own copies.
    func eraseAll() async throws {
        let store = store
        try await Task.detached { try store.eraseAll() }.value
        await HeartFiles.shared.clean { [] }
        if let id = Bundle.main.bundleIdentifier { UserDefaults.standard.removePersistentDomain(forName: id) }
        stopUsingHealth()
        finder.erase()
        try await reload()
        wasErased = true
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

    /// Starts at the gym the user is in, or at the workout's own.
    func start(_ workoutId: UUID) async throws { try await start(workoutId, at: finder.here) }

    /// Copies a workout into a new session and opens it. Only one runs at a time.
    /// Without a gym it uses the workout's own.
    func start(_ workoutId: UUID, at gymId: UUID?) async throws {
        if let live, !live.isClosed {
            showsLive = true
            return
        }
        guard !isStarting else { return }
        isStarting = true
        defer { isStarting = false }
        try keepOnDemand(workoutId)
        let store = store
        let started = try await Task.detached {
            try store.startSession(workoutId: workoutId, gymId: gymId, at: .now).map { try LiveModel.load($0, from: store) }
        }.value
        if let started { open(started) }
    }

    private func open(_ workout: LiveWorkout) {
        quick.stop() // one clock at a time
        let alerts: any WorkoutAlerts = LaunchOptions.current.usesDemoData ? SilentAlerts() : SystemAlerts()
        live = LiveModel(workout, store: store, app: self, alerts: alerts)
        live?.opened()
        guard running != nil else { return } // forgotten long ago, and now ended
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

    struct Story: Identifiable {
        let id: UUID
        let card: ShareCard
    }

    /// The workout to post, once it is saved and its own screen is gone.
    var story: Story?
    private var postsStory = false
    /// One more week, shown before the story.
    var win: StreakWin?
    private var storyAfterWin: Story?
    /// START asked for a new workout. The Workouts tab opens the builder.
    var wantsNew: NewPlan?
    /// Where the Create card stands while its menu is open. Nil when the menu is closed.
    var createFrom: CGRect?

    /// Saves first, so that a story nobody posts never costs a workout.
    func finishForStory(_ live: LiveModel, rpe: Double?, notes: String) {
        postsStory = true
        live.finish(rpe: rpe, notes: notes)
        postsStory = false // also when it could not be saved
    }

    /// Shown once the workout's screen is gone.
    var notice: String?

    func didForget(_ name: String, endedAt end: Date) {
        notice = "You had not touched \(name) for a while, so FLEX saved it up to your last set, at \(end.formatted(date: .omitted, time: .shortened)). You can correct it in Logs."
    }

    /// A button on the "Still training?" notification.
    func answer(_ answer: QuietAnswer) async {
        guard let live = running else { return }
        live.catchUp()
        guard running != nil else { return }
        if answer == .end { live.endForgotten() } else { live.answer(answer) }
        if UIApplication.shared.applicationState == .background { enterBackground() }
        await live.alertsSettled()
        await lockScreen.settled()
    }

    private func showOnLockScreen() {
        guard let live = running else { return }
        lockScreen.show(live.card, of: live.session.id)
    }

    /// FLEX is on screen again.
    func enterForeground() {
        running?.enterForeground()
        quick.catchUp()
        lockScreen.refresh()
        finder.lookAround()
        // The day may have changed, and with it the week of a program.
        if today.today != LocalDay(.now, in: .current) { loadPast() }
        shareGrid()
    }

    func enterBackground() {
        running?.enterBackground(runsOn: sensor.isRunning)
        quick.enterBackground()
    }

    /// A button on the Lock Screen (S5). One that belongs to an old card does nothing.
    func run(_ command: LiveCommand) async {
        if let live = running {
            live.catchUp()
            if command.applies(to: live.workout) {
                switch command {
                case .log(let id): live.toggleDone(id)
                case .skipRest: live.skipRest()
                case .turn(let id, let steps): live.turnNow(.weight, of: id, by: steps)
                case .addAmount(let id, let steps): live.turnNow(.amount(of: live.workout.target(id)?.measure ?? .reps), of: id, by: steps)
                case .addRest(_, let seconds): live.addRest(seconds)
                case .nextExercise: if let next = live.workout.nextExercise { live.focus(next.id) }
                }
            }
            showOnLockScreen()
            if UIApplication.shared.applicationState == .background { enterBackground() }
            // iOS ignores a button while its last tap is still at work, and these come in
            // bursts. They change no alarm, so there is none to wait for.
            switch command {
            case .turn, .addAmount: break
            default: await live.alertsSettled()
            }
        }
        await lockScreen.settled()
    }

    /// Called by the running workout once it is saved or thrown away.
    func closeLive() {
        let done = finished
        finished = nil
        if let done { Task { [postsStory] in await show(done, postsStory: postsStory) } }
        pulseEnd?.cancel()
        pulse = nil
        lockScreen.show(nil, of: nil)
        if !usesHealth { sensor.discard() } else if let done { Task { [sensor] in await sensor.finish(done) } } else { sensor.discard() }
        if showsLive {
            showsLive = false // `forgetLive` runs once the screen is gone
            // A screen that closes before it has opened never says that it is gone.
            Task { [weak self] in
                try? await Task.sleep(for: .seconds(2))
                self?.forgetLive()
            }
        } else {
            live = nil
        }
        historyChanged()
    }

    /// First the streak, if this session won the week, then the story.
    private func show(_ done: Session, postsStory: Bool) async {
        let next = postsStory ? Story(id: done.id, card: await shareCard(done)) : nil
        let won = await streakWin(by: done.localDay)
        // Someone who forgot their workout gets the message about that instead.
        guard let won, notice == nil else { return story = next }
        storyAfterWin = next
        win = won
    }

    /// Demo data only wins when a test asks for it, so that no other test meets the page.
    private func streakWin(by day: LocalDay) async -> StreakWin? {
        guard StreakWin.isOn else { return nil }
        let isDemo = LaunchOptions.current.usesDemoData
        if isDemo, !UserDefaults.standard.bool(forKey: "FLEXStreakWin") { return nil }
        let streak = await streak(), today = LocalDay(.now, in: .current)
        if isDemo { return Self.demoWin(streak, today) }
        return streak.isWon(by: day) ? StreakWin(streak: streak, today: today) : nil
    }

    func showDemoWin() async { win = Self.demoWin(await streak(), LocalDay(.now, in: .current)) }

    /// The sessions that are missing go on this week's days, today first.
    private static func demoWin(_ streak: Streak, _ today: LocalDay) -> StreakWin {
        let days = (0...6).map { streak.weekStart + (today - streak.weekStart + 7 - $0) % 7 }
        let free = days.filter { !streak.days.contains($0) || $0 == today }
        return StreakWin(streak: streak.adding((0..<streak.needed).map { free[$0 % free.count] }), today: today)
    }

    func didCloseWin() {
        story = storyAfterWin
        storyAfterWin = nil
    }

    /// A workout from the Watch was saved.
    func didReceiveWorkout() { historyChanged() }

    func historyChanged() {
        lastKilograms = nil
        historyVersion += 1
        loadPast()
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
    }

    func startList() async -> StartList {
        let store = store
        return await Task.detached {
            StartList(recent: (try? store.recentWorkouts()) ?? [])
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

    func notes(matching search: String) async -> [NoteMatch] {
        let store = store
        return await Task.detached { (try? store.notes(matching: search)) ?? [] }.value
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

    /// What a shared photo shows (S13).
    func shareCard(_ session: Session) async -> ShareCard {
        let store = store
        return await Task.detached {
            let before = (try? store.bestLifts(before: session.start)) ?? []
            return ShareCard(session, before: Dictionary(before.map { ($0.id, $0.kilograms) }) { first, _ in first })
        }.value
    }

    // MARK: Apple Health and the Home Screen

    private static let healthKey = "usesHealth"

    /// Asks iOS, then uses Apple Health from here on, also in a workout under way.
    func useHealth() async throws {
        try await health.askPermission()
        setHealth(true)
        if let bodyWeight { await health.save(bodyWeight) }
        if let bodyFat { await health.save(bodyFat) }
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

    /// The user walked into a gym, maybe with FLEX closed (S38).
    func arrive(at gymId: UUID) async {
        guard finder.reminds, let gym = gym(gymId), gym.archivedAt == nil else { return }
        let day = LocalDay(.now, in: .current), plan = await calendar(from: day, through: day)
        let hasTrained = await !sessions(on: day).isEmpty
        guard StartReminder.isDue(today: day, last: finder.lastReminder, hasTrainedToday: hasTrained, isTraining: running != nil) else { return }
        let next: Workout? = if case .workout(let id) = plan.nextUp { workout(id) } else { nil }
        await finder.remind(at: gym.name, workout: next?.name, today: day)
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
        await muscles(of: routine.days.compactMap { $0.workoutId.flatMap(workout) })
    }

    func muscles(of workouts: [Workout]) async -> [MuscleUse] {
        let blocks = workouts.flatMap(\.blocks)
        let exercises = exercisesById, last = lastKilograms ?? [:]
        return await Task.detached {
            Training.muscleShares(of: blocks, exercises: exercises, lastKilograms: last).uses()
        }.value
    }

    /// Works out every tiny map away from the main thread, so scrolling never waits.
    private func refreshMuscles() {
        muscleWork?.cancel()
        let saved = Set(workouts.map(\.id))
        let workouts = workouts + onDemand.values.flatMap(\.self).filter { !saved.contains($0.id) }
        let exercises = exercisesById, known = lastKilograms, store = store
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
        if usesHealth { Task { [health] in await health.save(entry) } }
    }

    func saveBodyFat(_ percent: Double) throws {
        let id = bodyFat.flatMap { Calendar.current.isDateInToday($0.date) ? $0.id : nil }
        let entry = BodyFat(id: id ?? UUID(), date: .now, percent: percent)
        try store.save(entry)
        bodyFat = entry
        if usesHealth { Task { [health] in await health.save(entry) } }
    }

    nonisolated private static func byName(_ a: Exercise, _ b: Exercise) -> Bool {
        a.name.localizedStandardCompare(b.name) == .orderedAscending
    }
}
