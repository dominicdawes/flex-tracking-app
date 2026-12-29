import FlexCore
import Foundation

/// The small file that the Watch app writes for its complications. They never
/// open the database.
enum Glance {
    private static let group = "group.com.dominicdawes.flex"

    /// Nil when the app is not signed, as in most simulator builds.
    private static var file: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group)?.appending(path: "week.json")
    }

    static func read() -> WeekAhead? {
        file.flatMap { try? Data(contentsOf: $0) }.flatMap { try? JSONDecoder().decode(WeekAhead.self, from: $0) }
    }

    /// Returns whether the watch face has something new to show.
    static func write(_ week: WeekAhead) -> Bool {
        guard let file, week != read(), let data = try? JSONEncoder().encode(week) else { return false }
        return (try? data.write(to: file, options: .atomic)) != nil
    }
}
