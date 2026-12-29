import FlexCore
import FlexStore
import Foundation
import Observation
#if os(iOS)
import UIKit
#endif

/// The app around a running workout. The iPhone's knows every exercise and
/// machine. The Watch's only knows the ones in its plan, and never changes a machine.
@MainActor
protocol LiveHost: AnyObject {
    func exercise(_ id: UUID) -> Exercise?
    func machine(for exercise: BlockExercise, at gymId: UUID?) -> Equipment?
    func remember(machine: UUID?, for exerciseId: UUID, at gymId: UUID) throws
    func gym(_ id: UUID?) -> Gym?
    func machine(_ id: UUID?) -> Equipment?
    /// Every change, once it is saved.
    func didSave(_ workout: LiveWorkout)
    /// The workout is saved with its end, just before it closes.
    func didFinish(_ session: Session)
    func closeLive()
}

extension LiveHost {
    func machine(for exercise: BlockExercise, at gymId: UUID?) -> Equipment? { nil }
    func remember(machine: UUID?, for exerciseId: UUID, at gymId: UUID) throws {}
    func gym(_ id: UUID?) -> Gym? { nil }
    func didSave(_ workout: LiveWorkout) {}
    func didFinish(_ session: Session) {}
}

/// Runs one workout, on the iPhone or on the Watch. Every change is written to the database before the screen
/// shows it, and every clock is worked out from saved dates.
@MainActor @Observable
final class LiveModel {
    private(set) var workout: LiveWorkout
    /// The exercise on the card, in card view.
    private(set) var focusId: UUID?
    var error: String?
    /// Goes up each time a rest ends, to flash the screen.
    private(set) var restsEnded = 0
    /// AMRAP: the time is up, and the user may have done part of a round.
    var askedForExtraReps: UUID?
    var showsFinish = false
    /// Saved or thrown away. Nothing changes after this, not even a late Undo.
    private(set) var isClosed = false
    /// No sounds or speech for the rest of this workout.
    var isMuted = false { didSet { schedule() } }

    private unowned let app: any LiveHost
    private let store: FlexStore
    private let alerts: any WorkoutAlerts
    private var wake: Task<Void, Never>?
    private var typing: Task<Void, Never>?
    /// Behind another app or a locked screen, but kept running by Apple's workout session.
    private var runsHidden = false
    /// The last tick by the phone's clock, and by one that nobody can set and
    /// that runs on while the phone sleeps.
    private var tick: (date: Date, real: ContinuousClock.Instant)?

    init(_ workout: LiveWorkout, store: FlexStore, app: any LiveHost, alerts: any WorkoutAlerts) {
        self.workout = workout
        self.store = store
        self.app = app
        self.alerts = alerts
        focusId = workout.state.currentSetId.flatMap { workout.exercise(ofSet: $0)?.id } ?? workout.exercises.first?.id
        catchUp()
    }

    /// Reads what the user did last time. Runs away from the main thread.
    nonisolated static func load(_ session: Session, from store: FlexStore) throws -> LiveWorkout {
        var lastTimes: [UUID: LastPerformance] = [:]
        for exercise in session.blocks.flatMap(\.exercises) {
            guard let id = exercise.exerciseId else { continue }
            lastTimes[exercise.id] = try store.lastPerformance(of: id, on: exercise.equipmentId, before: session.start)
        }
        var workout = LiveWorkout(
            session, state: try store.draft(.live), lastTimes: lastTimes,
            lastSession: try session.workoutId.flatMap { try store.lastSession(of: $0, before: session.start) }
        )
        #if os(iOS)
        // The Watch only knows the last few workouts, so its medals would be wrong.
        workout.records = try store.records(of: Set(session.blocks.flatMap(\.exercises).compactMap(\.exerciseId)), before: session.start)
        #endif
        return workout
    }

    // MARK: Reading

    var session: Session { workout.session }
    var isPaused: Bool { workout.isPaused }

    private var unit: WeightUnit {
        UserDefaults.standard.string(forKey: "weightUnit").flatMap(WeightUnit.init) ?? .lb
    }

