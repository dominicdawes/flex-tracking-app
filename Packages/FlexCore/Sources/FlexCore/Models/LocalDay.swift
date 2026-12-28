import Foundation

/// A calendar day counted from January 1, 1970 on the user's own clock. Counting
/// days, not hours, keeps daylight saving changes out of every calculation.
public struct LocalDay: Codable, Hashable, Comparable, Sendable {
    public var number: Int

    public init(number: Int) {
        self.number = number
    }

    public init(_ date: Date, in timeZone: TimeZone) {
        let local = date.timeIntervalSince1970 + Double(timeZone.secondsFromGMT(for: date))
        number = Int((local / 86_400).rounded(.down))
    }

    /// Midnight in UTC on this date. Only for showing the date, with a UTC format.
    public var utcDate: Date { Date(timeIntervalSince1970: Double(number) * 86_400) }

    /// 1 is Sunday and 7 is Saturday. Day 0 was a Thursday.
    public var weekday: Int {
        let offset = (number + 4) % 7
        return (offset < 0 ? offset + 7 : offset) + 1
    }

    public func weekStart(firstWeekday: Int) -> LocalDay {
        LocalDay(number: number - (weekday - firstWeekday + 7) % 7)
    }

    public static func < (a: LocalDay, b: LocalDay) -> Bool { a.number < b.number }
    public static func + (day: LocalDay, days: Int) -> LocalDay { LocalDay(number: day.number + days) }
    public static func - (day: LocalDay, days: Int) -> LocalDay { LocalDay(number: day.number - days) }
    public static func - (a: LocalDay, b: LocalDay) -> Int { a.number - b.number }
}
