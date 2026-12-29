import Foundation

/// One weekday and what is planned on it. No days means full rest.
public struct WeekSlot: Hashable, Identifiable, Sendable {
    /// 1 is Sunday.
    public var weekday: Int
    public var days: [RoutineDay]

    public var id: String { days.first?.id.uuidString ?? "rest-\(weekday)" }
    public var isFullRest: Bool { days.isEmpty }
}

extension Routine {
    /// Seven days in the user's order, with full rest days filled in.
    public func week(from start: WeekStart = .sunday) -> [WeekSlot] {
        start.weekdays.map { weekday in WeekSlot(weekday: weekday, days: days.filter { $0.weekday == weekday }) }
    }

    /// Drags one weekday's plan to another place. The days in between move over
    /// by one. `offset` counts places before the move, as in a SwiftUI list.
    public mutating func moveWeekday(at index: Int, toOffset offset: Int, from start: WeekStart = .sunday) {
        var plans = week(from: start).map(\.days)
        guard plans.indices.contains(index), (0...plans.count).contains(offset) else { return }
        let moved = plans.remove(at: index)
        plans.insert(moved, at: offset > index ? offset - 1 : offset)
        let moves = Dictionary(uniqueKeysWithValues: zip(start.weekdays, plans))
        days = (1...7).flatMap { weekday in
            (moves[weekday] ?? []).map { RoutineDay(id: $0.id, weekday: weekday, workoutId: $0.workoutId) }
        }
    }

    /// Weekdays with a workout. Active rest does not count.
    public var trainingDays: Int {
        if let rotation { return rotation }
        return Set(days.filter { $0.workoutId != nil }.map(\.weekday)).count
    }

    /// "5 workouts a week · 1 active rest day"
    public var weekSummary: String {
        if let rotation { return "\(days.count) in rotation · \(rotation) \(rotation == 1 ? "session" : "sessions") a week" }
        let rest = Set(days.map(\.weekday)).count - trainingDays
        let workouts = "\(trainingDays) workout\(trainingDays == 1 ? "" : "s") a week"
        return rest == 0 ? workouts : workouts + " · \(rest) active rest day\(rest == 1 ? "" : "s")"
    }

    /// Each workout once, in the order of the week.
    public var workoutIds: [UUID] {
        var seen = Set<UUID>()
        return days.compactMap(\.workoutId).filter { seen.insert($0).inserted }
    }
}

/// A routine that is being built (S24). It is saved after every step, so
/// quitting never loses it.
public struct RoutineDraft: Codable, Equatable, Identifiable, Sendable {
    public enum Step: String, Codable, CaseIterable, Sendable {
        case name, days, fill, arrange, finish
    }

    public var id: UUID { routine.id }
    public private(set) var step: Step
    public var routine: Routine
    /// The weekday being filled.
    public private(set) var currentDayId: UUID?
    /// Days the user has answered for. Others still need an answer, because no
    /// workout also means active rest.
    public private(set) var answered: Set<UUID>
    /// The workout being created for the current day.
    public var newWorkout: Workout?
    public let isNew: Bool
    /// Workouts made for this routine (S11). They go when the routine is thrown away.
    public private(set) var generated: [UUID]?

    public init() {
        self.init(step: .name, routine: Routine(name: ""), answered: [], isNew: true)
    }

    /// Edits a saved routine, starting from its week.
    public init(editing routine: Routine) {
        self.init(step: .arrange, routine: routine, answered: Set(routine.days.map(\.id)), isNew: false)
    }

    private init(step: Step, routine: Routine, answered: Set<UUID>, isNew: Bool) {
        self.step = step
        self.routine = routine
        self.answered = answered
        self.isNew = isNew
    }

    public var currentDay: RoutineDay? {
        routine.days.first { $0.id == currentDayId }
    }

    private var firstUnanswered: UUID? {
        routine.days.first { !answered.contains($0.id) }?.id
    }

    /// Whether the step has what it needs. Filling a day moves on by itself.
    public var canContinue: Bool {
        switch step {
        case .name: !routine.name.allSatisfy(\.isWhitespace)
        case .days, .arrange: !routine.days.isEmpty
        case .fill: false
        case .finish: true
        }
    }

    public mutating func toggle(weekday: Int) {
        if routine.days.contains(where: { $0.weekday == weekday }) {
            routine.days.removeAll { $0.weekday == weekday }
        } else {
            routine.days.append(RoutineDay(weekday: weekday, workoutId: nil))
            routine.days.sort { $0.weekday < $1.weekday }
        }
    }

