import Foundation

/// The beeps before a timer changes: one a second, 3, 2 and 1 seconds before.
public enum Countdown {
    /// Leaves out beeps that have passed, such as when the user shortens a rest.
    public static func beeps(before end: Date, after now: Date) -> [Date] {
        [3, 2, 1].map { end.addingTimeInterval(-$0) }.filter { $0 > now }
    }
}
