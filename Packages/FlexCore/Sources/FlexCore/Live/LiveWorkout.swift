import Foundation

/// What the user has entered for one set. It becomes a log when they tap Done.
public struct SetEntry: Codable, Hashable, Sendable {
    public var type: SetType
    public var load: Load?
    /// Reps, or the left side's reps when `rightReps` is set.
    public var reps: Int?
    public var rightReps: Int?
    /// Whole seconds. A new number clears `tenths`, which belonged to the old one.
    public var seconds: Int? { didSet { tenths = nil } }
    public var tenths: Int?
    public var meters: Double?
    public var calories: Int?
    public var watts: Int?
    public var rpe: Double?
    public var note: String

    public init(
        type: SetType = .working, load: Load? = nil, reps: Int? = nil, rightReps: Int? = nil,
        seconds: Int? = nil, tenths: Int? = nil, meters: Double? = nil, calories: Int? = nil, watts: Int? = nil,
        rpe: Double? = nil, note: String = ""
    ) {
        self.type = type
        self.load = load
        self.reps = reps
        self.rightReps = rightReps
        self.seconds = seconds
        self.tenths = tenths
        self.meters = meters
        self.calories = calories
        self.watts = watts
        self.rpe = rpe
        self.note = note
    }

    public init(_ log: SetLog) {
        self.init(
            type: log.type, load: log.load, reps: log.leftReps ?? log.reps,
            rightReps: log.leftReps.map { (log.reps ?? 0) - $0 }, seconds: log.seconds, tenths: log.tenths,
            meters: log.meters, calories: log.calories, watts: log.watts,
            rpe: log.rpe, note: log.note
        )
    }

    /// Nothing to save: no reps, time, distance or calories.
    public var isEmpty: Bool {
        (reps ?? 0) + (rightReps ?? 0) <= 0 && (seconds ?? 0) <= 0 && (meters ?? 0) <= 0 && (calories ?? 0) <= 0
    }

    func log(id: UUID, at date: Date, replacing old: SetLog?) -> SetLog {
        SetLog(
            id: id, type: type, load: load, reps: reps.map { $0 + (rightReps ?? 0) },
            leftReps: rightReps == nil ? nil : reps, seconds: seconds, tenths: tenths,
            meters: meters, calories: calories, watts: watts, rpe: rpe,
            restSeconds: old?.restSeconds, completedAt: old?.completedAt ?? date, note: note, revision: (old?.revision ?? 0) + 1
        )
    }
}

/// What a running workout needs besides its session, so it opens as it was
/// after a force-quit.
public struct LiveState: Codable, Equatable, Sendable {
    public let sessionId: UUID
    /// Typed but not done yet.
    public var entries: [UUID: SetEntry] = [:]
    public var setups: [UUID: LoadSetup] = [:]
    /// The set the user is on.
    public var currentSetId: UUID?
    public var rest: RestTimer?
    public var run: IntervalRun?
    /// One sprint, bike effort or stretch on its own clock.
    public var effort: EffortTimer?
    /// The phone's clock when this was last saved. An earlier time now means that
    /// the clock was set back.
    public var lastTick: Date?
    /// The last thing the user did. Nil in workouts from before 0.17.
    public var lastTouch: Date?
    /// No "Still training?" for the rest of this workout.
    public var isQuestionMuted: Bool?

    public init(sessionId: UUID) {
        self.sessionId = sessionId
    }
}

/// A change from the same set last time (S14).
public enum SetChange: Equatable, Sendable {
    case weight(Weight), reps(Int), seconds(Int), same

    /// "+10 lb", "−2 reps" or "Same as last time"
    public var text: String {
        func signed(_ value: String, _ isUp: Bool) -> String { (isUp ? "+" : "−") + value }
        switch self {
        case .weight(let change):
            let size = Weight(hundredths: abs(change.hundredths), unit: change.unit)
            return signed("\(size.text) \(size.unit.rawValue)", change.hundredths > 0)
        case .reps(let change): return signed("\(abs(change)) \(abs(change) == 1 ? "rep" : "reps")", change > 0)
        case .seconds(let change): return signed("\(abs(change)) s", change > 0)
        case .same: return "Same as last time"
        }
    }

