import Foundation

/// One sprint, bike effort or stretch, with a count-in before it. Like the rest
/// it holds dates, so it is right after a force-quit or with the wrist down. With
/// no length it counts up until the user taps Done.
public struct EffortTimer: Codable, Equatable, Sendable {
    /// What happened on the way. Each one is told once.
    public enum Event: Equatable, Sendable { case go, changeSides }

    public let setId: UUID
    /// When the clock starts, after the count-in. Moves later by the length of each pause.
    public private(set) var start: Date
    /// For one side.
    public let seconds: Int?
    public let sides: Int
    public private(set) var pausedAt: Date?
    private var hasStarted = false
    private var hasChangedSides = false

    public static let countIn = 3
    /// A clock without a length stops here, for a sprint that was never stopped.
    public static let longest = 21_600

    public init(for setId: UUID, seconds: Int?, sides: Int = 1, at now: Date, countIn: Int = EffortTimer.countIn) {
        self.setId = setId
        self.seconds = seconds.map { max($0, 1) }
        self.sides = seconds == nil ? 1 : min(max(sides, 1), 2)
        start = now.addingTimeInterval(Double(countIn))
    }

    public var isPaused: Bool { pausedAt != nil }

    /// Seconds until the clock starts. Nil once it runs.
    public func untilStart(at now: Date) -> TimeInterval? {
        let left = start.timeIntervalSince(pausedAt ?? now)
        return left > 0 ? left : nil
    }

    public func elapsed(at now: Date) -> TimeInterval {
        let passed = max(0, (pausedAt ?? now).timeIntervalSince(start))
        return seconds == nil ? min(passed, Double(Self.longest)) : passed
    }

    /// 0 for the left or only side, then 1.
    public func side(at now: Date) -> Int {
        guard let seconds, sides == 2 else { return 0 }
        return elapsed(at: now) < Double(seconds) ? 0 : 1
    }

    /// Seconds left on this side. Nil when counting up.
    public func remaining(at now: Date) -> TimeInterval? {
        seconds.map { max(0, Double($0 * (side(at: now) + 1)) - elapsed(at: now)) }
    }

    /// When a timed one is over. Nil while paused or counting up.
    public var end: Date? {
        isPaused ? nil : seconds.map { start.addingTimeInterval(Double($0 * sides)) }
    }

    /// Every change still to come: the start, the other side and the end.
    public func upcoming(after now: Date) -> [Date] {
        guard !isPaused else { return [] }
        let middle = sides == 2 ? seconds.map { start.addingTimeInterval(Double($0)) } : nil
        return [start, middle, end].compactMap(\.self).filter { $0 > now }
    }

    /// What has happened since the last call.
    public mutating func events(at now: Date) -> [(event: Event, date: Date)] {
        var events: [(Event, Date)] = []
        guard untilStart(at: now) == nil else { return [] }
        if !hasStarted {
            hasStarted = true
            events.append((.go, start))
        }
        if !hasChangedSides, side(at: now) == 1 {
            hasChangedSides = true
            events.append((.changeSides, start.addingTimeInterval(Double(seconds ?? 0))))
        }
        return events
    }

    public mutating func pause(at now: Date) {
        if pausedAt == nil { pausedAt = now }
    }

    public mutating func resume(at now: Date) {
        guard let pausedAt else { return }
        start.addTimeInterval(max(0, now.timeIntervalSince(pausedAt)))
        self.pausedAt = nil
    }

    mutating func shift(by seconds: TimeInterval) {
        start += seconds
        pausedAt? += seconds
    }
}

/// The fastest time for one exercise over a distance, or for a number of calories.
public struct BestEffort: Codable, Hashable, Sendable {
    public var exerciseId: UUID
    public var meters: Double?
    public var calories: Int?
    /// The time, in tenths of a second.
    public var tenths: Int

    public init(exerciseId: UUID, meters: Double? = nil, calories: Int? = nil, tenths: Int) {
        self.exerciseId = exerciseId
        self.meters = meters
        self.calories = calories
        self.tenths = tenths
    }

    /// One for each exercise and goal.
    public static func fastest(_ all: [BestEffort]) -> [BestEffort] {
        var best: [BestEffort] = []
        for each in all {
            if let index = best.firstIndex(where: { $0.exerciseId == each.exerciseId && $0.meters == each.meters && $0.calories == each.calories }) {
                best[index].tenths = min(best[index].tenths, each.tenths)
            } else {
                best.append(each)
            }
        }
        return best
    }