    func kind(_ exercise: SessionExercise) -> EquipmentKind {
        exercise.exerciseId.flatMap(app.exercise)?.defaultEquipment ?? .other
    }

    func setup(_ exercise: SessionExercise) -> LoadSetup {
        let gear = app.gym(session.gymId)?.gear, bar = exercise.exerciseId.flatMap(app.exercise)?.bar
        return workout.setup(exercise, kind: kind(exercise), unit: unit, bar: gear?.bar(for: bar) ?? bar)
            .fitted(to: gear, stack: app.machine(exercise.equipmentId)?.stack)
    }

    func entry(_ setId: UUID) -> SetEntry {
        guard let exercise = workout.exercise(ofSet: setId) else { return SetEntry() }
        return workout.entry(for: setId, setup: setup(exercise))
    }

    // MARK: Saving

    /// Runs a change on a copy, saves it, and only then shows it. Returns
    /// whether it was saved.
    @discardableResult
    private func change(savesSession: Bool = false, _ edit: (inout LiveWorkout) throws -> Void) -> Bool {
        guard !isClosed else { return false }
        var next = workout
        do {
            try edit(&next)
            next.state.lastTick = .now
            if savesSession { try store.save(next.session) }
            try store.saveDraft(next.state, as: .live)
            typing?.cancel()
            workout = next
            schedule()
            app.didSave(next)
            return true
        } catch {
            self.error = error.localizedDescription
            return false
        }
    }

    // MARK: Sets

    func select(_ setId: UUID) {
        change { $0.state.currentSetId = setId }
        focusId = workout.exercise(ofSet: setId)?.id
    }

    /// Changes the numbers of a set. One that is done is saved again.
    func edit(_ setId: UUID, _ edit: (inout SetEntry) -> Void) {
        var entry = entry(setId)
        edit(&entry)
        if workout.isDone(setId) {
            guard let exercise = workout.exercise(ofSet: setId), let log = workout.finished(setId, entry: entry, at: .now) else { return }
            change {
                try store.log(log, in: exercise.id)
                $0.apply(log)
            }
        } else {
            workout.state.entries[setId] = entry
            // Typing changes this on every key, so wait for a short pause.
            typing?.cancel()
            typing = Task { [weak self] in
                try? await Task.sleep(for: .milliseconds(300))
                guard !Task.isCancelled, let self else { return }
                do {
                    try store.saveDraft(workout.state, as: .live)
                    app.didSave(workout)
                } catch {
                    self.error = error.localizedDescription
                }
            }
        }
    }

    /// A typed or stepped weight. Bands stay on.
    func setWeight(_ hundredths: Int, of setId: UUID) {
        guard let exercise = workout.exercise(ofSet: setId) else { return }
        let setup = setup(exercise)
        let weight = Weight(hundredths: hundredths, unit: setup.unit)
        edit(setId) { $0.load = setup.load(selected: weight).keepingBands(of: $0.load) }
    }

    /// The Digital Crown: one number of a set, one step a click (M15).
    func turn(_ field: SetField, of setId: UUID, by steps: Int) {
        guard let exercise = workout.exercise(ofSet: setId) else { return }
        let setup = setup(exercise)
        edit(setId) { $0 = $0.turning(field, by: steps, setup: setup) }
    }

    func setPlates(_ plates: [Int], of setId: UUID) {
        guard let exercise = workout.exercise(ofSet: setId) else { return }
        let setup = setup(exercise)
        edit(setId) { $0.load = setup.load(plates: plates).keepingBands(of: $0.load) }
    }

    func setType(_ type: SetType, of setId: UUID) {
        edit(setId) { $0.type = type }
    }

