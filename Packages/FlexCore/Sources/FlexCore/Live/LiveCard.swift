import Foundation

/// What the Lock Screen shows of a running workout (S5). iOS draws it while FLEX
/// sleeps, so it holds dates, never seconds, and already knows what comes after
/// the timer.
public struct LiveCard: Codable, Hashable, Sendable {
    /// A clock that iOS can run by itself.
    public struct Clock: Codable, Hashable, Sendable {
        /// "Rest", "Burpees" or "Warm-up"
        public var title: String
        public var isWork: Bool
        /// Moves later by each pause, so `now - start` is the time that ran.
        public var start: Date
        /// Nil counts up.
        public var end: Date?
        /// Set while it stands still.
        public var pausedAt: Date?

        /// Where a clock without an end stops, because iOS runs it on without FLEX.
        public var stops: Date { start + Double(isWork ? EffortTimer.longest : RestTimer.longestCount) }

        /// Seconds to show while paused: what is left, or what has passed.
        public var pausedSeconds: Int? {
            guard let pausedAt else { return nil }
            return end.map { max(0, Int($0.timeIntervalSince(pausedAt).rounded(.up))) } ?? max(0, Int(pausedAt.timeIntervalSince(start)))
        }
    }

    /// The next set to do.
    public struct NextSet: Codable, Hashable, Sendable {
        public var id: UUID
        public var exercise: String
        /// "Set 2 of 4"
        public var place: String
        /// "185 lb", or nil without a weight
        public var weight: String?
        /// "8 reps"
        public var amount: String
        /// The weight on a ruler. Nil for bodyweight, and for plates.
        public var dial: WeightWindow?
        /// The sets of this exercise, or its warm-ups during a warm-up: whether each is done.
        public var steps: [Bool]?
        /// Which of them this is.
        public var step: Int?

        public init(id: UUID, exercise: String, place: String, weight: String?, amount: String, dial: WeightWindow? = nil, steps: [Bool]? = nil, step: Int? = nil) {
            self.id = id
            self.exercise = exercise
            self.place = place
            self.weight = weight
            self.amount = amount
            self.dial = dial
            self.steps = steps
            self.step = step
        }
    }

    /// Splits "8 reps" into the large number and its small unit.
    public static func parts(_ text: String) -> (number: String, unit: String) {
        guard let space = text.firstIndex(of: " ") else { return (text, "") }
        return (String(text[..<space]), String(text[text.index(after: space)...]))
    }

    public var workout: Clock
    /// The rest or interval under way.
    public var timer: Clock?
    /// Lets Skip tell an old rest from a new one.
    public var restSetId: UUID?
    /// "Set 2", the set before this rest. Nil once its check is taken away.
    public var logged: String?
    /// The name of the next exercise, when the rest leads to another one.
    public var nextExercise: String?
    public var next: NextSet?
    /// "Round 2 of 3" in an interval block.
    public var round: String?
    /// What follows the interval: "Mountain Climbers"
    public var after: String?
    public var done: Int
    public var planned: Int
    public var canSkipExercise: Bool

    /// Whether the user can log a set now. An interval block logs by itself.
    public var canLog: Bool { next != nil && round == nil && !isPaused }
    public var isPaused: Bool { workout.pausedAt != nil }

    /// When this stops being true. iOS then draws it once more, as out of date.
    public var changesAt: Date? { timer?.pausedAt == nil ? timer?.end : nil }

    public init(_ live: LiveWorkout, next: NextSet?, logged: String? = nil, name: (RunPhase) -> String) {
        let session = live.session
        let paused = session.pauses.compactMap { pause in pause.end?.timeIntervalSince(pause.start) }.reduce(0, +)
        let pausedNow = session.pauses.last.flatMap { $0.end == nil ? $0.start : nil }
        workout = Clock(title: session.name, isWork: true, start: session.start + paused, pausedAt: pausedNow)
        (done, planned) = live.progress
        self.next = next
        canSkipExercise = false
        if let run = live.state.run, let phase = run.current {
            timer = Clock(
                title: name(phase), isWork: phase.kind == .work, start: run.phaseStart,
                end: phase.seconds.map { run.phaseStart + Double($0) }, pausedAt: run.pausedAt
            )
            round = run.round.map { "Round \($0) of \(run.rounds)" } ?? run.type.title
            after = run.index + 1 < run.phases.count ? name(run.phases[run.index + 1]) : "Block done"
        } else {
            if let rest = live.state.rest {
                timer = Clock(
                    title: "Rest", isWork: false, start: rest.start,
                    end: rest.seconds.map { rest.start + Double($0) }, pausedAt: rest.pausedAt
                )
                restSetId = rest.setId
                if live.isDone(rest.setId) { self.logged = logged }
                if let next, live.exercise(ofSet: rest.setId)?.id != live.exercise(ofSet: next.id)?.id { nextExercise = next.exercise }
            }
            canSkipExercise = live.nextExercise != nil
        }
    }
}

extension LiveWorkout {
    /// The next exercise with a set to do, after the current one. Nil when the
    /// current one is all that is left.
    public var nextExercise: SessionExercise? {
        guard let current = state.currentSetId.flatMap(exercise(ofSet:)), let place = exercises.firstIndex(where: { $0.id == current.id }) else { return nil }
        let others = exercises[(place + 1)...] + exercises[..<place]
        return others.first { exercise in exercise.targets.contains { !isDone($0.id) } }
    }
}

/// What a button on the Lock Screen asks for. Each names what the user saw, so
/// a second tap, or one on an old card, does nothing.
public enum LiveCommand: Equatable, Sendable {
    case log(setId: UUID)
    case skipRest(setId: UUID)
    case nextExercise(from: UUID)
    /// The weight, by marks of the ruler.
    case turn(setId: UUID, by: Int)
    /// Reps, or the seconds, meters or calories of a set without them.
    case addAmount(setId: UUID, steps: Int)
    case addRest(setId: UUID, seconds: Int)

    public func applies(to live: LiveWorkout) -> Bool {
        switch self {
        case .log(let id): live.state.currentSetId == id && !live.isDone(id) && live.state.run == nil
        case .skipRest(let id): live.state.rest?.setId == id
        case .turn(let id, _), .addAmount(let id, _): live.state.currentSetId == id && !live.isDone(id) && live.state.run == nil
        case .addRest(let id, _): live.state.rest?.setId == id && live.state.rest?.seconds != nil
        case .nextExercise(let id): live.state.currentSetId == id && live.nextExercise != nil
        }
    }
}