    /// "9.2 s" or "1:05.3"
    public static func text(_ tenths: Int) -> String {
        guard tenths >= 600 else { return "\(tenths / 10).\(tenths % 10) s" }
        return "\(clockText(tenths / 10)).\(tenths % 10)"
    }
}

extension SetLog {
    /// With tenths, when they were measured.
    public var exactSeconds: Double? { seconds.map { Double($0 * 10 + (tenths ?? 0)) / 10 } }

    var allTenths: Int? { seconds.map { $0 * 10 + (tenths ?? 0) } }
}

/// The kind of screen a set needs. The set decides, not the type of the workout.
public enum SetFace: String, Codable, Sendable {
    /// Weight and reps.
    case lifting
    /// A sprint, a bike, a rower, a sled: one large clock.
    case effort
    /// A stretch or a plank: a calm ring.
    case hold

    public init(_ target: SetTarget, in block: BlockType, category: ExerciseCategory?, pattern: MovementPattern?) {
        if block.isInterval {
            self = .effort
        } else {
            switch target.measure {
            case .reps: self = .lifting
            case .time: self = category == .recovery || pattern == .hold ? .hold : .effort
            case .distance, .calories: self = .effort
            }
        }
    }
}

/// What an exercise is, judged by its name. Only for icons and words, never for data.
public enum ActivityWords {
    private static func words(_ name: String) -> Set<String> {
        Set(name.lowercased().split { !$0.isLetter }.map(String.init))
    }

    /// Machines whose screen shows calories and watts.
    public static func showsPower(_ name: String) -> Bool {
        let words = words(name)
        return !words.isDisjoint(with: ["bike", "erg", "rower", "skierg", "bikeerg"])
            || (words.contains("stationary") && !words.isDisjoint(with: ["rowing", "bicycling", "cycling"]))
    }

    /// The SF Symbol for the activity.
    public static func symbol(_ name: String, face: SetFace) -> String {
        let words = words(name)
        func has(_ any: String...) -> Bool { !words.isDisjoint(with: any) }
        switch face {
        case .lifting: return "dumbbell.fill"
        case .hold: return has("plank", "bridge") ? "figure.core.training" : "figure.flexibility"
        case .effort:
            if has("ski", "skierg") { return "figure.skiing.crosscountry" }
            if has("bike", "bicycling", "cycling", "bikeerg") { return "figure.indoor.cycle" }
            if has("rowing", "rower", "row") { return "figure.rower" }
            if has("sprint", "sprints", "running", "run", "runs", "runner", "jogging", "shuttle") { return "figure.run" }
            if has("walk", "walking", "carry") { return "figure.walk" }
            if has("stairs", "stairmaster") { return "figure.stairs" }
            if has("rope", "jumping") { return "figure.jumprope" }
            return "figure.highintensity.intervaltraining"
        }
    }

    /// "Sprint 1 of 6", "Set 1 of 3" or "Round 1 of 5"
    public static func round(_ name: String, face: SetFace) -> String {
        if face != .effort { return "Set" }
        return words(name).isDisjoint(with: ["sprint", "sprints"]) ? "Round" : "Sprint"
    }
}

extension SetTarget {
    /// "60 m", "20 s", "15 cal" or "5 reps"
    public var goalText: String {
        switch measure {
        case .reps: "\(reps ?? 0) \(reps == 1 ? "rep" : "reps")"
        case .time: durationText(seconds ?? 0)
        case .distance: "\(Int(meters ?? 0)) m"
        case .calories: "\(calories ?? 0) cal"
        }
    }
}

extension LiveWorkout {
    public func target(_ setId: UUID) -> SetTarget? {
        exercise(ofSet: setId)?.targets.first { $0.id == setId }
    }

