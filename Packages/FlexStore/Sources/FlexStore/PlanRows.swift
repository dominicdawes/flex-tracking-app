import FlexCore
import Foundation
import GRDB

// Reading and writing workouts, routines and programs. Saving a template rewrites
// its children, which is safe because sessions hold copies and never point at them.

extension Database {
    func write(_ workout: Workout) throws {
        try upsert("workout", [
            "id": workout.id, "name": workout.name, "notes": workout.notes, "type": workout.type.rawValue,
            "activity": workout.activity?.rawValue,
            "gym_id": workout.gymId, "created_by": workout.createdBy.rawValue,
            "visibility": workout.visibility.rawValue, "favorited_at": workout.favoritedAt?.milliseconds,
            "received_at": workout.receivedAt?.milliseconds,
        ])
        try execute(sql: "DELETE FROM block WHERE workout_id = ?", arguments: [workout.id])
        for (index, block) in workout.blocks.enumerated() {
            try insert("block", [
                "id": block.id, "workout_id": workout.id, "position": position(index),
                "type": block.type.rawValue, "rounds": block.rounds,
                "work_seconds": block.workSeconds, "rest_seconds": block.restSeconds, "break_seconds": block.breakSeconds,
                "options": try JSONColumn.optionsText(block.options),
            ])
            for (index, exercise) in block.exercises.enumerated() {
                try insert("block_exercise", [
                    "id": exercise.id, "block_id": block.id, "position": position(index),
                    "exercise_id": exercise.exerciseId, "equipment_id": exercise.equipmentId,
                    "backup_exercise_id": exercise.backupExerciseId, "goal": exercise.goal,
                ])
                for (index, target) in exercise.targets.enumerated() {
                    try insert("set_target", [
                        "id": target.id, "block_exercise_id": exercise.id, "position": position(index),
                        "type": target.type.rawValue, "reps": target.reps, "load": target.load?.hundredths,
                        "unit": target.load?.unit.rawValue, "rpe": target.rpe,
                        "seconds": target.seconds, "meters": target.meters, "calories": target.calories,
                        "watts": target.watts, "easy_watts": target.easyWatts, "sides": target.sides, "rest_seconds": target.restSeconds,
                    ])
                }
            }
        }
    }

    func workouts() throws -> [Workout] {
        let targets = try children("SELECT * FROM set_target ORDER BY position", of: "block_exercise_id") { row in
            SetTarget(
                id: row["id"], type: try row.value("type"), reps: row["reps"], load: try row.weight("load"),
                rpe: row["rpe"], seconds: row["seconds"], meters: row["meters"], calories: row["calories"],
                watts: row["watts"], easyWatts: row["easy_watts"], sides: row["sides"],
                restSeconds: row["rest_seconds"]
            )
        }
        let exercises = try children("SELECT * FROM block_exercise ORDER BY position", of: "block_id") { row in
            BlockExercise(
                id: row["id"], exerciseId: row["exercise_id"], equipmentId: row["equipment_id"],
                backupExerciseId: row["backup_exercise_id"], goal: row["goal"], targets: targets[row["id"]] ?? []
            )
        }
        let blocks = try children("SELECT * FROM block ORDER BY position", of: "workout_id") { row in
            Block(
                id: row["id"], type: try row.value("type"), rounds: row["rounds"],
                workSeconds: row["work_seconds"], restSeconds: row["rest_seconds"], breakSeconds: row["break_seconds"],
                options: try JSONColumn.options(row["options"]), exercises: exercises[row["id"]] ?? []
            )
        }
        return try Row.fetchAll(self, sql: "SELECT * FROM workout ORDER BY name COLLATE NOCASE, id").map { row in
            Workout(
                id: row["id"], name: row["name"], notes: row["notes"], type: try row.value("type"),
                activity: try row.optional("activity"), gymId: row["gym_id"], createdBy: try row.value("created_by"),
                visibility: try row.value("visibility"), blocks: blocks[row["id"]] ?? [],
                favoritedAt: row.date("favorited_at"), receivedAt: row.date("received_at")
            )
        }
    }