    func toggleDone(_ setId: UUID) {
        if workout.isDone(setId) {
            change {
                try store.deleteSet(setId)
                $0.undo(setId)
            }
            return
        }
        guard let exercise = workout.exercise(ofSet: setId) else { return }
        let now = Date()
        guard let log = workout.finished(setId, entry: entry(setId), at: now) else {
            error = "Enter reps, time or distance first."
            return
        }
        change {
            if $0.isPaused { try resume(&$0, at: now) }
            if let rested = $0.endRest(at: now, byNextSet: true) { try save(rested, in: $0) }
            try store.log(log, in: exercise.id)
            $0.apply(log)
            $0.moveOn(from: setId, at: now)
        }
        if let next = workout.state.currentSetId { focusId = workout.exercise(ofSet: next)?.id }
    }

    private func save(_ log: SetLog, in workout: LiveWorkout) throws {
        if let exercise = workout.exercise(ofSet: log.id) { try store.log(log, in: exercise.id) }
    }

    func copy(_ setId: UUID) {
        let entry = entry(setId)
        change(savesSession: true) { _ = $0.copy(setId, entry: entry) }
    }

    /// Returns what puts the set back.
    func delete(_ setId: UUID) -> (() -> Void)? {
        var removed: LiveWorkout.RemovedSet?
        change(savesSession: true) { removed = $0.delete(setId) }
        guard let removed else { return nil }
        return { [weak self] in
            self?.change(savesSession: true) { $0.restore(removed) }
        }
    }

    // MARK: Exercises

    func focus(_ exerciseId: UUID) {
        focusId = exerciseId
        let sets = workout.exercises.first { $0.id == exerciseId }?.targets.map(\.id) ?? []
        if let open = sets.first(where: { !workout.isDone($0) }) { change { $0.state.currentSetId = open } }
    }

    func addSet(to exerciseId: UUID) {
        change(savesSession: true) { $0.addSet(to: exerciseId) }
        focus(exerciseId)
    }

    func editSetup(_ exercise: SessionExercise, _ edit: (inout LoadSetup) -> Void) {
        var setup = setup(exercise)
        edit(&setup)
        change { $0.change(setup, of: exercise.id) }
    }

    /// Switches one exercise between a weight and plates. The number carries
    /// over, as the fewest plates that fit.
    func usePlates(_ isOn: Bool, for exercise: SessionExercise, set setId: UUID) {
        editSetup(exercise) { $0.usesPlates = isOn }
        guard isOn else { return }
        let setup = setup(exercise), made = setup.plates(for: entry(setId).load)
        // A weight that plates cannot make stays, with a warning, until the user changes a plate.
        guard made.isExact else { return }
        edit(setId) { $0.load = setup.load(plates: made.plates).keepingBands(of: $0.load) }
    }

    /// Changes the bar or where the plates go, and works the weight out again.
    func editPlates(of exercise: SessionExercise, set setId: UUID, _ edit: (inout LoadSetup) -> Void) {
        let plates = setup(exercise).plates(for: entry(setId).load).plates
        editSetup(exercise, edit)
        setPlates(plates, of: setId)
    }

    func setNotes(_ notes: String) {
        change(savesSession: true) { $0.setNotes(notes) }
    }

    func setNote(_ note: String, for exerciseId: UUID) {
        change(savesSession: true) { $0.setNote(note, for: exerciseId) }
    }

    func setMachine(_ machine: Equipment?, for exercise: SessionExercise) throws {
        let setup = setup(exercise)
        if let gym = session.gymId, let id = exercise.exerciseId {
            try app.remember(machine: machine?.id, for: id, at: gym)
        }
        let used = machine ?? exercise.exerciseId.flatMap { app.machine(for: BlockExercise(exerciseId: $0), at: session.gymId) }
        change(savesSession: true) { $0.setMachine(used, for: exercise.id, setup: setup) }
        loadLastTime(exercise.id)
    }

    /// Moves the workout to another gym. Exercises with no sets yet get that gym's machines.
    func setGym(_ id: UUID?) {
        let waiting = workout.exercises.filter { $0.sets.isEmpty && kind($0) == .machine }
        let setups = waiting.map { setup($0) }
        change(savesSession: true) { workout in
            workout.setGym(app.gym(id))
            for (exercise, setup) in zip(waiting, setups) {
                let machine = exercise.exerciseId.flatMap { app.machine(for: BlockExercise(exerciseId: $0), at: id) }
                workout.setMachine(machine, for: exercise.id, setup: setup)
            }
        }
        for exercise in waiting { loadLastTime(exercise.id) }
    }