    public var isUp: Bool {
        switch self {
        case .weight(let change): change.hundredths > 0
        case .reps(let change), .seconds(let change): change > 0
        case .same: false
        }
    }
}

/// A workout in progress. The app saves what each change returns to the
/// database first, then applies it here, so a set never looks done before it is.
public struct LiveWorkout: Equatable, Sendable {
    public private(set) var session: Session
    public var state: LiveState
    /// What the user did last time, for each exercise of the session.
    public var lastTimes: [UUID: LastPerformance]
    /// The same workout last time.
    public var lastSession: Session?

    /// By exercise. Empty where the whole history is not known, such as on the Watch.
    public var records: [UUID: LiftRecords] = [:]
    /// The fastest times before today.
    public var bests: [BestEffort] = []

    public init(_ session: Session, state: LiveState? = nil, lastTimes: [UUID: LastPerformance] = [:], lastSession: Session? = nil) {
        self.session = session
        self.state = state?.sessionId == session.id ? state! : LiveState(sessionId: session.id)
        self.lastTimes = lastTimes
        self.lastSession = lastSession
        dropLostClocks()
        if self.state.currentSetId == nil { self.state.currentSetId = order.first { !isDone($0) } }
    }

    /// A clock whose set or block is gone could never be ended.
    private mutating func dropLostClocks() {
        func isLost(_ id: UUID?) -> Bool { id.map { exercise(ofSet: $0) == nil } ?? false }
        if isLost(state.rest?.setId) { state.rest = nil }
        if isLost(state.effort?.setId) { state.effort = nil }
        if let run = state.run, !session.blocks.contains(where: { $0.id == run.blockId }) { state.run = nil }
        if isLost(state.currentSetId) { state.currentSetId = order.first { !isDone($0) } }
    }

    // MARK: Finding things

    public var exercises: [SessionExercise] { session.blocks.flatMap(\.exercises) }

    public func block(of exerciseId: UUID) -> SessionBlock? {
        session.blocks.first { $0.exercises.contains { $0.id == exerciseId } }
    }

    public func exercise(ofSet id: UUID) -> SessionExercise? {
        exercises.first { $0.targets.contains { $0.id == id } }
    }

    public func log(_ setId: UUID) -> SetLog? {
        exercise(ofSet: setId)?.sets.first { $0.id == setId }
    }

    public func isDone(_ setId: UUID) -> Bool { log(setId) != nil }

    /// Every planned set in the order to do them. Supersets and their kind take
    /// one set of each exercise in turn.
    public var order: [UUID] { session.blocks.flatMap(Self.order) }

    private static func order(of block: SessionBlock) -> [UUID] {
        guard block.type.usesRounds, block.options.order == .rotating else { return block.exercises.flatMap { $0.targets.map(\.id) } }
        let most = block.exercises.map(\.targets.count).max() ?? 0
        return (0..<most).flatMap { round in
            block.exercises.compactMap { $0.targets.indices.contains(round) ? $0.targets[round].id : nil }
        }
    }

    /// The next set to do after one, or the first one that was left out.
    public func next(after setId: UUID) -> UUID? {
        let order = order
        let place = order.firstIndex(of: setId).map { $0 + 1 } ?? 0
        return order[place...].first { !isDone($0) } ?? order.first { !isDone($0) }
    }

    /// Finished and planned sets.
    public var progress: (done: Int, planned: Int) {
        let order = order
        return (order.count(where: isDone), order.count)
    }

    /// Every planned set is done. The user can still add more.
    public var isComplete: Bool {
        let progress = progress
        return progress.planned > 0 && progress.done == progress.planned
    }

    /// Weight × reps of every set but warm-ups.
    public func volume(in unit: WeightUnit) -> Double {
        let kilograms = session.workingSets.reduce(0) { $0 + $1.volume }
        return unit == .kg ? kilograms : kilograms / Weight(hundredths: 100, unit: .lb).kilograms
    }

    // MARK: Entering a set

