import GRDB

/// Migrations only move forward. Never edit one that has shipped: add another.
enum Schema {
    static var migrator: DatabaseMigrator {
        var migrator = DatabaseMigrator()
        migrator.registerMigration("v1") { db in try db.execute(sql: v1) }
        return migrator
    }

    /// Ids are UUID blobs, dates are whole milliseconds since 1970 in UTC, and
    /// weights are hundredths of the unit beside them. Positions are spaced out
    /// so that a drag changes one row.
    private static let v1 = """
        CREATE TABLE exercise (
            id BLOB PRIMARY KEY NOT NULL,
            name TEXT NOT NULL,
            category TEXT NOT NULL,
            pattern TEXT,
            default_equipment TEXT NOT NULL,
            is_custom INTEGER NOT NULL,
            archived_at INTEGER
        );
        CREATE INDEX exercise_name ON exercise(name COLLATE NOCASE);

        CREATE TABLE exercise_muscle (
            exercise_id BLOB NOT NULL REFERENCES exercise(id) ON DELETE CASCADE,
            position INTEGER NOT NULL,
            muscle TEXT NOT NULL,
            role TEXT NOT NULL CHECK (role IN ('primary', 'secondary')),
            PRIMARY KEY (exercise_id, muscle)
        );
        CREATE INDEX exercise_muscle_muscle ON exercise_muscle(muscle);

        CREATE TABLE exercise_alternate (
            exercise_id BLOB NOT NULL REFERENCES exercise(id) ON DELETE CASCADE,
            alternate_id BLOB NOT NULL REFERENCES exercise(id) ON DELETE CASCADE DEFERRABLE INITIALLY DEFERRED,
            position INTEGER NOT NULL,
            PRIMARY KEY (exercise_id, alternate_id)
        );
        CREATE INDEX exercise_alternate_alternate ON exercise_alternate(alternate_id);

        CREATE TABLE equipment (
            id BLOB PRIMARY KEY NOT NULL,
            kind TEXT NOT NULL,
            brand TEXT,
            name TEXT NOT NULL,
            base_weight INTEGER,
            unit TEXT,
            archived_at INTEGER,
            CHECK ((base_weight IS NULL) = (unit IS NULL))
        );

        CREATE TABLE workout (
            id BLOB PRIMARY KEY NOT NULL,
            name TEXT NOT NULL,
            notes TEXT NOT NULL
        );

        CREATE TABLE block (
            id BLOB PRIMARY KEY NOT NULL,
            workout_id BLOB NOT NULL REFERENCES workout(id) ON DELETE CASCADE,
            position INTEGER NOT NULL,
            type TEXT NOT NULL,
            rounds INTEGER NOT NULL,
            work_seconds INTEGER,
            rest_seconds INTEGER
        );
        CREATE INDEX block_workout ON block(workout_id, position);

        CREATE TABLE block_exercise (
            id BLOB PRIMARY KEY NOT NULL,
            block_id BLOB NOT NULL REFERENCES block(id) ON DELETE CASCADE,
            position INTEGER NOT NULL,
            exercise_id BLOB NOT NULL REFERENCES exercise(id),
            equipment_id BLOB REFERENCES equipment(id)
        );
        CREATE INDEX block_exercise_block ON block_exercise(block_id, position);
        CREATE INDEX block_exercise_exercise ON block_exercise(exercise_id);
        CREATE INDEX block_exercise_equipment ON block_exercise(equipment_id);

        CREATE TABLE set_target (
            id BLOB PRIMARY KEY NOT NULL,
            block_exercise_id BLOB NOT NULL REFERENCES block_exercise(id) ON DELETE CASCADE,
            position INTEGER NOT NULL,
            type TEXT NOT NULL,
            reps INTEGER,
            load INTEGER,
            unit TEXT,
            rpe REAL,
            seconds INTEGER,
            meters REAL,
            CHECK ((load IS NULL) = (unit IS NULL))
        );
        CREATE INDEX set_target_block_exercise ON set_target(block_exercise_id, position);

        CREATE TABLE routine (
            id BLOB PRIMARY KEY NOT NULL,
            name TEXT NOT NULL,
            is_active INTEGER NOT NULL,
            source_preset TEXT,
            is_adjusted INTEGER NOT NULL
        );
        CREATE UNIQUE INDEX routine_one_active ON routine(is_active) WHERE is_active;

        CREATE TABLE routine_day (
            id BLOB PRIMARY KEY NOT NULL,
            routine_id BLOB NOT NULL REFERENCES routine(id) ON DELETE CASCADE,
            position INTEGER NOT NULL,
            weekday INTEGER NOT NULL CHECK (weekday BETWEEN 1 AND 7),
            workout_id BLOB NOT NULL REFERENCES workout(id) ON DELETE CASCADE
        );
        CREATE INDEX routine_day_routine ON routine_day(routine_id, position);
        CREATE INDEX routine_day_workout ON routine_day(workout_id);

        CREATE TABLE program (
            id BLOB PRIMARY KEY NOT NULL,
            name TEXT NOT NULL,
            target_date INTEGER
        );

        CREATE TABLE program_phase (
            id BLOB PRIMARY KEY NOT NULL,
            program_id BLOB NOT NULL REFERENCES program(id) ON DELETE CASCADE,
            position INTEGER NOT NULL,
            type TEXT NOT NULL
        );
        CREATE INDEX program_phase_program ON program_phase(program_id, position);

        CREATE TABLE program_week (
            id BLOB PRIMARY KEY NOT NULL,
            phase_id BLOB NOT NULL REFERENCES program_phase(id) ON DELETE CASCADE,
            position INTEGER NOT NULL,
            number INTEGER NOT NULL,
            routine_id BLOB REFERENCES routine(id) ON DELETE SET NULL
        );
        CREATE INDEX program_week_phase ON program_week(phase_id, position);
        CREATE INDEX program_week_routine ON program_week(routine_id);

        CREATE TABLE session (
            id BLOB PRIMARY KEY NOT NULL,
            workout_id BLOB REFERENCES workout(id) ON DELETE SET NULL,
            name TEXT NOT NULL,
            start INTEGER NOT NULL,
            end INTEGER,
            pauses TEXT NOT NULL,
            time_zone TEXT NOT NULL,
            local_day INTEGER NOT NULL,
            owner TEXT NOT NULL,
            rpe REAL,
            notes TEXT NOT NULL,
            revision INTEGER NOT NULL
        );
        CREATE INDEX session_start ON session(start);
        CREATE INDEX session_local_day ON session(local_day);
        CREATE INDEX session_workout ON session(workout_id);

        CREATE TABLE session_block (
            id BLOB PRIMARY KEY NOT NULL,
            session_id BLOB NOT NULL REFERENCES session(id) ON DELETE CASCADE,
            position INTEGER NOT NULL,
            type TEXT NOT NULL,
            rounds INTEGER NOT NULL,
            work_seconds INTEGER,
            rest_seconds INTEGER
        );
        CREATE INDEX session_block_session ON session_block(session_id, position);

        CREATE TABLE session_exercise (
            id BLOB PRIMARY KEY NOT NULL,
            block_id BLOB NOT NULL REFERENCES session_block(id) ON DELETE CASCADE,
            position INTEGER NOT NULL,
            exercise_id BLOB REFERENCES exercise(id) ON DELETE SET NULL,
            name TEXT NOT NULL,
            equipment_name TEXT,
            base_weight INTEGER,
            unit TEXT,
            targets TEXT NOT NULL,
            note TEXT NOT NULL,
            CHECK ((base_weight IS NULL) = (unit IS NULL))
        );
        CREATE INDEX session_exercise_block ON session_exercise(block_id, position);
        CREATE INDEX session_exercise_exercise ON session_exercise(exercise_id);

        CREATE TABLE session_exercise_muscle (
            session_exercise_id BLOB NOT NULL REFERENCES session_exercise(id) ON DELETE CASCADE,
            position INTEGER NOT NULL,
            muscle TEXT NOT NULL,
            role TEXT NOT NULL CHECK (role IN ('primary', 'secondary')),
            PRIMARY KEY (session_exercise_id, muscle)
        );

        CREATE TABLE set_log (
            id BLOB PRIMARY KEY NOT NULL,
            session_exercise_id BLOB NOT NULL REFERENCES session_exercise(id) ON DELETE CASCADE,
            position INTEGER NOT NULL,
            type TEXT NOT NULL,
            load INTEGER,
            unit TEXT,
            load_parts TEXT,
            reps INTEGER,
            seconds INTEGER,
            meters REAL,
            rpe REAL,
            rest_seconds INTEGER,
            completed_at INTEGER NOT NULL,
            note TEXT NOT NULL,
            revision INTEGER NOT NULL,
            CHECK ((load IS NULL) = (unit IS NULL))
        );
        CREATE INDEX set_log_session_exercise ON set_log(session_exercise_id, position);

        CREATE TABLE body_weight (
            id BLOB PRIMARY KEY NOT NULL,
            date INTEGER NOT NULL,
            value INTEGER NOT NULL,
            unit TEXT NOT NULL
        );
        CREATE INDEX body_weight_date ON body_weight(date);
        """
}
