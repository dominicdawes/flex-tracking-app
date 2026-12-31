import Foundation

/// The first day of the week, as the user chose it (S29). Raw values are saved.
public enum WeekStart: String, Codable, CaseIterable, Sendable {
    case sunday, monday

    /// What this iPhone's region uses. The few that start on Saturday get Sunday.
    public static var local: WeekStart { Calendar.current.firstWeekday == 2 ? .monday : .sunday }

    public var title: String { rawValue.capitalized }

    /// 1 is Sunday.
    public var weekday: Int { self == .sunday ? 1 : 2 }

    /// Seven weekdays from the first.
    public var weekdays: [Int] { (0..<7).map { (weekday - 1 + $0) % 7 + 1 } }
}
