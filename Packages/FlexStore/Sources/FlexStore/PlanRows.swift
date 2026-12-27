import FlexCore
import Foundation
import GRDB

// Reading and writing workouts, routines and programs. Saving a template rewrites
// its children, which is safe because sessions hold copies and never point at them.

extension Database {
    func write(_ workout: Workout) throws {
        try upsert("workout", ["id": workout.id, "name": workout.name, "notes": workout.notes])
        try execute(sql: "DELETE FROM block WHERE workout_id = ?", arguments: [workout.id])
        for (index, block) in workout.blocks.enumerated() {
            try insert("block", [
                "id": block.id, "workout_id": workout.id, "position": position(index),
                "type": block.type.rawValue, "rounds": block.rounds,
                "work_seconds": block.workSeconds, "rest_seconds": block.restSeconds,
            ])
            for (index, exercise) in block.exercises.enumerated() {
                try insert("block_exercise", [
                    "id": exercise.id, "block_id": block.id, "position": position(index),
                    "exercise_id": exercise.exerciseId, "equipment_id": exercise.equipmentId,
                ])
                for (index, target) in exercise.targets.enumerated() {
                    try insert("set_target", [
                        "id": target.id, "block_exercise_id": exercise.id, "position": position(index),
                        "type": target.type.rawValue, "reps": target.reps, "load": target.load?.hundredths,
                        "unit": target.load?.unit.rawValue, "rpe": target.rpe,
                        "seconds": target.seconds, "meters": target.meters,
                    ])
                }
            }
        }
    }

    func workouts() throws -> [Workout] {
        let targets = try children("SELECT * FROM set_target ORDER BY position", of: "block_exercise_id") { row in
            SetTarget(
                id: row["id"], type: try row.value("type"), reps: row["reps"], load: try row.weight("load"),
                rpe: row["rpe"], seconds: row["seconds"], meters: row["meters"]
            )
        }
        let exercises = try children("SELECT * FROM block_exercise ORDER BY position", of: "block_id") { row in
            BlockExercise(
                id: row["id"], exerciseId: row["exercise_id"], equipmentId: row["equipment_id"],
                targets: targets[row["id"]] ?? []
            )
        }
        let blocks = try children("SELECT * FROM block ORDER BY position", of: "workout_id") { row in
            Block(
                id: row["id"], type: try row.value("type"), rounds: row["rounds"],
                workSeconds: row["work_seconds"], restSeconds: row["rest_seconds"],
                exercises: exercises[row["id"]] ?? []
            )
        }
        return try Row.fetchAll(self, sql: "SELECT * FROM workout ORDER BY name COLLATE NOCASE, id").map { row in
            Workout(id: row["id"], name: row["name"], notes: row["notes"], blocks: blocks[row["id"]] ?? [])
        }
    }

    func write(_ routine: Routine) throws {
        if routine.isActive {
            try execute(sql: "UPDATE routine SET is_active = 0 WHERE is_active AND id <> ?", arguments: [routine.id])
        }
        try upsert("routine", [
            "id": routine.id, "name": routine.name, "is_active": routine.isActive,
            "source_preset": routine.sourcePreset, "is_adjusted": routine.isAdjusted,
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
                isAdjusted: row["is_adjusted"], days: days[row["id"]] ?? []
            )
        }
    }

    func write(_ program: Program) throws {
        try upsert("program", [
            "id": program.id, "name": program.name, "target_date": program.targetDate?.milliseconds,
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
                id: row["id"], name: row["name"], targetDate: row.date("target_date"), phases: phases[row["id"]] ?? []
            )
        }
    }
}