    /// Starts the clock of one set. A goal the user changed also counts for the
    /// rounds that are left, as a changed weight does.
    public mutating func startEffort(_ setId: UUID, entry: SetEntry, at now: Date, countIn: Int = EffortTimer.countIn) {
        guard state.run == nil, !isDone(setId), let old = target(setId), old.measure != .reps else { return }
        edit(set: setId) { exercise in
            let done = Set(exercise.sets.map(\.id))
            guard let first = exercise.targets.firstIndex(where: { $0.id == setId }) else { return }
            for index in exercise.targets.indices.dropFirst(first) where !done.contains(exercise.targets[index].id) {
                let target = exercise.targets[index]
                guard target.measure == old.measure, target.seconds == old.seconds, target.meters == old.meters, target.calories == old.calories else { continue }
                switch old.measure {
                case .reps: break
                case .time: exercise.targets[index].seconds = entry.seconds.map { max($0, 1) } ?? old.seconds
                case .distance: exercise.targets[index].meters = entry.meters ?? old.meters
                case .calories: exercise.targets[index].calories = entry.calories ?? old.calories
                }
            }
        }
        state.currentSetId = setId
        let target = target(setId) ?? old
        state.effort = EffortTimer(for: setId, seconds: target.seconds, sides: target.sides ?? 1, at: now, countIn: countIn)
    }

    /// The finished effort to save, with the time that the clock measured. Nil
    /// while it still counts in. `entry` holds the distance, calories and weight.
    public func finishedEffort(entry: SetEntry, at now: Date) -> SetLog? {
        guard let effort = state.effort, effort.untilStart(at: now) == nil else { return nil }
        var entry = entry
        if let seconds = effort.seconds {
            let elapsed = effort.elapsed(at: now), isOver = elapsed >= Double(seconds * effort.sides) - 0.05
            entry.seconds = isOver ? seconds : max(1, Int(elapsed) / effort.sides)
        } else {
            let tenths = max(1, Int((effort.elapsed(at: now) * 10).rounded()))
            entry.seconds = tenths / 10
            entry.tenths = tenths % 10
        }
        return finished(effort.setId, entry: entry, at: now)
    }

    /// Takes back the last sprint to run it again, with its goal and not its result.
    public mutating func redo(_ setId: UUID) {
        undo(setId)
        state.entries[setId] = nil
        state.rest = nil
    }

    /// The fastest time for the goal of this set, before today and among today's other sets.
    public func best(for setId: UUID) -> Int? {
        guard let exercise = exercise(ofSet: setId), let target = target(setId), target.meters != nil || target.calories != nil else { return nil }
        let entry = state.entries[setId], log = log(setId)
        let meters = log?.meters ?? entry?.meters ?? target.meters, calories = meters == nil ? log?.calories ?? entry?.calories ?? target.calories : nil
        let before = bests.filter { $0.exerciseId == exercise.exerciseId && $0.meters == meters && $0.calories == calories }.map(\.tenths)
        let today = exercises.filter { $0.exerciseId == exercise.exerciseId }.flatMap(\.sets)
            .filter { $0.id != setId && $0.meters == meters && (meters != nil || $0.calories == calories) }.compactMap(\.allTenths)
        return (before + today).filter { $0 > 0 }.min()
    }

    /// "8.9 s · new best", "9.4 s" or "20 s · 7 cal". Nil when it is not done.
    public func resultText(_ setId: UUID) -> String? {
        guard let log = log(setId) else { return nil }
        guard target(setId)?.measure != .time, let time = log.allTenths else { return log.amountText }
        let isBest = best(for: setId).map { time < $0 } ?? false
        return BestEffort.text(time) + (isBest ? " · new best" : "")
    }

    /// Whether the user goes on to something else, so the Watch must look different.
    public static func isActivityChange(from old: (exercise: UUID, face: SetFace), to new: (exercise: UUID, face: SetFace)) -> Bool {
        old.face != new.face || (new.face == .effort && old.exercise != new.exercise)
    }

    /// The planned sets of an exercise that are left: "6 × 60 m" or "3 × 5 reps · 225 lb"
    public func goalText(of exercise: SessionExercise) -> String {
        let left = exercise.targets.filter { !isDone($0.id) }
        guard let first = left.first else { return "" }
        let weight = first.load.map { " · \($0.text) \($0.unit.rawValue)" } ?? "", goals = Set(left.map(\.goalText))
        return (goals.count == 1 ? "\(left.count) × \(first.goalText)" : "\(left.count) sets") + weight
    }

    /// Takes away the last round that is open. The only one left stays.
    public mutating func dropSet(of exerciseId: UUID) {
        let open = exercises.first { $0.id == exerciseId }?.targets.filter { !isDone($0.id) } ?? []
        if open.count > 1, let last = open.last { delete(last.id) }
    }
}
