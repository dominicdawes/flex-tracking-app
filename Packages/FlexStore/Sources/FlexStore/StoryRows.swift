import FlexCore
import Foundation
import GRDB

/// Shared pictures live in the database, like progress pictures, and go with their workout.
extension FlexStore {
    /// Returns false when the workout is not in the history, and then keeps nothing.
    @discardableResult
    public func save(_ story: StoryRecord) throws -> Bool {
        try writer.write { db in
            guard try Bool.fetchOne(db, sql: "SELECT EXISTS (SELECT 1 FROM session WHERE id = ?)", arguments: [story.id]) == true else { return false }
            try db.write(story)
            return true
        }
    }

    /// The small picture of each day. With two workouts on a day, the one shared last.
    public func storyThumbnails(from first: LocalDay, through last: LocalDay) throws -> [LocalDay: Data] {
        try writer.read { db in
            let rows = try Row.fetchAll(db, sql: """
                SELECT local_day, thumbnail FROM story JOIN session ON session.id = story.id
                WHERE local_day BETWEEN ? AND ? ORDER BY date
                """, arguments: [first.number, last.number])
            return Dictionary(rows.map { (LocalDay(number: $0["local_day"]), $0["thumbnail"] as Data) }) { _, newer in newer }
        }
    }

    /// The shared picture of one workout.
    public func story(_ sessionId: UUID) throws -> StoryRecord? {
        try writer.read { try $0.stories(where: "id = ?", [sessionId]).first }
    }

    public func deleteStory(_ sessionId: UUID) throws {
        try writer.write { try $0.execute(sql: "DELETE FROM story WHERE id = ?", arguments: [sessionId]) }
    }
}

extension Database {
    func write(_ story: StoryRecord) throws {
        try upsert("story", ["id": story.id, "date": story.date.milliseconds, "thumbnail": story.thumbnail, "picture": story.picture])
    }

    func stories(where condition: String = "TRUE", _ arguments: StatementArguments = []) throws -> [StoryRecord] {
        try Row.fetchAll(self, sql: "SELECT * FROM story WHERE \(condition) ORDER BY date, id", arguments: arguments).map { row in
            StoryRecord(id: row["id"], date: Date(milliseconds: row["date"]), thumbnail: row["thumbnail"], picture: row["picture"])
        }
    }
}