    /// `bar` is the one set for the exercise. It wins over the bar used last time.
    public func setup(_ exercise: SessionExercise, kind: EquipmentKind, unit: WeightUnit, bar: ExerciseBar? = nil) -> LoadSetup {
        if let setup = state.setups[exercise.id] { return setup }
        let planned = exercise.targets.lazy.compactMap(\.load).first?.unit
        var setup = LoadSetup(
            kind: kind, unit: planned ?? unit, base: exercise.equipmentBaseWeight,
            last: lastTimes[exercise.id]?.exercise.sets.last?.load
        )
        if let planned { setup.unit = planned }
        if kind == .barbell, let bar { setup.bar = bar.weight(in: setup.unit).converted(to: setup.unit) }
        return setup
    }

    /// What the row shows: the log, what the user typed, or the best guess.
    /// The plan comes first. If the user changed the last set's weight, that
    /// weight carries on. Then comes last time.
    public func entry(for setId: UUID, setup: LoadSetup) -> SetEntry {
        if let log = log(setId) { return SetEntry(log) }
        if let typed = state.entries[setId] { return typed }
        guard let exercise = exercise(ofSet: setId), let index = exercise.targets.firstIndex(where: { $0.id == setId })
        else { return SetEntry() }
        let target = exercise.targets[index]
        let lastSets = lastTimes[exercise.id]?.exercise.sets.filter { ($0.type == .warmUp) == (target.type == .warmUp) } ?? []
        let sameKind = exercise.targets.prefix(index).count { ($0.type == .warmUp) == (target.type == .warmUp) }
        let last = lastSets.indices.contains(sameKind) ? lastSets[sameKind] : lastSets.last

        let before = exercise.targets.prefix(index).last { isDone($0.id) && $0.type == target.type }
        let done = before.flatMap { log($0.id) }
        // Bands and sides follow the last set, whatever the plan says about weight.
        let planned = target.load.map { setup.load(selected: $0).keepingBands(of: done == nil ? last?.load : done?.load) }
        var load = planned ?? last?.load.map(setup.load(again:))
        if let before, let lifted = done?.load {
            let wasChanged = before.load.map { $0 != lifted.selected } ?? true
            if planned == nil || (wasChanged && before.load == target.load) { load = setup.load(again: lifted) }
        }
        // What was just lifted is there for sure. A plan or last time may be from another gym.
        if done == nil { load = setup.fitting(load) }
        let isPerSide = (done ?? last)?.leftReps != nil
        let reps = target.reps ?? (target.measure == .reps ? last?.leftReps ?? last?.reps ?? 8 : nil)
        return SetEntry(
            type: target.type, load: load, reps: reps, rightReps: isPerSide ? reps : nil,
            seconds: target.seconds, meters: target.meters, calories: target.calories
        )
    }

    /// The finished set to save, or nil when there is nothing in it.
    public func finished(_ setId: UUID, entry: SetEntry, at date: Date) -> SetLog? {
        guard !entry.isEmpty, exercise(ofSet: setId) != nil else { return nil }
        return entry.log(id: setId, at: date, replacing: log(setId))
    }

    /// Shows a saved set as done.
    public mutating func apply(_ log: SetLog) {
        edit(set: log.id) { exercise in
            if let index = exercise.sets.firstIndex(where: { $0.id == log.id }) { exercise.sets[index] = log } else { exercise.sets.append(log) }
        }
        state.entries[log.id] = nil
    }

    /// Takes a set back to not done, and keeps its numbers.
    public mutating func undo(_ setId: UUID) {
        guard let log = log(setId) else { return }
        state.entries[setId] = SetEntry(log)
        edit(set: setId) { $0.sets.removeAll { $0.id == setId } }
        state.currentSetId = setId
        if state.rest?.setId == setId { state.rest = nil }
        state.effort = nil
    }

    // MARK: Rest

    public enum RestPlan: Equatable, Sendable {
        case none, countsUp
        case seconds(Int)
    }

    /// The rest due after a set. Supersets and their kind rest once a round, and
    /// nothing follows the last set. Before another block comes the block's break.
    public func rest(after setId: UUID) -> RestPlan {
        guard let next = next(after: setId), let exercise = exercise(ofSet: setId), let block = block(of: exercise.id) else { return .none }
        if block.type.usesRounds, let round = exercise.targets.firstIndex(where: { $0.id == setId }) {
            let stillToDo = block.exercises.contains {
                $0.targets.indices.contains(round) && !isDone($0.targets[round].id) && $0.targets[round].id != setId
            }
            if stillToDo { return .none }
        }
        if blockId(next) != block.id { return pause(after: block) }
        let own = exercise.targets.first { $0.id == setId }?.restSeconds
        guard let seconds = own ?? block.restSeconds else { return .countsUp }
        return seconds > 0 ? .seconds(seconds) : .none
    }

