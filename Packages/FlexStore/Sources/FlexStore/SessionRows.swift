import FlexCore
import Foundation
import GRDB

// Reading and writing sessions and their sets.

extension Database {
    func write(_ session: Session) throws {
        try upsert("session", [
            "id": session.id, "workout_id": try known(session.workoutId, in: "workout"), "name": session.name,
            "start": session.start.milliseconds, "end": session.end?.milliseconds,
            "pauses": try JSONColumn.listText(session.pauses), "time_zone": session.timeZone,
            "local_day": session.localDay.number, "owner": session.owner.rawValue,
            "gym_id": try known(session.gymId, in: "gym"), "gym_name": session.gymName, "rpe": session.rpe, "activity": session.activity?.rawValue,
            "notes": session.notes, "revision": session.revision,
        ])
        try execute(sql: "DELETE FROM session_block WHERE session_id = ?", arguments: [session.id])
        for (index, block) in session.blocks.enumerated() {
            try insert("session_block", [
                "id": block.id, "session_id": session.id, "position": position(index),
                "type": block.type.rawValue, "rounds": block.rounds,
                "work_seconds": block.workSeconds, "rest_seconds": block.restSeconds, "break_seconds": block.breakSeconds,
                "options": try JSONColumn.optionsText(block.options),
            ])
            for (index, exercise) in block.exercises.enumerated() {
                try insert("session_exercise", [
                    "id": exercise.id, "block_id": block.id, "position": position(index),
                    "exercise_id": try known(exercise.exerciseId, in: "exercise"), "name": exercise.name,
                    "equipment_id": try known(exercise.equipmentId, in: "equipment"), "equipment_name": exercise.equipmentName,
                    "base_weight": exercise.equipmentBaseWeight?.hundredths,
                    "unit": exercise.equipmentBaseWeight?.unit.rawValue,
                    "backup_exercise_id": try known(exercise.backupExerciseId, in: "exercise"), "goal": exercise.goal, "reason": exercise.reason,
                    "targets": try JSONColumn.listText(exercise.targets), "note": exercise.note,
                ])
                for (index, use) in exercise.muscles.enumerated() {
                    try insert("session_exercise_muscle", [
                        "session_exercise_id": exercise.id, "position": position(index),
                        "muscle": use.muscle.rawValue, "role": use.role.rawValue,
                        "parts": try use.parts.isEmpty ? nil : JSONColumn.text(use.parts),
                    ])
                }
                for (index, set) in exercise.sets.enumerated() {
                    try write(set, in: exercise.id, at: position(index))
                }
            }
        }
    }

    /// The id if this device has it. A session may point at something that was
    /// deleted while it ran, or that the other device never had. Its copies of
    /// names, muscles and weights stay either way.
    private func known(_ id: UUID?, in table: String) throws -> UUID? {
        guard let id else { return nil }
        return try Bool.fetchOne(cachedStatement(sql: "SELECT 1 FROM \(table) WHERE id = ?"), arguments: [id]) == nil ? nil : id
    }

    func write(_ set: SetLog, in sessionExerciseId: UUID, at position: Int) throws {
        try upsert("set_log", [
            "id": set.id, "session_exercise_id": sessionExerciseId, "position": position,
            "type": set.type.rawValue, "load": set.load?.total.hundredths, "unit": set.load?.total.unit.rawValue,
            "load_parts": try set.load?.parts.map(JSONColumn.text), "reps": set.reps,
            "left_reps": set.leftReps, "seconds": set.seconds, "tenths": set.tenths,
            "meters": set.meters, "calories": set.calories, "watts": set.watts, "rpe": set.rpe, "rest_seconds": set.restSeconds,
            "completed_at": set.completedAt.milliseconds, "note": set.note, "revision": set.revision,
        ])
    }

    /// `condition` filters the `session` table. Oldest first.
    func sessions(where condition: String = "TRUE", _ arguments: StatementArguments = []) throws -> [Session] {
        let blockFilter = "session_id IN (SELECT id FROM session WHERE \(condition))"
        let exerciseFilter = "block_id IN (SELECT id FROM session_block WHERE \(blockFilter))"
        let setFilter = "session_exercise_id IN (SELECT id FROM session_exercise WHERE \(exerciseFilter))"

        let sets = try children(
            "SELECT * FROM set_log WHERE \(setFilter) ORDER BY position", arguments, of: "session_exercise_id"
        ) { row in
            var load = try row.weight("load").map(Load.init)
            load?.parts = try (row["load_parts"] as String?).map { try JSONColumn.value($0) }
            return SetLog(
                id: row["id"], type: try row.value("type"), load: load, reps: row["reps"], leftReps: row["left_reps"],
                seconds: row["seconds"], tenths: row["tenths"], meters: row["meters"],
                calories: row["calories"], watts: row["watts"], rpe: row["rpe"], restSeconds: row["rest_seconds"],
                completedAt: Date(milliseconds: row["completed_at"]), note: row["note"], revision: row["revision"]
            )
        }
        let muscles = try children(
            "SELECT * FROM session_exercise_muscle WHERE \(setFilter) ORDER BY position",
            arguments, of: "session_exercise_id"
        ) { row in
            MuscleUse(
                try row.value("muscle"), try row.value("role"),
                parts: try (row["parts"] as String?).map { try JSONColumn.value($0) } ?? []
            )
        }
        let exercises = try children(
            "SELECT * FROM session_exercise WHERE \(exerciseFilter) ORDER BY position", arguments, of: "block_id"
        ) { row in
            SessionExercise(
                id: row["id"], exerciseId: row["exercise_id"], name: row["name"], muscles: muscles[row["id"]] ?? [],
                equipmentId: row["equipment_id"], equipmentName: row["equipment_name"], equipmentBaseWeight: try row.weight("base_weight"),
                backupExerciseId: row["backup_exercise_id"], goal: row["goal"], reason: row["reason"],
                targets: try JSONColumn.list(row["targets"]), note: row["note"], sets: sets[row["id"]] ?? []
            )
        }
        let blocks = try children(
            "SELECT * FROM session_block WHERE \(blockFilter) ORDER BY position", arguments, of: "session_id"
        ) { row in
            SessionBlock(
                id: row["id"], type: try row.value("type"), rounds: row["rounds"],
                workSeconds: row["work_seconds"], restSeconds: row["rest_seconds"], breakSeconds: row["break_seconds"],
                options: try JSONColumn.options(row["options"]), exercises: exercises[row["id"]] ?? []
            )
        }
        return try Row.fetchAll(
            self, sql: "SELECT * FROM session WHERE \(condition) ORDER BY start, id", arguments: arguments
        ).map { row in
            Session(
                id: row["id"], workoutId: row["workout_id"], name: row["name"],
                start: Date(milliseconds: row["start"]), end: row.date("end"),
                pauses: try JSONColumn.list(row["pauses"]), timeZone: row["time_zone"],
                owner: try row.value("owner"), gymId: row["gym_id"], gymName: row["gym_name"], rpe: row["rpe"],
                activity: try row.optional("activity"), notes: row["notes"],
                revision: row["revision"], blocks: blocks[row["id"]] ?? []
            )
        }
    }
}