    /// Turns weekdays into an order, or back. The workouts stay, on days in a row.
    public mutating func setRotation(_ isOn: Bool) {
        guard isOn != routine.isRotation else { return }
        if isOn {
            if routine.days.isEmpty { routine.days = (0..<3).map { _ in RoutineDay(weekday: 1, workoutId: nil) } }
            routine.rotation = min(max(routine.days.count, 3), 7)
            for index in routine.days.indices { routine.days[index].weekday = 1 }
        } else {
            routine.rotation = nil
            routine.days = Array(routine.days.prefix(7))
            for index in routine.days.indices { routine.days[index].weekday = (index + 1) % 7 + 1 } // from Monday
            routine.days.sort { $0.weekday < $1.weekday }
        }
    }

    /// How many workouts repeat in order.
    public mutating func setRotationCount(_ count: Int) {
        guard routine.isRotation else { return }
        while routine.days.count > max(count, 1) { routine.days.removeLast() }
        while routine.days.count < min(count, 14) { routine.days.append(RoutineDay(weekday: 1, workoutId: nil)) }
    }

    public mutating func moveInRotation(at index: Int, toOffset offset: Int) {
        guard routine.days.indices.contains(index), (0...routine.days.count).contains(offset) else { return }
        let moved = routine.days.remove(at: index)
        routine.days.insert(moved, at: offset > index ? offset - 1 : offset)
    }

    /// "Monday" or "workout 2", for the question of the fill step.
    public var currentDayName: String {
        guard let day = currentDay else { return "" }
        guard routine.isRotation, let place = routine.days.firstIndex(of: day) else { return Weekday.name(day.weekday) }
        return "workout \(place + 1)"
    }

    /// Fills every day at once with a generated plan, one workout id a day.
    public mutating func fillAll(with order: [UUID], generated ids: [UUID]) {
        guard !order.isEmpty else { return }
        for index in routine.days.indices {
            routine.days[index].workoutId = order[index % order.count]
            answered.insert(routine.days[index].id)
        }
        generated = (generated ?? []) + ids
        (newWorkout, currentDayId, step) = (nil, nil, .arrange)
    }

    /// Opens one place of a rotation.
    public mutating func open(day id: UUID) {
        guard routine.days.contains(where: { $0.id == id }) else { return }
        (currentDayId, step) = (id, .fill)
    }

    public mutating func advance() {
        guard canContinue else { return }
        switch step {
        case .name: step = .days
        case .days: fillNextDay()
        case .arrange: step = .finish
        case .fill, .finish: break
        }
    }

    /// False when there is no earlier step.
    @discardableResult
    public mutating func goBack() -> Bool {
        switch step {
        case .name: return false
        case .days: step = .name
        case .arrange: step = .days
        case .finish: step = .arrange
        case .fill:
            let place = routine.days.firstIndex { $0.id == currentDayId }
            if firstUnanswered == nil {
                currentDayId = nil
                step = .arrange
            } else if let place, place > 0 {
                currentDayId = routine.days[place - 1].id
            } else {
                currentDayId = nil
                step = .days
            }
        }
        return true
    }

    /// Gives the current day a workout, or active rest with nil, and moves on.
    public mutating func fill(with workoutId: UUID?) {
        guard let index = routine.days.firstIndex(where: { $0.id == currentDayId }) else { return }
        routine.days[index].workoutId = workoutId
        answered.insert(routine.days[index].id)
        newWorkout = nil
        fillNextDay()
    }

    /// Makes a day a full rest day.
    public mutating func remove(day id: UUID) {
        routine.days.removeAll { $0.id == id }
        if step == .fill {
            newWorkout = nil
            if routine.days.isEmpty { (step, currentDayId) = (.days, nil) } else { fillNextDay() }
        }
    }

    /// Opens one day from the week view, adding it if it was a full rest day.
    public mutating func open(weekday: Int) {
        if !routine.days.contains(where: { $0.weekday == weekday }) { toggle(weekday: weekday) }
        currentDayId = routine.days.first { $0.weekday == weekday }?.id
        step = .fill
    }

    /// Asks again about days whose workout was deleted since the draft was saved.
    public mutating func forgetWorkouts(notIn known: Set<UUID>) {
        for index in routine.days.indices {
            guard let id = routine.days[index].workoutId, !known.contains(id) else { continue }
            routine.days[index].workoutId = nil
            answered.remove(routine.days[index].id)
        }
        if [.arrange, .finish].contains(step), firstUnanswered != nil { fillNextDay() }
    }

    private mutating func fillNextDay() {
        currentDayId = firstUnanswered
        step = currentDayId == nil ? .arrange : .fill
    }
}

public enum Weekday {
    /// "S M T W Th F Sa", from 1 for Sunday.
    public static func letter(_ weekday: Int) -> String {
        ["S", "M", "T", "W", "Th", "F", "Sa"][(weekday - 1 + 7) % 7]
    }

    public static func name(_ weekday: Int) -> String {
        ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"][(weekday - 1 + 7) % 7]
    }
}