    /// Counts up, unless the user set a limit. The usual two minutes are only for
    /// guessing how long a workout takes.
    private func pause(after block: SessionBlock) -> RestPlan {
        guard let seconds = block.breakSeconds else { return .countsUp }
        return seconds > 0 ? .seconds(seconds) : .none
    }

    /// Never next to an interval, which has its own clock. In a paused workout the
    /// rest waits too.
    private mutating func startRest(_ plan: RestPlan, after setId: UUID, isBreak: Bool, at now: Date) {
        defer { if isPaused { state.rest?.pause(at: now) } }
        switch state.run == nil ? plan : .none {
        case .none: state.rest = nil
        case .countsUp: state.rest = RestTimer(after: setId, seconds: nil, isBreak: isBreak, at: now)
        case .seconds(let seconds): state.rest = RestTimer(after: setId, seconds: seconds, isBreak: isBreak, at: now)
        }
    }

    /// After the last phase of a circuit or interval block: the next open set, and
    /// the break before it. Nothing to break from when every round was skipped.
    public mutating func moveOn(fromBlock id: UUID, at now: Date) {
        state.currentSetId = order.first { !isDone($0) }
        guard state.currentSetId != nil, let block = session.blocks.first(where: { $0.id == id }),
              let last = block.exercises.flatMap(\.sets).max(by: { $0.completedAt < $1.completedAt }) else { return }
        startRest(pause(after: block), after: last.id, isBreak: true, at: now)
    }

    /// Ends the rest. Returns the set it followed, with the rest that was taken.
    /// When the user goes on without ending it, and finishes the next set, that
    /// set's time comes off. For a set by reps it is a guess. Sets ticked one after
    /// the other were done earlier, so their rest is not known and nothing is saved.
    public mutating func endRest(at now: Date, byFinishing next: UUID? = nil) -> SetLog? {
        guard let rest = state.rest else { return nil }
        state.rest = nil
        guard var log = log(rest.setId) else { return nil }
        let taken = Int(rest.elapsed(at: now).rounded()) - (next.flatMap(target)?.duration.seconds ?? 0)
        guard taken >= 0 else { return nil }
        log.restSeconds = min(taken, rest.seconds ?? .max)
        log.revision += 1
        apply(log)
        return log
    }

    /// Moves on after a finished set: the next set, and the rest before it.
    public mutating func moveOn(from setId: UUID, at now: Date) {
        state.effort = nil
        state.currentSetId = next(after: setId)
        startRest(rest(after: setId), after: setId, isBreak: blockId(setId) != blockId(state.currentSetId), at: now)
    }

    /// Starts an interval block, unless one runs. Only one clock runs at a time.
    /// A block with nothing in it would have a clock that never ends.
    /// Returns the rest it ended, to save.
    public mutating func startRun(_ run: IntervalRun, at now: Date) -> SetLog? {
        guard state.run == nil, !run.isFinished else { return nil }
        let rested = endRest(at: now)
        state.effort = nil
        state.run = run
        return rested
    }

    /// The exercise that follows the running rest.
    public var upNext: SessionExercise? {
        guard let rest = state.rest else { return nil }
        // The user can look at a set that is done.
        let set = state.currentSetId.flatMap { isDone($0) ? nil : $0 } ?? next(after: rest.setId)
        return set.flatMap(exercise(ofSet:))
    }

    private func blockId(_ setId: UUID?) -> UUID? { setId.flatMap(exercise(ofSet:)).flatMap { block(of: $0.id)?.id } }

