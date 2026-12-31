import Foundation

/// A finished workout in a few words.
public struct DoneWorkout: Codable, Equatable, Identifiable, Sendable {
    /// The session.
    public var id: UUID
    public var workoutId: UUID?
    public var day: LocalDay
    public var name: String
    public var minutes: Int
    /// Of the whole workout, or the average of its sets.
    public var rpe: Double?

    /// Nil while it runs.
    public init?(_ session: Session) {
        guard let seconds = session.activeSeconds else { return nil }
        id = session.id
        workoutId = session.workoutId
        day = session.localDay
        name = session.name
        minutes = max(1, Int((seconds / 60).rounded()))
        let rated = session.allSets.compactMap(\.rpe)
        rpe = session.rpe ?? (rated.isEmpty ? nil : (rated.reduce(0, +) / Double(rated.count) * 2).rounded() / 2)
    }

    /// "48 min · RPE 8"
    public func details(_ scale: EffortScale) -> String {
        [ "\(minutes) min", scale == .hidden ? nil : rpe.map(scale.text)].compactMap(\.self).joined(separator: " · ")
    }
}

/// What the user did this week, and the streak, for the Watch.
public struct TrainingWeek: Codable, Equatable, Sendable {
    public private(set) var streak: Streak
    /// Oldest first.
    public private(set) var done: [DoneWorkout]

    public init(streak: Streak, done: [DoneWorkout]) {
        self.streak = streak
        self.done = done.filter { $0.day >= streak.weekStart && $0.day <= streak.lastDay }.sorted { ($0.day, $0.id.uuidString) < ($1.day, $1.id.uuidString) }
    }

    /// The same on a later day, also in a new week.
    public func on(_ day: LocalDay) -> TrainingWeek { TrainingWeek(streak: streak.on(day), done: done) }

    /// With the workouts of this Watch that the iPhone may not have counted yet.
    public func adding(_ more: [DoneWorkout]) -> TrainingWeek {
        let new = more.filter { one in !done.contains { $0.id == one.id } }
        return TrainingWeek(streak: streak.adding(new.map(\.day)), done: done + new)
    }

    public struct Day: Equatable, Identifiable, Sendable {
        public enum State: Sendable { case done, today, planned, rest }

        public var day: LocalDay
        public var state: State
        public var done: [DoneWorkout]
        public var plans: [WeekAhead.Plan]
        /// Only for days that are still to come.
        public var isActiveRest = false
        public var id: Int { day.number }
    }

    /// The seven days of this week. A day that is over without a workout was a rest,
    /// and today is waiting while it has something planned.
    public func days(ahead: WeekAhead, today: LocalDay) -> [Day] {
        (0..<7).map { step in
            let day = streak.weekStart + step, done = done.filter { $0.day == day }, plans = day < today ? [] : ahead.plans(on: day)
            let state: Day.State = !done.isEmpty ? .done : plans.isEmpty ? .rest : day == today ? .today : .planned
            let rests = state == .rest && day >= today && ahead.days.first { $0.day == day }?.isActiveRest == true
            return Day(day: day, state: state, done: done, plans: plans, isActiveRest: rests)
        }
    }
}
