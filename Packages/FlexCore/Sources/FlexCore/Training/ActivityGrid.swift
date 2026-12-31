import Foundation

/// The days of the activity grid (S15): one column a week, ending with this one
/// or, in an older block, with the week before the next block.
/// It knows places and days only, so the app and a widget can both draw it.
public struct ActivityGrid: Hashable, Sendable {
    public let today: LocalDay
    public let weeks: Int
    /// The first day of the first column.
    public let first: LocalDay

    /// How many weeks Logs shows at a time, about three months.
    public static let block = 13

    /// `blocksBack` 1 is the same number of weeks right before the newest ones.
    public init(today: LocalDay, start: WeekStart, weeks: Int = 53, blocksBack: Int = 0) {
        self.today = today
        self.weeks = weeks
        first = today.weekStart(firstWeekday: start.weekday) - (weeks - 1 + blocksBack * weeks) * 7
    }

    /// The last day on the grid that is not still to come.
    public var last: LocalDay { min(today, first + (weeks * 7 - 1)) }
    /// How many squares the grid shows.
    public var dayCount: Int { last - first + 1 }

    /// How many blocks reach the oldest workout. At least a year.
    public static func blocks(back to: LocalDay?, today: LocalDay, start: WeekStart) -> Int {
        let newest = ActivityGrid(today: today, start: start, weeks: block).first
        guard let to, to < newest else { return 4 }
        return max(4, 1 + (newest - to + block * 7 - 1) / (block * 7))
    }

    /// How many days on the grid had a workout.
    public func trained(_ days: Set<LocalDay>) -> Int { days.count { $0 >= first && $0 <= last } }

    /// Nil outside the grid and for days still to come.
    public func day(week: Int, row: Int) -> LocalDay? {
        guard (0..<weeks).contains(week), (0..<7).contains(row) else { return nil }
        let day = first + (week * 7 + row)
        return day > today ? nil : day
    }

    /// The day at a point, where one square with its gap is `pitch` wide.
    public func day(atX x: Double, y: Double, pitch: Double) -> LocalDay? {
        guard x >= 0, y >= 0, pitch > 0 else { return nil }
        return day(week: Int(x / pitch), row: Int(y / pitch))
    }

    /// The weeks that begin a month, for the labels on top. A month cut off at
    /// the start gets none, because its label would run into the next one.
    public var months: [(week: Int, day: LocalDay)] {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        func month(_ week: Int) -> Int { calendar.component(.month, from: (first + week * 7).utcDate) }
        return (1..<max(weeks, 1)).filter { month($0) != month($0 - 1) }.map { ($0, first + $0 * 7) }
    }
}