    /// Changes the running rest, and every other rest of its block today. During a
    /// break, only the break changes. Nil counts up.
    public mutating func setRest(_ seconds: Int?, at now: Date) {
        guard let rest = state.rest, let id = exercise(ofSet: rest.setId).flatMap({ block(of: $0.id)?.id }),
              let index = session.blocks.firstIndex(where: { $0.id == id }) else { return }
        state.rest?.limit(to: seconds, at: now)
        if rest.isBreak == true {
            session.blocks[index].breakSeconds = seconds
            return
        }
        session.blocks[index].restSeconds = seconds
        for exercise in session.blocks[index].exercises.indices {
            for target in session.blocks[index].exercises[exercise].targets.indices {
                session.blocks[index].exercises[exercise].targets[target].restSeconds = nil
            }
        }
    }

    // MARK: Changing the plan for today

    /// Adds a set after another one, with the same numbers (S34).
    @discardableResult
    public mutating func copy(_ setId: UUID, entry: SetEntry) -> UUID? {
        let new = UUID()
        var isAdded = false
        edit(set: setId) { exercise in
            guard let index = exercise.targets.firstIndex(where: { $0.id == setId }) else { return }
            var target = exercise.targets[index]
            target.id = new
            exercise.targets.insert(target, at: index + 1)
            isAdded = true
        }
        guard isAdded else { return nil }
        var copied = entry
        copied.rpe = nil
        copied.note = ""
        state.entries[new] = copied
        if state.currentSetId == nil { state.currentSetId = new }
        return new
    }

    /// Adds a set at the end of an exercise.
    public mutating func addSet(to exerciseId: UUID) {
        guard let last = exercises.first(where: { $0.id == exerciseId })?.targets.last else {
            let target = SetTarget(reps: 8)
            edit(exercise: exerciseId) { $0.targets = [target] }
            state.currentSetId = target.id
            return
        }
        let new = UUID()
        edit(exercise: exerciseId) { exercise in
            var target = last
            target.id = new
            exercise.targets.append(target)
        }
        if state.currentSetId == nil { state.currentSetId = new }
    }

    /// A deleted set, so that Undo can put back only that set.
    public struct RemovedSet: Equatable, Sendable {
        public let exerciseId: UUID
        let target: SetTarget
        let place: Int
        let log: SetLog?
        let entry: SetEntry?
    }

    public mutating func restore(_ removed: RemovedSet) {
        edit(exercise: removed.exerciseId) { exercise in
            guard !exercise.targets.contains(where: { $0.id == removed.target.id }) else { return }
            exercise.targets.insert(removed.target, at: min(removed.place, exercise.targets.count))
            if let log = removed.log { exercise.sets.append(log) }
        }
        state.entries[removed.target.id] = removed.entry
        if state.currentSetId == nil, removed.log == nil { state.currentSetId = removed.target.id }
    }

    @discardableResult
    public mutating func delete(_ setId: UUID) -> RemovedSet? {
        guard let exercise = exercise(ofSet: setId), let place = exercise.targets.firstIndex(where: { $0.id == setId }) else { return nil }
        let removed = RemovedSet(
            exerciseId: exercise.id, target: exercise.targets[place], place: place, log: log(setId), entry: state.entries[setId]
        )
        let next = next(after: setId)
        edit(set: setId) { exercise in
            exercise.targets.removeAll { $0.id == setId }
            exercise.sets.removeAll { $0.id == setId }
        }
        state.entries[setId] = nil
        if state.currentSetId == setId { state.currentSetId = next == setId ? nil : next }
        if state.rest?.setId == setId { state.rest = nil }
        if state.effort?.setId == setId { state.effort = nil }
        endRestIfNothingIsLeft()
        return removed
    }

    public mutating func removeExercise(_ id: UUID) {
        let sets = Set(exercises.first { $0.id == id }?.targets.map(\.id) ?? [])
        for index in session.blocks.indices { session.blocks[index].exercises.removeAll { $0.id == id } }
        session.blocks.removeAll(where: \.exercises.isEmpty)
        sets.forEach { state.entries[$0] = nil }
        if let current = state.currentSetId, sets.contains(current) { state.currentSetId = order.first { !isDone($0) } }
        dropLostClocks()
        endRestIfNothingIsLeft()
    }

    /// Without this, a rest that counts up would go on until the workout is finished.
    private mutating func endRestIfNothingIsLeft() {
        if order.allSatisfy(isDone) { state.rest = nil }
    }

