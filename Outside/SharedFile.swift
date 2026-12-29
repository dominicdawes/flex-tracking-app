import FlexCore
import Foundation

/// The small files that the app writes for its Home Screen widgets (rule 10).
/// Widgets never open the database.
enum SharedFile {
    /// The kinds of the two widgets.
    static let grid = "FLEXGrid", streak = "FLEXStreak"

    /// Nil when FLEX is not signed, as in some simulator builds.
    private static func file(_ name: String) -> URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: "group.com.dominicdawes.flex")?.appending(path: "\(name).json")
    }

    static func read<Value: Decodable>(_ name: String) -> Value? {
        file(name).flatMap { try? Data(contentsOf: $0) }.flatMap { try? JSONDecoder().decode(Value.self, from: $0) }
    }

    /// Returns whether the widget has something new to show.
    static func write<Value: Codable & Equatable>(_ value: Value, as name: String) -> Bool {
        let old: Value? = read(name)
        guard let file = file(name), value != old, let data = try? JSONEncoder().encode(value) else { return false }
        return (try? data.write(to: file, options: .atomic)) != nil
    }
}
