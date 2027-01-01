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
    /// Nobody answered, so FLEX ended the workout at its last set. Called before `didFinish`.
    func didForget(_ name: String, endedAt end: Date)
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
    var showsFinish = false {
        // "Keep training" on the finish screen also answers the question.
        didSet { if oldValue, !showsFinish, endsAt != nil, !isClosed { answer(.keep) } }
    }
    /// "You started 40 seconds ago." Asks whether to throw away a workout that was probably a mistake.
    var shortQuestion: String?
    /// Set when Finish has nothing to save. Only the Watch says so.
    var asksAboutEmpty = false
    /// The set the user just finished. Nil again after a moment.
    private(set) var recorded: Recorded?
    private var recordedEnd: Task<Void, Never>?
    /// Nobody has touched the workout for a while, and FLEX asks about it.
    private(set) var asksIfDone = false
    /// Set when the user ends a quiet workout: its last set, not now.
    private(set) var endsAt: Date?
    /// The clocks change the workout now, not the user.
    private var isAutomatic = false
    private var isOpen = false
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
        #else
        workout.bests = try store.bestEfforts()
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
            if !isAutomatic { next.touch(at: .now) }
            if savesSession { try store.save(next.session) }
            try store.saveDraft(next.state, as: .live)
            typing?.cancel()
            workout = next
            if !isAutomatic { (asksIfDone, endsAt) = (false, nil) }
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
            workout.touch(at: .now)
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

    /// The weight or the reps, from the Lock Screen. Saved at once, because iOS may stop FLEX right after.
    func turnNow(_ field: SetField, of setId: UUID, by steps: Int) {
        guard let exercise = workout.exercise(ofSet: setId) else { return }
        let entry = entry(setId).turning(field, by: steps, setup: setup(exercise))
        change { $0.state.entries[setId] = entry }
    }

    func rate(_ setId: UUID, _ rpe: Double) {
        edit(setId) { $0.rpe = rpe }
    }

    func setPlates(_ plates: [Int], of setId: UUID) {
        guard let exercise = workout.exercise(ofSet: setId) else { return }
        let setup = setup(exercise)
        edit(setId) { $0.load = setup.load(plates: plates).keepingBands(of: $0.load) }
    }

    func setType(_ type: SetType, of setId: UUID) {
        edit(setId) { $0.type = type }
    }

    /// A tap on a checkbox. The second half of a double tap on Skip lands on the
    /// checkbox that was behind it, so that one does not count.
    func tapDone(_ setId: UUID) {
        if let lastSkip, lastSkip.duration(to: .now) < .milliseconds(400) { return }
        toggleDone(setId)
    }

    func toggleDone(_ setId: UUID, at now: Date = .now) {
        if workout.isDone(setId) {
            change {
                try store.deleteSet(setId)
                $0.undo(setId)
            }
            recorded = nil
            return
        }
        guard let exercise = workout.exercise(ofSet: setId) else { return }
        guard let log = workout.finished(setId, entry: entry(setId), at: now) else {
            error = "Enter reps, time or distance first."
            return
        }
        change {
            if $0.isPaused { try resume(&$0, at: now) }
            if let rested = $0.endRest(at: now, byFinishing: setId) { try save(rested, in: $0) }
            try store.log(log, in: exercise.id)
            $0.apply(log)
            $0.moveOn(from: setId, at: now)
        }
        if let next = workout.state.currentSetId { focusId = workout.exercise(ofSet: next)?.id }
        guard workout.isDone(setId) else { return }
        tellIfActivityChanges(after: setId, at: now)
        if !isAutomatic, now.timeIntervalSinceNow > -3 { showRecorded(setId, of: exercise) }
    }

    private func showRecorded(_ setId: UUID, of exercise: SessionExercise) {
        guard let set = LiveSet.all(of: exercise, in: self).first(where: { $0.id == setId }) else { return }
        let new = Recorded(
            title: "\(set.name) recorded", exercise: exercise.name,
            detail: [set.weight, set.amount].compactMap(\.self).joined(separator: " × ")
        )
        recorded = new
        recordedEnd?.cancel()
        recordedEnd = Task { [weak self] in
            try? await Task.sleep(for: Recorded.time)
            if !Task.isCancelled { self?.recorded = nil }
        }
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

    private var lastSkip: ContinuousClock.Instant?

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
        guard workout.state.rest != nil else { return }
        lastSkip = .now
        change { if let rested = $0.endRest(at: .now) { try save(rested, in: $0) } }
    }

    /// Sets the rest that is running, and the others of its block.
    func setRest(_ seconds: Int?) {
        change(savesSession: true) { $0.setRest(seconds, at: .now) }
        catchUp()
    }

    // MARK: Sprints, efforts and stretches

    /// Which kind of screen a set needs.
    func face(ofSet id: UUID) -> SetFace {
        guard let exercise = workout.exercise(ofSet: id), let block = workout.block(of: exercise.id), let target = workout.target(id) else { return .lifting }
        let known = exercise.exerciseId.flatMap(app.exercise)
        return SetFace(target, in: block.type, category: known?.category, pattern: known?.pattern)
    }

    /// Whether the user goes on to something else than the set just done.
    func changesActivity(after setId: UUID) -> Bool {
        guard let next = workout.state.currentSetId, let old = workout.exercise(ofSet: setId), let new = workout.exercise(ofSet: next) else { return false }
        return LiveWorkout.isActivityChange(from: (old.id, face(ofSet: setId)), to: (new.id, face(ofSet: next)))
    }

    private func tellIfActivityChanges(after setId: UUID, at date: Date) {
        guard changesActivity(after: setId), date.timeIntervalSinceNow > -3,
              let next = workout.state.currentSetId.flatMap({ workout.exercise(ofSet: $0) }) else { return }
        alerts.newActivity(next.name, isMuted: isMuted)
    }

    /// Ends the rest, counts 3, 2, 1 and starts the clock of the current set.
    func startEffort(at now: Date = .now, countIn: Int = EffortTimer.countIn) {
        guard let id = workout.state.currentSetId, workout.state.run == nil, workout.state.effort == nil else { return }
        let entry = entry(id)
        change(savesSession: true) {
            if $0.isPaused { try resume(&$0, at: now) }
            if let rested = $0.endRest(at: now) { try save(rested, in: $0) }
            $0.startEffort(id, entry: entry, at: now, countIn: countIn)
        }
        focusId = workout.exercise(ofSet: id)?.id
        if countIn == 0 { catchUp() }
    }

    /// Saves the time, then goes on to the rest. During the count-in it only cancels.
    @discardableResult
    func finishEffort(at date: Date = .now) -> Bool {
        guard let effort = workout.state.effort, let exercise = workout.exercise(ofSet: effort.setId) else { return true }
        guard let log = workout.finishedEffort(entry: entry(effort.setId), at: date) else { return cancelEffort() }
        let isSaved = change {
            if $0.isPaused { try resume(&$0, at: date) }
            try store.log(log, in: exercise.id)
            $0.apply(log)
            $0.moveOn(from: log.id, at: date)
        }
        guard isSaved else { return false }
        if let next = workout.state.currentSetId { focusId = workout.exercise(ofSet: next)?.id }
        if changesActivity(after: log.id) { tellIfActivityChanges(after: log.id, at: date) } else { tell("Done", at: date) }
        return true
    }

    /// Stops the clock and logs nothing.
    @discardableResult
    func cancelEffort() -> Bool { change { $0.state.effort = nil } }

    /// Sets whose result the user has looked at.
    private var answered: Set<UUID> = []

    /// Whether a machine showed numbers that only the user can read.
    func asksForResult(_ setId: UUID) -> Bool {
        guard !answered.contains(setId), let log = workout.log(setId), log.watts == nil, let exercise = workout.exercise(ofSet: setId) else { return false }
        return ActivityWords.showsPower(exercise.name) || workout.target(setId)?.watts != nil
    }

    /// Nil and 0 mean that the user did not give a number.
    func saveResult(_ setId: UUID, watts: Int?, calories: Int?, tenths: Int? = nil, rpe: Double? = nil) {
        answered.insert(setId)
        edit(setId) { entry in
            entry.watts = watts.flatMap { $0 > 0 ? $0 : nil }
            entry.calories = calories.flatMap { $0 > 0 ? $0 : nil }
            if let tenths, tenths != (entry.seconds ?? 0) * 10 + (entry.tenths ?? 0) {
                entry.seconds = tenths / 10
                entry.tenths = tenths % 10
            }
            if let rpe { entry.rpe = rpe }
        }
    }

    /// Runs the last sprint again. Its first time is deleted.
    func redo(_ setId: UUID) {
        change {
            try store.deleteSet(setId)
            $0.redo(setId)
        }
        focusId = workout.exercise(ofSet: setId)?.id
    }

    func dropSet(of exerciseId: UUID) {
        change(savesSession: true) { $0.dropSet(of: exerciseId) }
    }

    /// The one thing the big button does now, for the Action button.
    func mainAction() {
        let state = workout.state
        if isPaused {
            togglePause()
        } else if let run = state.run {
            // Timed phases move on by themselves. A stray press must not end one.
            if run.type == .amrap, run.current?.kind == .work { addRound() } else if run.current?.seconds == nil { finishPhase(isDone: true) }
        } else if let effort = state.effort {
            if effort.seconds == nil, effort.untilStart(at: .now) == nil { finishEffort() }
        } else if let id = state.currentSetId, let exercise = workout.exercise(ofSet: id) {
            if let rest = state.rest, changesActivity(after: rest.setId) || face(ofSet: id) == .lifting {
                skipRest()
            } else if let block = workout.block(of: exercise.id), block.type.isInterval {
                startRun(block)
            } else if face(ofSet: id) == .lifting {
                toggleDone(id)
            } else {
                startEffort()
            }
        } else {
            askToFinish()
        }
    }

    // MARK: Intervals

    func startRun(_ block: SessionBlock, at start: Date = .now) {
        guard workout.state.run == nil else { return } // a second tap must not start it over
        var random = SystemRandomNumberGenerator()
        let run = block.run(at: start, using: &random)
        change {
            if $0.isPaused { try resume(&$0, at: .now) }
            if let rested = $0.startRun(run, at: .now) { try save(rested, in: $0) }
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
            if run.isFinished { workout.moveOn(fromBlock: run.blockId, at: ended[ended.count - 1].date) }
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
        isAutomatic = true
        defer { isAutomatic = false }
        guard followClock() else { return tryAgainLater() }
        let now = Date()
        if var run = workout.state.run {
            let ended = run.advance(to: now)
            guard collect(ended, run) else { return tryAgainLater() }
        }
        if var effort = workout.state.effort {
            let events = effort.events(at: now)
            if !events.isEmpty {
                guard change({ $0.state.effort = effort }) else { return tryAgainLater() }
                for item in events where item.date.timeIntervalSinceNow > -3 {
                    if item.event == .go { alerts.go(isMuted: isMuted) } else { tell("Change sides", at: item.date) }
                }
            }
            if let end = effort.end, end <= now { guard finishEffort(at: end) else { return tryAgainLater() } }
        }
        if let rest = workout.state.rest, rest.isOver(at: now) {
            let isSame = !changesActivity(after: rest.setId)
            let end = rest.end ?? now
            guard change({ if let rested = $0.endRest(at: now) { try save(rested, in: $0) } }) else { return tryAgainLater() }
            restsEnded += 1
            tell("Rest is over", at: end)
            startsNextRound(after: end, isSame: isSame)
        }
        guard lookIfForgotten() else { return tryAgainLater() }
        schedule()
    }

    // MARK: A workout nobody touches

    /// The app has this workout now, so it may ask, or end it.
    func opened() {
        isOpen = true
        catchUp()
    }

    /// Returns false if the end could not be saved.
    private func lookIfForgotten(at now: Date = .now) -> Bool {
        guard isOpen, !isClosed else { return true }
        switch workout.quiet(at: now) {
        case .active: asksIfDone = false
        case .ask:
            // The finish screen already asks.
            guard !asksIfDone, !showsFinish, let date = workout.askDate else { return true }
            asksIfDone = true
            tell("Still training?", at: date)
        case .forgotten: return endForgotten()
        }
        return true
    }

    func answer(_ answer: QuietAnswer) {
        guard !isClosed else { return }
        switch answer {
        case .keep: change { _ in } // any change counts as an answer
        case .mute: change { $0.muteQuestion() }
        case .end:
            asksIfDone = false
            endsAt = workout.lastDone?.completedAt
            showsFinish = true
        }
    }

    /// Ends the workout at its last set. One without sets is paused instead, so
    /// nothing is thrown away.
    @discardableResult
    func endForgotten() -> Bool {
        guard let end = workout.lastDone?.completedAt else {
            asksIfDone = false
            return change(savesSession: true) { $0.pauseForgotten() }
        }
        do {
            let session = workout.finished(at: end, rpe: nil, notes: workout.session.notes)
            try store.save(session)
            app.didForget(session.name, endedAt: end)
            app.didFinish(session)
            close()
            return true
        } catch {
            self.error = error.localizedDescription
            return false
        }
    }

    #if DEBUG
    /// Demo data: the first set was done a while ago, and nothing since.
    func pretendQuiet(for seconds: TimeInterval) {
        let then = Date.now - seconds
        workout.shiftClocks(by: -seconds - 600)
        if let first = workout.state.currentSetId { toggleDone(first, at: then) }
        change { $0.state.rest = nil }
        workout.state.lastTouch = then
        catchUp()
    }
    #endif

    /// Goes straight into the next sprint, if the user asked for that. Never into
    /// another activity, and never one that should have started while FLEX was asleep.
    private func startsNextRound(after end: Date, isSame: Bool) {
        #if os(watchOS)
        guard isSame, UserDefaults.standard.bool(forKey: AlertSetting.autoStart), end.timeIntervalSinceNow > -3, !isPaused,
              let id = workout.state.currentSetId, face(ofSet: id) != .lifting,
              let block = workout.exercise(ofSet: id).flatMap({ workout.block(of: $0.id) }), !block.type.isInterval else { return }
        startEffort(at: end, countIn: 0)
        #endif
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
        if let effort = workout.state.effort, let end = effort.end {
            waiting.append(TimerAlert(date: end, title: "Time is up", body: workout.exercise(ofSet: effort.setId)?.name ?? session.name))
        }
        if isOpen, let ask = workout.askDate, ask > .now {
            let next = workout.lastDone == nil ? "pauses it" : "ends it at your last set"
            waiting.append(TimerAlert(date: ask, title: "Still training?", body: "\(session.name). Without an answer, FLEX \(next) in 15 minutes.", isQuestion: true))
        }
        alerts.schedule(waiting, isMuted: isMuted)
    }

    /// Wakes up when the rest, sprint or interval ends, with beeps just before. Hidden,
    /// it is quiet and a second late, so iOS has given its own alert by then.
    private func waitForNext() {
        let quiet = isOpen ? workout.nextQuietCheck(after: .now) : nil
        let change = [
            workout.state.run?.upcoming().first?.date, workout.state.rest?.end, workout.state.effort?.upcoming(after: .now).first,
        ].compactMap(\.self).min()
        guard let end = [change, quiet].compactMap(\.self).min() else { return }
        let warns = end == change && !runsHidden && UserDefaults.standard.bool(forKey: AlertSetting.warning)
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

    /// The Finish button. A workout that has only just started is probably a mistake.
    func askToFinish() {
        guard !isClosed else { return }
        #if os(watchOS)
        // Nothing to save, however long it took. Say so, and let the user go on.
        if workout.progress.done == 0 {
            asksAboutEmpty = true
            return
        }
        #endif
        let now = Date.now
        switch workout.short(at: now) {
        case .drop: discard()
        case .ask: shortQuestion = workout.shortText(at: now)
        case nil: showsFinish = true
        }
    }

    func finish(rpe: Double?, notes: String) {
        do {
            let session = workout.finished(at: endsAt ?? .now, rpe: rpe, notes: notes)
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