    /// Moves a whole block up or down (S32).
    public mutating func moveBlock(of exerciseId: UUID, by change: Int) {
        guard let from = session.blocks.firstIndex(where: { $0.exercises.contains { $0.id == exerciseId } }) else { return }
        let to = from + change
        guard session.blocks.indices.contains(to) else { return }
        session.blocks.swapAt(from, to)
    }

    /// Swaps in another exercise and keeps the sets and reps (S9). Sets already
    /// done stay with the exercise they were done on.
    public mutating func swap(_ exerciseId: UUID, for other: Exercise, machine: Equipment? = nil) {
        guard let place = session.blocks.firstIndex(where: { $0.exercises.contains { $0.id == exerciseId } }),
              let index = session.blocks[place].exercises.firstIndex(where: { $0.id == exerciseId })
        else { return }
        let old = session.blocks[place].exercises[index]
        let doneIds = Set(old.sets.map(\.id))
        let left = old.targets.filter { !doneIds.contains($0.id) }
        var new = SessionExercise(
            exerciseId: other.id, name: other.name, muscles: other.muscles, equipmentId: machine?.id,
            equipmentName: machine?.fullName, equipmentBaseWeight: machine?.baseWeight,
            // Swapping again brings the first exercise back.
            backupExerciseId: old.exerciseId, goal: old.goal,
            targets: left.map { target in
                var target = target
                target.load = nil // a weight for one exercise says nothing about another
                return target
            }
        )
        if doneIds.isEmpty {
            new.note = old.note
            session.blocks[place].exercises[index] = new
        } else {
            if new.targets.isEmpty { new.targets = [SetTarget(reps: 8)] }
            session.blocks[place].exercises[index].targets.removeAll { !doneIds.contains($0.id) }
            session.blocks[place].exercises.insert(new, at: index + 1)
        }
        for target in left { state.entries[target.id] = nil }
        if let effort = state.effort, left.contains(where: { $0.id == effort.setId }) { state.effort = nil }
        state.currentSetId = new.targets.first?.id
    }

    /// Adds an exercise in a block of its own (S47).
    public mutating func add(_ exercise: Exercise, block: Block, machine: Equipment? = nil) {
        var added = Session(
            starting: Workout(name: "", blocks: [block]), exercises: [exercise.id: exercise],
            equipment: machine.map { [$0.id: $0] } ?? [:], at: session.start
        ).blocks
        if let machine, !added.isEmpty, !added[0].exercises.isEmpty { added[0].exercises[0].equipmentId = machine.id }
        session.blocks += added
        if state.currentSetId == nil { state.currentSetId = order.first { !isDone($0) } }
    }

    /// `setup` is how the exercise is loaded now. Weights that are typed but not
    /// done are worked out again with the new machine's own weight.
    public mutating func setMachine(_ machine: Equipment?, for exerciseId: UUID, setup: LoadSetup) {
        edit(exercise: exerciseId) {
            if $0.equipmentId != machine?.id { $0.reason = nil } // it was about the other machine
            $0.equipmentId = machine?.id
            $0.equipmentName = machine?.fullName
            $0.equipmentBaseWeight = machine?.baseWeight
        }
        var setup = setup
        setup.base = setup.kind == .machine ? machine?.baseWeight : nil
        change(setup, of: exerciseId)
    }

    /// Changes how an exercise is loaded, and works out its open sets again.
    public mutating func change(_ setup: LoadSetup, of exerciseId: UUID) {
        state.setups[exerciseId] = setup
        for target in exercises.first(where: { $0.id == exerciseId })?.targets ?? [] {
            if let load = state.entries[target.id]?.load { state.entries[target.id]?.load = setup.load(again: load) }
        }
    }

    public mutating func setNote(_ note: String, for exerciseId: UUID) {
        edit(exercise: exerciseId) { $0.note = note }
    }

    /// Where the user turned out to train. What was logged stays as it is.
    public mutating func setGym(_ gym: Gym?) {
        session.gymId = gym?.id
        session.gymName = gym?.name
    }

    public mutating func setNotes(_ notes: String) { session.notes = notes }

    // MARK: Interval blocks

