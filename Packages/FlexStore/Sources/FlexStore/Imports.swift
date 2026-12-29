import FlexCore
import Foundation
import GRDB

/// One file from another app that was added to the history (S8).
public struct ImportBatch: Equatable, Identifiable, Sendable {
    public var id: UUID
    public var app: OldApp
    public var date: Date
    /// Workouts of this import that are still there.
    public var workouts: Int
}

extension FlexStore {
    /// Adds workouts from another app, all or none. Ones that are here already
    /// are left alone, so the same file twice adds nothing. Returns nil then.
    public func add(
        _ sessions: [Session], from app: OldApp, exercises: [Exercise] = [], picks: [String: UUID] = [:], at date: Date = .now
    ) throws -> ImportBatch? {
        try writer.write { db in
            let known = Set(try UUID.fetchAll(db, sql: "SELECT id FROM session"))
            let new = sessions.filter { !known.contains($0.id) }
            guard !new.isEmpty else { return nil }
            let batch = ImportBatch(id: UUID(), app: app, date: Date(milliseconds: date.milliseconds), workouts: new.count)
            try db.execute(sql: "INSERT INTO import_batch (id, app, imported_at) VALUES (?, ?, ?)", arguments: [batch.id, app.rawValue, date.milliseconds])
            let used = Set(new.flatMap(\.blocks).flatMap(\.exercises).compactMap(\.exerciseId))
            for exercise in exercises where used.contains(exercise.id) {
                try db.write(exercise)
                try db.execute(sql: "INSERT INTO import_item (batch_id, item_id, is_exercise) VALUES (?, ?, 1)", arguments: [batch.id, exercise.id])
            }
            for session in new {
                try db.write(session)
                try db.execute(sql: "INSERT INTO import_item (batch_id, item_id, is_exercise) VALUES (?, ?, 0)", arguments: [batch.id, session.id])
            }
            for (name, id) in picks where used.contains(id) {
                try db.execute(sql: "INSERT OR REPLACE INTO import_pick (name, exercise_id) VALUES (?, ?)", arguments: [name.lowercased(), id])
            }
            return batch
        }
    }

    /// Newest first. An import whose workouts are all gone is not listed.
    public func imports() throws -> [ImportBatch] {
        try writer.read { db in
            try Row.fetchAll(db, sql: """
                SELECT import_batch.id, app, imported_at, COUNT(*) AS workouts FROM import_batch
                JOIN import_item ON batch_id = import_batch.id JOIN session ON session.id = item_id
                GROUP BY import_batch.id ORDER BY imported_at DESC, import_batch.id
                """).map { ImportBatch(id: $0["id"], app: try $0.value("app"), date: Date(milliseconds: $0["imported_at"]), workouts: $0["workouts"]) }
        }
    }

    /// Takes out an import's workouts, and the exercises it made that nothing else uses.
    public func undoImport(_ id: UUID) throws {
        try writer.write { db in
            try db.execute(sql: "DELETE FROM session WHERE id IN (SELECT item_id FROM import_item WHERE batch_id = ? AND is_exercise = 0)", arguments: [id])
            try db.execute(sql: """
                DELETE FROM exercise WHERE id IN (SELECT item_id FROM import_item WHERE batch_id = ? AND is_exercise = 1)
                    AND id NOT IN (SELECT exercise_id FROM session_exercise WHERE exercise_id IS NOT NULL)
                    AND id NOT IN (SELECT exercise_id FROM block_exercise)
                    AND id NOT IN (SELECT backup_exercise_id FROM block_exercise WHERE backup_exercise_id IS NOT NULL)
                """, arguments: [id])
            try db.execute(sql: "DELETE FROM import_batch WHERE id = ?", arguments: [id])
        }
    }

    /// The exercise the user picked for each name in earlier imports.
    public func importPicks() throws -> [String: UUID] {
        try writer.read { db in
            Dictionary(try Row.fetchAll(db, sql: "SELECT name, exercise_id FROM import_pick").map { ($0["name"] as String, $0["exercise_id"] as UUID) }) { first, _ in first }
        }
    }
}
