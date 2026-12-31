import Foundation

/// How many sessions a week the user aims for, from one week on. Older weeks keep
/// the goal they had, so a harder plan never breaks a streak that was earned.
public struct WeeklyGoal: Codable, Hashable, Sendable {
    /// The first day of the week it began in.
    public var from: LocalDay
    public var sessions: Int

    public init(from: LocalDay, sessions: Int) {
        self.from = from
        self.sessions = sessions
    }
}

extension [WeeklyGoal] {
    /// Nil when nothing changes. The goal of this week and later follows `sessions`.
    /// The first goal also covers all weeks before it, so it starts at day 0. A
    /// change later in the same week then leaves the past alone.
    public func following(_ sessions: Int, week: LocalDay) -> [WeeklyGoal]? {
        guard sessions > 0, sessions != last?.sessions else { return nil }
        guard !isEmpty else { return [WeeklyGoal(from: LocalDay(number: 0), sessions: sessions)] }
        return filter { $0.from < week } + [WeeklyGoal(from: week, sessions: sessions)]
    }

    /// The first goal also covers the weeks before it.
    func sessions(inWeekOf week: LocalDay) -> Int? {
        (last { $0.from <= week + 6 } ?? first)?.sessions
    }
}

/// Weeks in a row with every planned session done (S46). It holds enough to work
/// out later days too, so a widget can use it without the database.
public struct Streak: Codable, Equatable, Sendable {
    public static let weeksForAFreeze = 4
    public static let mostFreezes = 2

    /// Finished weeks in a row, before this one.
    public private(set) var finished = 0
    public private(set) var freezes = 0
    /// Last week was missed, and a freeze was used by itself.
    public private(set) var usedFreeze = false
    public private(set) var weekStart: LocalDay
    /// This week's days with a session. A day counts once for each session.
    public private(set) var days: [LocalDay] = []
    public let planned: Int

    /// `sessionDays` holds a day once for each finished session. A session ahead
    /// of `today` does not count yet.
    public init(sessionDays: [LocalDay], goals: [WeeklyGoal], planned: Int, start: WeekStart, today: LocalDay) {
        self.planned = max(1, planned)
        let past = sessionDays.filter { $0 <= today }.sorted()
        let thisWeek = today.weekStart(firstWeekday: start.weekday)
        weekStart = min(past.first ?? today, today).weekStart(firstWeekday: start.weekday)
        var next = 0
        while true {
            while next < past.count, past[next] < weekStart + 7 {
                days.append(past[next])
                next += 1
            }
            guard weekStart < thisWeek else { break }
            endWeek(goal: goals.sessions(inWeekOf: weekStart) ?? self.planned)
        }
    }

    private mutating func endWeek(goal: Int) {
        usedFreeze = false
        if days.count >= goal {
            finished += 1
            if finished % Self.weeksForAFreeze == 0 { freezes = min(Self.mostFreezes, freezes + 1) }
        } else if finished > 0, freezes > 0 {
            freezes -= 1
            usedFreeze = true
        } else {
            (finished, freezes) = (0, 0)
        }
        days = []
        weekStart = weekStart + 7
    }

    /// The same streak on a later day, if no session is added.
    public func on(_ day: LocalDay) -> Streak {
        var later = self
        while day >= later.weekStart + 7 { later.endWeek(goal: planned) }
        return later
    }

    /// With workouts that whoever made this streak did not know of yet.
    public func adding(_ more: [LocalDay]) -> Streak {
        var later = self
        later.days = (days + more.filter { $0 >= weekStart && $0 <= lastDay }).sorted()
        return later
    }

    public var isMet: Bool { days.count >= planned }
    /// Whether a session on this day was the one that finished the week. More of them add nothing.
    public func isWon(by day: LocalDay) -> Bool { days.count == planned && days.contains(day) }
    /// This week brings one more freeze once it is over.
    public var earnsAFreeze: Bool { isMet && weeks % Self.weeksForAFreeze == 0 && freezes < Self.mostFreezes }
    /// This week counts as soon as it is met.
    public var weeks: Int { finished + (isMet ? 1 : 0) }
    public var needed: Int { max(0, planned - days.count) }
    public var lastDay: LocalDay { weekStart + 6 }

    public enum Mood: String, Sendable {
        /// Nothing to lose yet.
        case none
        /// This week is done.
        case safe
        /// There are more days than sessions left.
        case going
        /// Every day that is left is needed.
        case danger
    }

    /// Call on a streak that is already `on(day)`.
    public func mood(on day: LocalDay) -> Mood {
        if isMet { return .safe }
        guard finished > 0 else { return .none }
        return needed >= daysLeft(on: day) ? .danger : .going
    }

    /// Days that can still get a session. Today counts until it has one.
    func daysLeft(on day: LocalDay) -> Int { lastDay - day + (days.contains(day) ? 0 : 1) }

    public func title(on day: LocalDay) -> String {
        switch mood(on: day) {
        case .none: "Start a streak"
        case .safe: "This week is done"
        case .going: "Keep it going"
        case .danger: freezes > 0 ? "A freeze is ready" : "Your streak is in danger"
        }
    }

    public func detail(on day: LocalDay) -> String {
        let end = day == lastDay ? "today" : "by \(Weekday.name(lastDay.weekday))"
        let more = "\(needed) more \(needed == 1 ? "session" : "sessions") \(end)"
        switch mood(on: day) {
        case .safe: return finished + 1 < 2 ? "Do it again next week" : "\(weeks) weeks in a row"
        case .none, .going: return more
        case .danger where needed > daysLeft(on: day):
            return freezes > 0 ? "This week will use a freeze" : "It ends \(day == lastDay ? "today" : "on \(Weekday.name(lastDay.weekday))")"
        case .danger: return more
        }
    }
}