    func swap(_ exerciseId: UUID, for other: Exercise) {
        let machine = app.machine(for: BlockExercise(exerciseId: other.id), at: session.gymId)
        change(savesSession: true) { $0.swap(exerciseId, for: other, machine: machine) }
        focusId = workout.state.currentSetId.flatMap { workout.exercise(ofSet: $0)?.id }
        if let focusId { loadLastTime(focusId) }
    }

    func add(_ exercise: Exercise, block: Block) {
        // The block remembers last time's machine. The one used at this gym comes first.
        let machine = app.machine(for: block.exercises.first ?? BlockExercise(exerciseId: exercise.id), at: session.gymId)
        change(savesSession: true) { $0.add(exercise, block: block, machine: machine) }
        if let id = workout.exercises.last?.id { loadLastTime(id) }
    }

    func remove(_ exerciseId: UUID) {
        change(savesSession: true) { $0.removeExercise(exerciseId) }
        if focusId == exerciseId {
            focusId = workout.state.currentSetId.flatMap { workout.exercise(ofSet: $0)?.id } ?? workout.exercises.first?.id
        }
    }

    func move(_ exerciseId: UUID, by change: Int) {
        self.change(savesSession: true) { $0.moveBlock(of: exerciseId, by: change) }
    }

    private func loadLastTime(_ sessionExerciseId: UUID) {
        guard let exercise = workout.exercises.first(where: { $0.id == sessionExerciseId }), let id = exercise.exerciseId else { return }
        let store = store, start = session.start
        Task { [weak self] in
            let (last, records) = await Task.detached {
                (try? store.lastPerformance(of: id, on: exercise.equipmentId, before: start), try? store.records(of: [id], before: start))
            }.value
            self?.workout.lastTimes[sessionExerciseId] = last
            #if os(iOS)
            self?.workout.records[id] = records?[id]
            #endif
        }
    }

    // MARK: Rest

    func pauseRest() {
        let now = Date()
        change { workout in
            if workout.state.rest?.isPaused == true {
                // A rest cannot run in a paused workout.
                if workout.isPaused { try resume(&workout, at: now) }
                workout.state.rest?.resume(at: now)
            } else {
                workout.state.rest?.pause(at: now)
            }
        }
    }

    func addRest(_ seconds: Int) {
        change { $0.state.rest?.add(seconds, at: .now) }
        catchUp()
    }

    func skipRest() {
        change { if let rested = $0.endRest(at: .now) { try save(rested, in: $0) } }
    }

    /// Sets the rest for the whole block, and for the rest that is running.
    func setRest(_ seconds: Int?, forBlock blockId: UUID) {
        change(savesSession: true) { workout in
            workout.setRest(seconds, forBlock: blockId)
            if let rest = workout.state.rest, let exercise = workout.exercise(ofSet: rest.setId), workout.block(of: exercise.id)?.id == blockId {
                var changed = RestTimer(after: rest.setId, seconds: seconds, at: rest.start)
                if let pausedAt = rest.pausedAt { changed.pause(at: pausedAt) }
                workout.state.rest = changed
            }
        }
        catchUp()
    }

    // MARK: Intervals

    func startRun(_ block: SessionBlock) {
        var random = SystemRandomNumberGenerator()
        let run = block.run(at: .now, using: &random)
        change {
            if $0.isPaused { try resume(&$0, at: .now) }
            if let rested = $0.endRest(at: .now, byNextSet: true) { try save(rested, in: $0) }
            $0.state.run = run
        }
    }

    func finishPhase(isDone: Bool) {
        guard var run = workout.state.run else { return }
        collect(isDone ? run.done(at: .now) : run.skip(at: .now), run)
    }

    func stopRun() {
        change { $0.stopRun() }
    }

