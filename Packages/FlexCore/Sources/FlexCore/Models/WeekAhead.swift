import Foundation

/// What the active routine plans for the next seven days. The Watch lists it,
/// and its complications read it from a small file.
public struct WeekAhead: Codable, Equatable, Sendable {
    public struct Plan: Codable, Equatable, Identifiable, Sendable {
        public var id: UUID
        public var name: String
        /// "about 45 min"
        public var length: String?
        public var sets: Int

        public init(_ workout: Workout) {
            id = workout.id
            name = workout.name
            length = workout.length.text
            sets = workout.blocks.flatMap(\.exercises).reduce(0) { $0 + $1.targets.count }
        }

        /// "about 45 min · 18 sets"
        public var details: String {
            [length, sets > 0 ? "\(sets) \(sets == 1 ? "set" : "sets")" : nil].compactMap(\.self).joined(separator: " · ")
        }
    }

    public struct Day: Codable, Equatable, Identifiable, Sendable {
        public var day: LocalDay
        public var plans: [Plan]
        /// Stretching or a walk, with nothing to start. Nil in files from before 0.19.
        public var isActiveRest: Bool?
        public var id: Int { day.number }
    }

    /// The workouts of one date, as the iPhone sends them.
    public struct Slot: Codable, Equatable, Sendable {
        public var day: LocalDay
        public var workoutIds: [UUID]
    }

    public var days: [Day]

    /// An agenda holds moved sessions and the right week of a program. After its
    /// last date, the routine's own weekdays take over. `finished` is oldest first.
    public init(from today: LocalDay, routine: Routine?, workouts: [Workout], agenda: [Slot]? = nil, finished: [UUID] = [], doneToday: Set<UUID> = []) {
        let known = Dictionary(workouts.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        days = (0..<7).map { step in
            let day = today + step
            var ids: [UUID] = []
            if let routine, routine.isRotation {
                // Today's stays on the list once it is done, like any other.
                let done = routine.workoutIds.filter(doneToday.contains)
                if step == 0 { ids = done.isEmpty ? [routine.nextInRotation(after: finished)].compactMap(\.self) : done }
            } else if let slot = agenda?.first(where: { $0.day == day }) {
                ids = slot.workoutIds
            } else {
                ids = routine?.days.filter { $0.weekday == day.weekday }.compactMap(\.workoutId) ?? []
            }
            let plans = ids.compactMap { known[$0] }.map(Plan.init)
            let rests = plans.isEmpty && routine?.isRotation == false && routine?.days.contains { $0.weekday == day.weekday && $0.workoutId == nil } == true
            return Day(day: day, plans: plans, isActiveRest: rests ? true : nil)
        }
    }

    /// Whether there is anything to show at all.
    public var isEmpty: Bool { days.allSatisfy(\.plans.isEmpty) }

    public func plans(on day: LocalDay) -> [Plan] { days.first { $0.day == day }?.plans ?? [] }

    /// The next day with a workout after this one.
    public func next(after day: LocalDay) -> Day? { days.first { $0.day > day && !$0.plans.isEmpty } }
}
