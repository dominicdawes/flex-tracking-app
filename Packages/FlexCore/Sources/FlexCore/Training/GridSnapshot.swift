import Foundation

/// The small file that FLEX writes for the Home Screen grid (M9). Widgets never
/// open the database.
public struct GridSnapshot: Codable, Equatable, Sendable {
    /// Days trained, oldest first. Only the last year, so the file stays small.
    public var days: [LocalDay]
    public var firstWeekday: Int

    public init(days: some Sequence<LocalDay>, start: WeekStart, today: LocalDay) {
        self.days = days.filter { $0 > today - 371 && $0 <= today }.sorted()
        firstWeekday = start.weekday
    }

    public var start: WeekStart { firstWeekday == 2 ? .monday : .sunday }

    /// Days trained since the week began.
    public func thisWeek(on today: LocalDay) -> Int {
        let first = today.weekStart(firstWeekday: firstWeekday)
        return days.count { $0 >= first && $0 <= today }
    }
}