    /// The logs for phases that have ended. Save them, then `apply` each one.
    public func logs(for ended: [IntervalRun.Ended], entry: (UUID) -> SetEntry) -> [SetLog] {
        ended.filter { $0.isDone && $0.phase.kind == .work }.flatMap { item in
            item.phase.targetIds.compactMap { id in
                guard !isDone(id) else { return nil }
                var entry = entry(id)
                // The clock knows the time for one station, not for a whole EMOM round.
                if item.phase.targetIds.count == 1 { entry.seconds = item.seconds }
                return finished(id, entry: entry, at: item.date)
            }
        }
    }

    /// AMRAP: a new round of sets for every exercise. Returns their ids.
    public mutating func addRound(to blockId: UUID) -> [UUID] {
        guard let index = session.blocks.firstIndex(where: { $0.id == blockId }) else { return [] }
        var ids: [UUID] = []
        for place in session.blocks[index].exercises.indices {
            // The plan's own sets are the first round.
            if let open = session.blocks[index].exercises[place].targets.first(where: { !isDone($0.id) }) {
                ids.append(open.id)
            } else if var target = session.blocks[index].exercises[place].targets.last {
                target.id = UUID()
                session.blocks[index].exercises[place].targets.append(target)
                ids.append(target.id)
            }
        }
        return ids
    }

    /// AMRAP: spreads the reps of an unfinished round over its exercises, in order.
    public static func spread(_ extraReps: Int, over planned: [Int]) -> [Int] {
        var left = max(0, extraReps)
        return planned.enumerated().map { place, reps in
            let done = place == planned.count - 1 ? left : min(left, reps)
            left -= done
            return done
        }
    }

    /// Ends the block before its last phase, and moves on to a set that is not done.
    public mutating func stopRun() {
        state.run = nil
        if let id = state.currentSetId, isDone(id) { state.currentSetId = order.first { !isDone($0) } }
    }

    // MARK: The phone's clock

    /// How far the clock was moved since the last tick, or 0. Dates are UTC, so
    /// travel and daylight saving never count. `passed` is the real time since that
    /// tick. It is nil after a restart, when only a clock set back can be noticed.
    public static func clockChange(from lastTick: Date, to now: Date, passed: TimeInterval?) -> TimeInterval {
        let change = now.timeIntervalSince(lastTick) - (passed ?? 0)
        if passed == nil, change > 0 { return 0 }
        return abs(change) > 2 ? change : 0
    }

    /// Moves every running clock with the phone's, so each shows the same time as before.
    public mutating func shiftClocks(by seconds: TimeInterval) {
        session.start += seconds
        for index in session.pauses.indices {
            session.pauses[index].start += seconds
            session.pauses[index].end? += seconds
        }
        state.lastTouch? += seconds
        state.rest?.shift(by: seconds)
        state.run?.shift(by: seconds)
        state.effort?.shift(by: seconds)
    }

    // MARK: The whole workout

    public var isPaused: Bool { session.pauses.last.map { $0.end == nil } ?? false }

    /// Seconds trained so far, without pauses.
    public func elapsed(at now: Date) -> TimeInterval {
        var copy = session
        copy.end = now
        return copy.activeSeconds ?? 0
    }

    /// Pauses the clock, the rest, the interval and the sprint together.
    public mutating func pause(at now: Date) {
        guard !isPaused else { return }
        session.pauses.append(Pause(start: now))
        state.rest?.pause(at: now)
        state.run?.pause(at: now)
        state.effort?.pause(at: now)
    }

    public mutating func resume(at now: Date) {
        guard isPaused else { return }
        let start = session.pauses[session.pauses.count - 1].start
        session.pauses[session.pauses.count - 1].end = now
        // A rest the user had paused before that stays paused.
        if let pausedAt = state.rest?.pausedAt, pausedAt >= start { state.rest?.resume(at: now) }
        state.run?.resume(at: now)
        state.effort?.resume(at: now)
    }

    /// The finished session. Sets are put in the plan's order, so the next
    /// workout compares the right ones.
    public func finished(at now: Date, rpe: Double?, notes: String) -> Session {
        var done = session
        if isPaused { done.pauses[done.pauses.count - 1].end = now }
        // It may end at the last set, before a later pause.
        done.pauses.removeAll { $0.start >= now }
        if let end = done.pauses.last?.end, end > now { done.pauses[done.pauses.count - 1].end = now }
        done.end = now
        done.rpe = rpe
        done.notes = notes
        done.revision += 1
        for block in done.blocks.indices {
            for exercise in done.blocks[block].exercises.indices {
                let places = Dictionary(uniqueKeysWithValues: done.blocks[block].exercises[exercise].targets.enumerated().map { ($1.id, $0) })
                done.blocks[block].exercises[exercise].sets.sort { places[$0.id] ?? .max < places[$1.id] ?? .max }
            }
        }
        return done
    }

