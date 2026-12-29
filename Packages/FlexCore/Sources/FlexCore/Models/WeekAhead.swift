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
        public var id: Int { day.number }
    }

    public var days: [Day]

    public init(from today: LocalDay, routine: Routine?, workouts: [Workout]) {
        let known = Dictionary(workouts.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        days = (0..<7).map { step in
            let day = today + step
            let ids = routine?.days.filter { $0.weekday == day.weekday }.compactMap(\.workoutId) ?? []
            return Day(day: day, plans: ids.compactMap { known[$0] }.map(Plan.init))
        }
    }

    /// Whether there is anything to show at all.
    public var isEmpty: Bool { days.allSatisfy(\.plans.isEmpty) }

    public func plans(on day: LocalDay) -> [Plan] { days.first { $0.day == day }?.plans ?? [] }

    /// The next day with a workout after this one.
    public func next(after day: LocalDay) -> Day? { days.first { $0.day > day && !$0.plans.isEmpty } }
}