    /// AMRAP: saves one round of every exercise.
    func addRound() {
        guard let run = workout.state.run else { return }
        saveRound(of: run.blockId, reps: nil)
    }

    func addExtraReps(_ reps: Int, to blockId: UUID) {
        askedForExtraReps = nil
        guard reps > 0, let block = session.blocks.first(where: { $0.id == blockId }) else { return }
        saveRound(of: blockId, reps: LiveWorkout.spread(reps, over: block.exercises.map { $0.targets.first?.reps ?? 0 }))
    }

    private func saveRound(of blockId: UUID, reps: [Int]?) {
        let now = Date()
        change(savesSession: true) { workout in
            for (place, id) in workout.addRound(to: blockId).enumerated() {
                guard let exercise = workout.exercise(ofSet: id) else { continue }
                var entry = workout.entry(for: id, setup: setup(exercise))
                if let reps { entry.reps = reps[place] }
                if let log = workout.finished(id, entry: entry, at: now) { workout.apply(log) } else { _ = workout.delete(id) }
            }
        }
    }

    /// Saves the phases that ended, then shows what comes next.
    @discardableResult
    private func collect(_ ended: [IntervalRun.Ended], _ run: IntervalRun) -> Bool {
        guard !ended.isEmpty else { return true }
        let logs = workout.logs(for: ended) { entry($0) }
        let isSaved = change { workout in
            for log in logs {
                try save(log, in: workout)
                workout.apply(log)
            }
            workout.state.run = run.isFinished ? nil : run
            if run.isFinished { workout.state.currentSetId = workout.order.first { !workout.isDone($0) } }
        }
        guard isSaved else { return false }
        let date = ended[ended.count - 1].date
        if run.isFinished {
            tell("Block done", at: date)
            if run.type == .amrap { askedForExtraReps = run.blockId }
        } else if let phase = run.current {
            tell(name(of: phase), at: date)
        }
        return true
    }

    /// Quiet about a change that happened while FLEX was asleep. The phone's own
    /// alert told the user then.
    private func tell(_ text: String, at date: Date) {
        guard date.timeIntervalSinceNow > -3 else { return }
        alerts.change(spoken: text, isMuted: isMuted)
    }

    /// "Burpees", "Rest" or "Warm-up"
    func name(of phase: RunPhase) -> String {
        guard phase.targetIds.count == 1, let id = phase.targetIds.first, let exercise = workout.exercise(ofSet: id) else { return phase.kind.title }
        return exercise.name
    }

    // MARK: Clocks

    /// Collects everything that ended while FLEX was closed or asleep.
    func catchUp() {
        guard !isClosed else { return }
        guard followClock() else { return tryAgainLater() }
        let now = Date()
        if var run = workout.state.run {
            let ended = run.advance(to: now)
            guard collect(ended, run) else { return tryAgainLater() }
        }
        if let rest = workout.state.rest, rest.isOver(at: now) {
            let end = rest.end ?? now
            guard change({ if let rested = $0.endRest(at: now) { try save(rested, in: $0) } }) else { return tryAgainLater() }
            restsEnded += 1
            tell("Rest is over", at: end)
        }
        schedule()
    }

    /// Keeps every clock right when the phone's own clock was changed. Returns
    /// false if that could not be saved.
    private func followClock() -> Bool {
        let now = Date(), real = ContinuousClock.now
        if let last = tick?.date ?? workout.state.lastTick {
            let passed = tick.map { $0.real.duration(to: real) / .seconds(1) }
            let moved = LiveWorkout.clockChange(from: last, to: now, passed: passed)
            guard moved == 0 || change(savesSession: true, { $0.shiftClocks(by: moved) }) else { return false }
        }
        tick = (now, real)
        return true
    }

    /// FLEX goes to the background, where iOS suspends it and may close it. Its own
    /// timer stops, and the phone's alerts take over until `catchUp`. They are
    /// already set, and stay as they are: iOS could stop FLEX halfway through.
    /// With `runsOn`, Apple's workout session keeps FLEX awake, so its clocks go on.
    func enterBackground(runsOn: Bool = false) {
        guard !isClosed else { return }
        wake?.cancel()
        runsHidden = runsOn
        if runsOn { waitForNext() }
        workout.state.lastTick = .now
        do { try store.saveDraft(workout.state, as: .live) } catch { self.error = error.localizedDescription }
    }

