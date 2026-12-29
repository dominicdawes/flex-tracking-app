import FlexCore
import Foundation
import GRDB

/// Reads for Dash, charts and streaks. Totals are added up in SQL, so years of
/// history stay fast.
extension FlexStore {
    private static let joins = """
        JOIN session_block ON session_block.session_id = session.id
        JOIN session_exercise ON session_exercise.block_id = session_block.id
        JOIN set_log ON set_log.session_exercise_id = session_exercise.id
        """
    private static let kilograms = "set_log.load / 100.0 * CASE set_log.unit WHEN 'lb' THEN 0.45359237 ELSE 1 END"

    /// Every set of an exercise except warm-ups, oldest first (M3).
    public func exerciseSets(_ id: UUID, before date: Date? = nil) throws -> [ExerciseSet] {
        try writer.read { db in
            try Row.fetchAll(db, sql: """
                SELECT local_day, \(Self.kilograms) AS kilograms, reps, seconds FROM session \(Self.joins)
                WHERE exercise_id = ? AND end IS NOT NULL AND set_log.type <> 'warmUp' AND session.start < ? ORDER BY session.start, completed_at
                """, arguments: [id, date?.milliseconds ?? Int64.max]).map {
                ExerciseSet(day: LocalDay(number: $0["local_day"]), kilograms: $0["kilograms"], reps: $0["reps"], seconds: $0["seconds"])
            }
        }
    }

    /// Finished workouts with this exercise and what was logged, newest first (N4).
    public func exerciseHistory(_ id: UUID, skip: Int = 0, limit: Int = 20) throws -> [ExerciseVisit] {
        try writer.read { db in
            let ids = try UUID.fetchAll(db, sql: """
                SELECT id FROM session WHERE end IS NOT NULL AND id IN (
                    SELECT session_id FROM session_block
                    JOIN session_exercise ON session_exercise.block_id = session_block.id
                    WHERE exercise_id = ? AND EXISTS (SELECT 1 FROM set_log WHERE session_exercise_id = session_exercise.id)
                ) ORDER BY start DESC, id LIMIT ? OFFSET ?
                """, arguments: [id, limit, skip])
            guard !ids.isEmpty else { return [] }
            let marks = Array(repeating: "?", count: ids.count).joined(separator: ", ")
            let sessions = Dictionary(uniqueKeysWithValues: try db.sessions(where: "id IN (\(marks))", StatementArguments(ids)).map { ($0.id, $0) })
            return ids.compactMap { sessions[$0] }.map { ExerciseVisit($0, exerciseId: id) }
        }
    }

    /// Working sets since `first`, with the muscles they worked.
    public func datedSets(from first: LocalDay) throws -> [DatedSet] {
        try sessions(from: first, through: LocalDay(number: 1_000_000)).filter { $0.end != nil }.flatMap { session in
            let day = session.localDay
            return session.workingSets.map { DatedSet(day: day, set: $0) }
        }
    }

    /// The newest day of each muscle, as a main or helping muscle. A trace of work does not count.
    public func lastTrained() throws -> [Muscle: LocalDay] {
        try writer.read { db in
            let rows = try Row.fetchAll(db, sql: """
                SELECT muscle, MAX(local_day) AS day FROM session
                JOIN session_block ON session_block.session_id = session.id
                JOIN session_exercise ON session_exercise.block_id = session_block.id
                JOIN session_exercise_muscle ON session_exercise_muscle.session_exercise_id = session_exercise.id
                WHERE end IS NOT NULL AND role <> 'auxiliary'
                    AND EXISTS (SELECT 1 FROM set_log WHERE session_exercise_id = session_exercise.id AND type <> 'warmUp')
                GROUP BY muscle
                """)
            return Dictionary(uniqueKeysWithValues: try rows.map { (try $0.value("muscle"), LocalDay(number: $0["day"])) })
        }
    }

    /// Kilograms ever lifted, without warm-ups (S41).
    public func totalKilograms() throws -> Double {
        try writer.read { db in
            try Double.fetchOne(db, sql: """
                SELECT SUM(\(Self.kilograms) * reps) FROM session \(Self.joins)
                WHERE end IS NOT NULL AND set_log.type <> 'warmUp' AND set_log.load > 0 AND reps > 0
                """) ?? 0
        }
    }

    /// The best estimated max of each exercise, heaviest first. Matches `Training.oneRepMax`.
    /// With a date, only from workouts that started before it.
    public func bestLifts(before date: Date? = nil, settings: TrainingSettings = .init()) throws -> [LiftBest] {
        try writer.read { db in
            try Row.fetchAll(db, sql: """
                SELECT exercise.id, exercise.name, MAX(\(Self.kilograms) * CASE reps WHEN 1 THEN 1 ELSE 1 + reps / 30.0 END) AS best
                FROM session \(Self.joins) JOIN exercise ON exercise.id = exercise_id
                WHERE end IS NOT NULL AND set_log.type <> 'warmUp' AND set_log.load > 0 AND reps BETWEEN 1 AND ? AND session.start < ?
                GROUP BY exercise.id ORDER BY best DESC, exercise.name
                """, arguments: [settings.maxRepsForOneRepMax, date?.milliseconds ?? Int64.max]).map { LiftBest(id: $0["id"], name: $0["name"], kilograms: $0["best"]) }
        }
    }
}
