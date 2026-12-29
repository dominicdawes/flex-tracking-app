import FlexCore
import Foundation
import GRDB

/// Progress pictures live in the database, so an erase, a restore and an export
/// handle them all or not at all. The full picture is in a table of its own and
/// is read one at a time.
extension FlexStore {
    /// Pass a picture when it is new or replaced. Nil leaves the stored one as it is.
    public func save(_ entry: ProgressEntry, picture: Data? = nil) throws {
        try writer.write { try $0.write(ProgressRecord(entry: entry, picture: picture)) }
    }

    /// Newest first, with their small pictures.
    public func progressEntries() throws -> [ProgressEntry] {
        try writer.read { try $0.progressEntries() }
    }

    public func progressPicture(_ id: UUID) throws -> Data? {
        try writer.read { try $0.progressPicture(id) }
    }

    public func deleteProgress(_ id: UUID) throws {
        try writer.write { try $0.execute(sql: "DELETE FROM progress_entry WHERE id = ?", arguments: [id]) }
    }
}

extension Database {
    func write(_ record: ProgressRecord) throws {
        let entry = record.entry
        try upsert("progress_entry", [
            "id": entry.id, "date": entry.date.milliseconds, "kind": entry.kind.rawValue, "note": entry.note,
            "distance": entry.sprint?.distance.rawValue, "time": entry.sprint?.time,
        ])
        if let picture = record.picture, let thumbnail = entry.thumbnail {
            try upsert("progress_picture", ["id": entry.id, "thumbnail": thumbnail, "picture": picture])
        }
    }

    func progressEntries() throws -> [ProgressEntry] {
        try Row.fetchAll(self, sql: """
            SELECT progress_entry.*, progress_picture.thumbnail FROM progress_entry
            LEFT JOIN progress_picture ON progress_picture.id = progress_entry.id
            ORDER BY date DESC, progress_entry.id
            """).map { row in
            let distance: ProgressEntry.Distance? = try row.optional("distance")
            return ProgressEntry(
                id: row["id"], date: Date(milliseconds: row["date"]), kind: try row.value("kind"), note: row["note"],
                sprint: distance.map { ProgressEntry.Sprint(distance: $0, time: row["time"]) }, thumbnail: row["thumbnail"]
            )
        }
    }

    func progressPicture(_ id: UUID) throws -> Data? {
        try Data.fetchOne(self, sql: "SELECT picture FROM progress_picture WHERE id = ?", arguments: [id])
    }
}