    func enterForeground() {
        runsHidden = false
        catchUp()
    }

    /// Waits until the alerts set last are with iOS.
    func alertsSettled() async { await alerts.settled() }

    /// The phone could not save, such as when it is full. Trying again at once
    /// would never stop.
    private func tryAgainLater() {
        wake?.cancel()
        wake = Task { [weak self] in
            try? await Task.sleep(for: .seconds(20))
            if !Task.isCancelled { self?.catchUp() }
        }
    }

    /// Wakes up at the next change, and leaves alerts for a locked phone.
    private func schedule() {
        wake?.cancel()
        guard !isClosed else { return }
        waitForNext()
        // The screen stays on while a workout runs, and sleeps as usual when it is paused (S36).
        keepScreenOn(!isPaused)
        let run = workout.state.run, rest = workout.state.rest
        var waiting = run?.upcoming().map { date, phase in
            TimerAlert(date: date, title: phase.map { name(of: $0) } ?? "Block done", body: session.name)
        } ?? []
        if let end = rest?.end {
            let set = workout.state.currentSetId.flatMap { workout.exercise(ofSet: $0)?.name }
            waiting.append(TimerAlert(date: end, title: "Rest is over", body: set.map { "Next: \($0)" } ?? session.name, isRest: true))
        }
        alerts.schedule(waiting, isMuted: isMuted)
    }

    /// Wakes up when the rest or interval ends, with beeps just before. Hidden,
    /// it is quiet and a second late, so iOS has given its own alert by then.
    private func waitForNext() {
        guard let end = [workout.state.run?.upcoming().first?.date, workout.state.rest?.end].compactMap(\.self).min() else { return }
        let warns = !runsHidden && UserDefaults.standard.bool(forKey: AlertSetting.warning)
        let beeps = warns ? Countdown.beeps(before: end, after: .now) : [], next = runsHidden ? end + 1 : end
        wake = Task { [weak self] in
            for beep in beeps {
                try? await Task.sleep(for: .seconds(max(0, beep.timeIntervalSinceNow)))
                guard !Task.isCancelled else { return }
                guard let self else { return }
                // FLEX was asleep, so this beep is too late to mean anything.
                guard beep.timeIntervalSinceNow > -0.5 else { continue }
                alerts.beep(isMuted: isMuted)
            }
            try? await Task.sleep(for: .seconds(max(0, next.timeIntervalSinceNow)))
            guard !Task.isCancelled else { return }
            self?.catchUp()
        }
    }

    /// The Watch has no such setting. Its workout session keeps FLEX running.
    private func keepScreenOn(_ isOn: Bool) {
        #if os(iOS)
        UIApplication.shared.isIdleTimerDisabled = isOn
        #endif
    }

    // MARK: The whole workout

    private func resume(_ workout: inout LiveWorkout, at now: Date) throws {
        workout.resume(at: now)
        try store.save(workout.session)
    }

    func togglePause() {
        change(savesSession: true) { if $0.isPaused { $0.resume(at: .now) } else { $0.pause(at: .now) } }
    }

    func finish(rpe: Double?, notes: String) {
        do {
            let session = workout.finished(at: .now, rpe: rpe, notes: notes)
            try store.save(session)
            app.didFinish(session)
            close()
        } catch {
            self.error = error.localizedDescription
        }
    }

    func discard() {
        do {
            try store.deleteSession(session.id)
            close()
        } catch {
            self.error = error.localizedDescription
        }
    }

    private func close() {
        isClosed = true
        typing?.cancel()
        wake?.cancel()
        keepScreenOn(false)
        alerts.schedule([], isMuted: isMuted)
        try? store.saveDraft(LiveState?.none, as: .live)
        app.closeLive()
    }
}