    func write(_ routine: Routine) throws {
        if routine.isActive {
            try deactivateSchedules(except: routine.id)
        }
        try upsert("routine", [
            "id": routine.id, "name": routine.name, "is_active": routine.isActive,
            "source_preset": routine.sourcePreset, "is_adjusted": routine.isAdjusted,
            "details": routine.details, "created_by": routine.createdBy.rawValue,
            "visibility": routine.visibility.rawValue, "rotation": routine.rotation,
            "progression": try routine.progression.map { try JSONColumn.text($0) },
            "received_at": routine.receivedAt?.milliseconds,
        ])
        try execute(sql: "DELETE FROM routine_day WHERE routine_id = ?", arguments: [routine.id])
        for (index, day) in routine.days.enumerated() {
            try insert("routine_day", [
                "id": day.id, "routine_id": routine.id, "position": position(index),
                "weekday": day.weekday, "workout_id": day.workoutId,
            ])
        }
    }

    func routines() throws -> [Routine] {
        let days = try children("SELECT * FROM routine_day ORDER BY position", of: "routine_id") { row in
            RoutineDay(id: row["id"], weekday: row["weekday"], workoutId: row["workout_id"])
        }
        return try Row.fetchAll(self, sql: "SELECT * FROM routine ORDER BY name COLLATE NOCASE, id").map { row in
            Routine(
                id: row["id"], name: row["name"], isActive: row["is_active"], sourcePreset: row["source_preset"],
                isAdjusted: row["is_adjusted"], details: row["details"], createdBy: try row.value("created_by"),
                visibility: try row.value("visibility"), days: days[row["id"]] ?? [], rotation: row["rotation"],
                progression: try (row["progression"] as String?).map { try JSONColumn.value($0) },
                receivedAt: row.date("received_at")
            )
        }
    }

    func write(_ move: PlanMove) throws {
        try upsert("plan_move", ["id": move.id, "workout_id": move.workoutId, "from_day": move.from.number, "to_day": move.to.number])
    }

    func moves() throws -> [PlanMove] {
        try Row.fetchAll(self, sql: "SELECT * FROM plan_move ORDER BY from_day, to_day, id").map { row in
            PlanMove(id: row["id"], workoutId: row["workout_id"], from: LocalDay(number: row["from_day"]), to: LocalDay(number: row["to_day"]))
        }
    }

    /// The plans of the newest finished workouts, oldest first. A rotation goes on from them.
    func finishedWorkoutIds(limit: Int = 60) throws -> [UUID] {
        try UUID.fetchAll(self, sql: """
            SELECT workout_id FROM session WHERE end IS NOT NULL AND workout_id IS NOT NULL ORDER BY start DESC, id LIMIT ?
            """, arguments: [limit]).reversed()
    }

    /// Only one routine or program is active at a time.
    private func deactivateSchedules(except id: UUID) throws {
        for table in ["routine", "program"] {
            try execute(sql: "UPDATE \(table) SET is_active = 0 WHERE is_active AND id <> ?", arguments: [id])
        }
    }

    func write(_ program: Program) throws {
        if program.isActive {
            try deactivateSchedules(except: program.id)
        }
        try upsert("program", [
            "id": program.id, "name": program.name, "details": program.details, "is_active": program.isActive,
            "source_preset": program.sourcePreset, "created_by": program.createdBy.rawValue,
            "visibility": program.visibility.rawValue, "start_date": program.startDate?.milliseconds,
            "target_date": program.targetDate?.milliseconds, "received_at": program.receivedAt?.milliseconds,
        ])
        try execute(sql: "DELETE FROM program_phase WHERE program_id = ?", arguments: [program.id])
        for (index, phase) in program.phases.enumerated() {
            try insert("program_phase", [
                "id": phase.id, "program_id": program.id, "position": position(index), "type": phase.type.rawValue,
            ])
            for (index, week) in phase.weeks.enumerated() {
                try insert("program_week", [
                    "id": week.id, "phase_id": phase.id, "position": position(index),
                    "number": week.number, "routine_id": week.routineId,
                ])
            }
        }
    }