    // MARK: Compared with last time (S14)

    /// Today's medals of one exercise, by set (C2). An exercise done twice counts as one.
    public func medals(of exercise: SessionExercise) -> [UUID: [Medal]] {
        guard let id = exercise.exerciseId, let best = records[id] else { return [:] }
        return best.medals(for: exercises.filter { $0.exerciseId == id }.flatMap(\.sets))
    }

    /// Every medal of this workout, with the exercise's name, in order.
    public var allMedals: [(name: String, medals: [Medal])] {
        var seen: Set<UUID> = []
        return exercises.compactMap { exercise in
            guard let id = exercise.exerciseId, seen.insert(id).inserted else { return nil }
            let won = Set(medals(of: exercise).values.joined())
            return won.isEmpty ? nil : (exercise.name, Medal.allCases.filter(won.contains))
        }
    }

    public func change(of setId: UUID) -> SetChange? {
        guard let exercise = exercise(ofSet: setId), let now = log(setId), now.type != .warmUp else { return nil }
        let working = exercise.targets.map(\.id).compactMap(log).filter { $0.type != .warmUp }
        let same = exercises.filter { $0.exerciseId == exercise.exerciseId }.firstIndex { $0.id == exercise.id } ?? 0
        let earlier = lastSession?.blocks.flatMap(\.exercises).filter { $0.exerciseId != nil && $0.exerciseId == exercise.exerciseId } ?? []
        guard earlier.indices.contains(same), let place = working.firstIndex(where: { $0.id == setId }) else { return nil }
        let past = earlier[same].sets.filter { $0.type != .warmUp }
        guard past.indices.contains(place) else { return nil }
        let then = past[place]
        if let a = now.load?.selected, let b = then.load?.selected.converted(to: a.unit), a.hundredths != b.hundredths {
            return .weight(Weight(hundredths: a.hundredths - b.hundredths, unit: a.unit))
        }
        if let a = now.reps, let b = then.reps { return a == b ? .same : .reps(a - b) }
        if let a = now.seconds, let b = then.seconds { return a == b ? .same : .seconds(a - b) }
        return nil
    }

    // MARK: Helpers

    private mutating func edit(exercise id: UUID, _ change: (inout SessionExercise) -> Void) {
        for block in session.blocks.indices {
            if let index = session.blocks[block].exercises.firstIndex(where: { $0.id == id }) {
                change(&session.blocks[block].exercises[index])
                return
            }
        }
    }

    mutating func edit(set id: UUID, _ change: (inout SessionExercise) -> Void) {
        if let exercise = exercise(ofSet: id) { edit(exercise: exercise.id, change) }
    }
}

/// What START offers (N2).
public enum NextUp: Equatable, Sendable {
    case workout(UUID)
    /// Nothing to train today. The next workout is on `weekday`.
    case rest(isActive: Bool, next: UUID?, weekday: Int?)
}

extension Routine {
    /// `weekday` is today, 1 for Sunday. `isDone` tells whether today's workout is finished.
    public func nextUp(on weekday: Int, isDone: Bool = false) -> NextUp {
        if isRotation { return nextInRotation(after: []).map(NextUp.workout) ?? .rest(isActive: false, next: nil, weekday: nil) }
        let today = days.filter { $0.weekday == weekday }
        if !isDone, let workout = today.lazy.compactMap(\.workoutId).first { return .workout(workout) }
        for step in 1...7 {
            let day = (weekday - 1 + step) % 7 + 1
            if let id = days.first(where: { $0.weekday == day && $0.workoutId != nil })?.workoutId {
                return .rest(isActive: !today.isEmpty && !isDone, next: id, weekday: day)
            }
        }
        return .rest(isActive: !today.isEmpty, next: nil, weekday: nil)
    }
}
