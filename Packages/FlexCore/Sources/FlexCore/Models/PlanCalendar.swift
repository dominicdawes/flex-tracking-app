import Foundation

/// What was done and what is planned on any day. The week strip, the month and
/// the weeks ahead all read this, so they always agree (S52, S54).
public struct PlanCalendar: Equatable, Sendable {
    public enum Mark: String, Sendable { case done, planned, rest }

    public struct Item: Hashable, Identifiable, Sendable {
        public enum Kind: Hashable, Sendable {
            case session(UUID), workout(UUID), activeRest
        }

        public var kind: Kind
        public var name: String
        public var type: WorkoutType?
        /// Place in the day, because one workout can be planned twice.
        public var id: Int

        public var mark: Mark {
            switch kind {
            case .session: .done
            case .workout: .planned
            case .activeRest: .rest
            }
        }
    }

    public struct Day: Hashable, Identifiable, Sendable {
        public var day: LocalDay
        public var items: [Item]
        /// What the active program builds to.
        public var isTarget = false
        public var id: Int { day.number }

        /// One, or two when the day has two kinds of outline.
        public var marks: [Mark] {
            let marks = items.map(\.mark).filter { $0 != .rest }
            return marks.isEmpty ? [.rest] : Array(marks.prefix(2))
        }

        /// "Push day, done. Leg day, planned" or "Rest"
        public var text: String {
            let plans = items.isEmpty ? ["Rest"] : items.map { $0.kind == .activeRest ? $0.name : "\($0.name), \($0.mark.rawValue)" }
            return ((isTarget ? ["Target date"] : []) + plans).joined(separator: ". ")
        }
    }

    /// Where a day is in an active program.
    public struct Stage: Equatable, Sendable {
        public var week: Int
        public var weeks: Int
        public var phase: PhaseType

        public var text: String { "Week \(week) of \(weeks)" }
        /// "Week 3 of 8 · Build"
        public var fullText: String { [text, phase.title].compactMap(\.self).joined(separator: " · ") }
    }

    /// The routine in use on a day, whether it is active itself or through a program.
    public static func routine(on day: LocalDay, routines: [Routine], programs: [Program]) -> Routine? {
        PlanCalendar(routines: routines, programs: programs, workouts: [], done: [], today: day).routine(on: day)
    }

    public let today: LocalDay
    /// The active program or routine.
    public private(set) var name: String?
    private var routine: Routine?
    private var program: Program?
    private var programStart: LocalDay?
    /// The day the active program builds to.
    public private(set) var target: LocalDay?
    private var routines: [UUID: Routine]
    private var workouts: [UUID: Workout]
    private var done: [LocalDay: [SessionSummary]]

    /// A program wins over a routine. `done` needs only the days that will be shown.
    public init(
        routines: [Routine], programs: [Program] = [], workouts: [Workout], done: [SessionSummary], today: LocalDay, timeZone: TimeZone = .current
    ) {
        self.today = today
        self.routines = Dictionary(routines.map { ($0.id, $0) }) { first, _ in first }
        self.workouts = Dictionary(workouts.map { ($0.id, $0) }) { first, _ in first }
        self.done = Dictionary(grouping: done, by: \.day)
        program = programs.first { $0.isActive && $0.startDate != nil }
        programStart = program?.startDate.map { LocalDay($0, in: timeZone) }
        routine = program == nil ? routines.first(where: \.isActive) : nil
        target = program?.targetDate.map { LocalDay($0, in: timeZone) }
        name = program?.name ?? routine?.name
    }

    /// Nil without a program, or outside of it.
    public func stage(on day: LocalDay) -> Stage? {
        guard let program, let programStart, day >= programStart else { return nil }
        let weeks = program.phases.flatMap { phase in phase.weeks.map { _ in phase.type } }, week = (day - programStart) / 7
        return weeks.indices.contains(week) ? Stage(week: week + 1, weeks: weeks.count, phase: weeks[week]) : nil
    }

    /// The routine that decides this day: the active one, or the program's for that week.
    public func routine(on day: LocalDay) -> Routine? {
        guard let program else { return routine }
        guard let stage = stage(on: day) else { return nil }
        return program.phases.flatMap(\.weeks)[stage.week - 1].routineId.flatMap { routines[$0] }
    }

    /// Days before today show only what was done, because the plan may have been
    /// another one then.
    public func day(_ day: LocalDay) -> Day {
        // The list is newest first, and a day reads from morning to evening.
        let finished = (done[day] ?? []).reversed()
        var items = finished.map { Item(kind: .session($0.id), name: $0.name, type: $0.workoutId.flatMap { workouts[$0]?.type }, id: 0) }
        if day >= today {
            var ids = finished.compactMap(\.workoutId)
            for planned in routine(on: day)?.days.filter({ $0.weekday == day.weekday }) ?? [] {
                guard let id = planned.workoutId else {
                    items.append(Item(kind: .activeRest, name: "Active rest", type: nil, id: 0))
                    continue
                }
                if let index = ids.firstIndex(of: id) { ids.remove(at: index) } else if let workout = workouts[id] {
                    items.append(Item(kind: .workout(id), name: workout.name, type: workout.type, id: 0))
                }
            }
        }
        for index in items.indices { items[index].id = index }
        return Day(day: day, items: items, isTarget: day == target)
    }

    /// "2 of 4 sessions done", or nil in a week without any.
    public static func progress(of week: [Day]) -> String? {
        let marks = week.flatMap(\.items).map(\.mark), done = marks.count { $0 == .done }, all = done + marks.count { $0 == .planned }
        return all == 0 ? nil : "\(done) of \(all) \(all == 1 ? "session" : "sessions") done"
    }

    public func week(of day: LocalDay, start: WeekStart) -> [Day] {
        let first = day.weekStart(firstWeekday: start.weekday)
        return (0..<7).map { self.day(first + $0) }
    }

    /// The weeks to list ahead: a program to its end, or four weeks of a routine.
    public func weeksAhead(start: WeekStart) -> [[Day]] {
        let first = today.weekStart(firstWeekday: start.weekday)
        var count = 4
        if let program, let programStart {
            // A target soon after the last week still belongs on the list.
            let end = programStart + program.phases.reduce(0) { $0 + $1.weeks.count } * 7 - 1
            let last = max(end, min(target ?? end, end + 28))
            count = last < today ? 1 : (last.weekStart(firstWeekday: start.weekday) - first) / 7 + 1
        }
        return (0..<count).map { week(of: first + $0 * 7, start: start) }
    }
}

/// One month as whole weeks, for a calendar page.
public struct MonthGrid: Hashable, Sendable {
    /// The first day of the month.
    public let first: LocalDay
    public let days: [LocalDay]
    private let length: Int

    public init(containing day: LocalDay, start: WeekStart) {
        first = ProgressPeriod.month.start(of: day, firstWeekday: start.weekday)
        length = ProgressPeriod.month.start(of: first + 31, firstWeekday: start.weekday) - first
        let from = first.weekStart(firstWeekday: start.weekday)
        let weeks = (first + length - 1 - from) / 7 + 1
        days = (0..<weeks * 7).map { from + $0 }
    }

    public func contains(_ day: LocalDay) -> Bool { day >= first && day < first + length }

    /// The same page one or more months away.
    public func moved(by months: Int, start: WeekStart) -> MonthGrid {
        var grid = self
        for _ in 0..<abs(months) { grid = MonthGrid(containing: months > 0 ? grid.first + 32 : grid.first - 1, start: start) }
        return grid
    }
}