    func programs() throws -> [Program] {
        let weeks = try children("SELECT * FROM program_week ORDER BY position", of: "phase_id") { row in
            ProgramWeek(id: row["id"], number: row["number"], routineId: row["routine_id"])
        }
        let phases = try children("SELECT * FROM program_phase ORDER BY position", of: "program_id") { row in
            ProgramPhase(id: row["id"], type: try row.value("type"), weeks: weeks[row["id"]] ?? [])
        }
        return try Row.fetchAll(self, sql: "SELECT * FROM program ORDER BY name COLLATE NOCASE, id").map { row in
            Program(
                id: row["id"], name: row["name"], details: row["details"], isActive: row["is_active"],
                sourcePreset: row["source_preset"], createdBy: try row.value("created_by"),
                visibility: try row.value("visibility"), startDate: row.date("start_date"),
                targetDate: row.date("target_date"), phases: phases[row["id"]] ?? [], receivedAt: row.date("received_at")
            )
        }
    }
}

// Progression rules (S39)

extension Database {
    /// The newest finished workouts where this exercise was logged, newest first.
    func newestSessions(with exerciseId: UUID, before date: Date, limit: Int) throws -> [UUID] {
        try UUID.fetchAll(self, sql: """
            SELECT session.id FROM session_exercise
            JOIN session_block ON session_block.id = session_exercise.block_id
            JOIN session ON session.id = session_block.session_id
            WHERE exercise_id = ? AND end IS NOT NULL AND start < ?
                AND EXISTS (SELECT 1 FROM set_log WHERE session_exercise_id = session_exercise.id)
            GROUP BY session.id ORDER BY start DESC, session.id LIMIT ?
            """, arguments: [exerciseId, date.milliseconds, limit])
    }

    /// Sets the targets of a workout that is about to start. An exercise's own rule wins over the routine's.
    func progress(_ session: inout Session, exercises: [UUID: Exercise], equipment: [UUID: Equipment], gear: GymGear?) throws {
        let plan = try routines().filter { routine in routine.progression != nil && routine.days.contains { $0.workoutId == session.workoutId } }
        let shared = (plan.first(where: \.isActive) ?? plan.first)?.progression
        var rules: [UUID: ProgressionRule] = [:]
        for id in session.blocks.flatMap(\.exercises).compactMap(\.exerciseId) { rules[id] = exercises[id]?.progression ?? shared }
        guard !rules.isEmpty else { return }
        // Two workouts can share an exercise, so look further back than the three that make a stall.
        let ids = Set(try rules.keys.flatMap { try newestSessions(with: $0, before: session.start, limit: 8) })
        let marks = Array(repeating: "?", count: ids.count).joined(separator: ", ")
        let past = ids.isEmpty ? [] : try sessions(where: "id IN (\(marks))", StatementArguments(Array(ids))).sorted { $0.start > $1.start }
        session.progress(rules: rules, past: past) { exercise in
            let last = past.lazy.flatMap(\.blocks).flatMap(\.exercises).first { $0.exerciseId == exercise.exerciseId && $0.equipmentId == exercise.equipmentId }?.sets.last?.load
            let kind = exercise.exerciseId.flatMap { exercises[$0] }?.defaultEquipment ?? .other
            return LoadSetup(kind: kind, unit: last?.total.unit ?? .lb, base: exercise.equipmentBaseWeight, last: last)
                .fitted(to: gear, stack: exercise.equipmentId.flatMap { equipment[$0] }?.stack)
        }
    }
}
