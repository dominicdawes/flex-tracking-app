import GRDB

/// Migrations only move forward. Never edit one that has shipped: add another.
enum Schema {
    static var migrator: DatabaseMigrator {
        var migrator = DatabaseMigrator()
        migrator.registerMigration("v1") { db in try db.execute(sql: v1) }
        migrator.registerMigration("v2") { db in try db.execute(sql: v2) }
        migrator.registerMigration("v3") { db in try db.execute(sql: v3) }
        migrator.registerMigration("v4") { db in try db.execute(sql: v4) }
        migrator.registerMigration("v5") { db in try db.execute(sql: v5) }
        migrator.registerMigration("v6") { db in try db.execute(sql: v6) }
        migrator.registerMigration("v7") { db in try db.execute(sql: v7) }
        migrator.registerMigration("v8") { db in try db.execute(sql: v8) }
        migrator.registerMigration("v9") { db in try db.execute(sql: v9) }
        migrator.registerMigration("v10") { db in try db.execute(sql: v10) }
        migrator.registerMigration("v11") { db in try db.execute(sql: v11) }
        migrator.registerMigration("v12") { db in try db.execute(sql: v12) }
        migrator.registerMigration("v13") { db in try db.execute(sql: v13) }
        migrator.registerMigration("v14") { db in try db.execute(sql: v14) }
        migrator.registerMigration("v15") { db in try db.execute(sql: v15) }
        migrator.registerMigration("v16") { db in try db.execute(sql: v16) }
        migrator.registerMigration("v17") { db in try db.execute(sql: v17) }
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

    /// Creators, visibility, workout types, gyms, active rest, program dates,
    /// auxiliary muscles, the profile and body fat.
    private static let v2 = """
        ALTER TABLE exercise ADD COLUMN created_by TEXT NOT NULL DEFAULT 'user';
        UPDATE exercise SET created_by = 'flex' WHERE NOT is_custom;
        ALTER TABLE exercise DROP COLUMN is_custom;

        CREATE TABLE new_exercise_muscle (
            exercise_id BLOB NOT NULL REFERENCES exercise(id) ON DELETE CASCADE,
            position INTEGER NOT NULL,
            muscle TEXT NOT NULL,
            role TEXT NOT NULL CHECK (role IN ('primary', 'secondary', 'auxiliary')),
            PRIMARY KEY (exercise_id, muscle)
        );
        INSERT INTO new_exercise_muscle SELECT exercise_id, position, muscle, role FROM exercise_muscle;
        DROP TABLE exercise_muscle;
        ALTER TABLE new_exercise_muscle RENAME TO exercise_muscle;
        CREATE INDEX exercise_muscle_muscle ON exercise_muscle(muscle);

        CREATE TABLE new_session_exercise_muscle (
            session_exercise_id BLOB NOT NULL REFERENCES session_exercise(id) ON DELETE CASCADE,
            position INTEGER NOT NULL,
            muscle TEXT NOT NULL,
            role TEXT NOT NULL CHECK (role IN ('primary', 'secondary', 'auxiliary')),
            PRIMARY KEY (session_exercise_id, muscle)
        );
        INSERT INTO new_session_exercise_muscle
            SELECT session_exercise_id, position, muscle, role FROM session_exercise_muscle;
        DROP TABLE session_exercise_muscle;
        ALTER TABLE new_session_exercise_muscle RENAME TO session_exercise_muscle;

        CREATE TABLE gym (
            id BLOB PRIMARY KEY NOT NULL,
            name TEXT NOT NULL,
            archived_at INTEGER
        );
        CREATE TABLE gym_machine (
            gym_id BLOB NOT NULL REFERENCES gym(id) ON DELETE CASCADE,
            exercise_id BLOB NOT NULL REFERENCES exercise(id) ON DELETE CASCADE,
            equipment_id BLOB NOT NULL REFERENCES equipment(id) ON DELETE CASCADE,
            PRIMARY KEY (gym_id, exercise_id)
        );
        CREATE INDEX gym_machine_exercise ON gym_machine(exercise_id);
        CREATE INDEX gym_machine_equipment ON gym_machine(equipment_id);

        ALTER TABLE workout ADD COLUMN type TEXT NOT NULL DEFAULT 'lifting';
        ALTER TABLE workout ADD COLUMN gym_id BLOB REFERENCES gym(id) ON DELETE SET NULL;
        ALTER TABLE workout ADD COLUMN created_by TEXT NOT NULL DEFAULT 'user';
        ALTER TABLE workout ADD COLUMN visibility TEXT NOT NULL DEFAULT 'private';
        CREATE INDEX workout_gym ON workout(gym_id);

        ALTER TABLE routine ADD COLUMN details TEXT NOT NULL DEFAULT '';
        ALTER TABLE routine ADD COLUMN created_by TEXT NOT NULL DEFAULT 'user';
        ALTER TABLE routine ADD COLUMN visibility TEXT NOT NULL DEFAULT 'private';

        CREATE TABLE new_routine_day (
            id BLOB PRIMARY KEY NOT NULL,
            routine_id BLOB NOT NULL REFERENCES routine(id) ON DELETE CASCADE,
            position INTEGER NOT NULL,
            weekday INTEGER NOT NULL CHECK (weekday BETWEEN 1 AND 7),
            workout_id BLOB REFERENCES workout(id) ON DELETE CASCADE
        );
        INSERT INTO new_routine_day SELECT id, routine_id, position, weekday, workout_id FROM routine_day;
        DROP TABLE routine_day;
        ALTER TABLE new_routine_day RENAME TO routine_day;
        CREATE INDEX routine_day_routine ON routine_day(routine_id, position);
        CREATE INDEX routine_day_workout ON routine_day(workout_id);

        ALTER TABLE program ADD COLUMN details TEXT NOT NULL DEFAULT '';
        ALTER TABLE program ADD COLUMN is_active INTEGER NOT NULL DEFAULT 0;
        ALTER TABLE program ADD COLUMN source_preset TEXT;
        ALTER TABLE program ADD COLUMN created_by TEXT NOT NULL DEFAULT 'user';
        ALTER TABLE program ADD COLUMN visibility TEXT NOT NULL DEFAULT 'private';
        ALTER TABLE program ADD COLUMN start_date INTEGER;
        CREATE UNIQUE INDEX program_one_active ON program(is_active) WHERE is_active;

        -- Only one schedule is active, across both tables.
        CREATE TRIGGER routine_active_insert BEFORE INSERT ON routine
            WHEN NEW.is_active AND EXISTS (SELECT 1 FROM program WHERE is_active)
            BEGIN SELECT RAISE(ABORT, 'a program is active'); END;
        CREATE TRIGGER routine_active_update BEFORE UPDATE ON routine
            WHEN NEW.is_active AND EXISTS (SELECT 1 FROM program WHERE is_active)
            BEGIN SELECT RAISE(ABORT, 'a program is active'); END;
        CREATE TRIGGER program_active_insert BEFORE INSERT ON program
            WHEN NEW.is_active AND EXISTS (SELECT 1 FROM routine WHERE is_active)
            BEGIN SELECT RAISE(ABORT, 'a routine is active'); END;
        CREATE TRIGGER program_active_update BEFORE UPDATE ON program
            WHEN NEW.is_active AND EXISTS (SELECT 1 FROM routine WHERE is_active)
            BEGIN SELECT RAISE(ABORT, 'a routine is active'); END;

        ALTER TABLE session ADD COLUMN gym_id BLOB REFERENCES gym(id) ON DELETE SET NULL;
        ALTER TABLE session ADD COLUMN gym_name TEXT;
        CREATE INDEX session_gym ON session(gym_id);
        ALTER TABLE session_exercise ADD COLUMN equipment_id BLOB REFERENCES equipment(id) ON DELETE SET NULL;
        CREATE INDEX session_exercise_equipment ON session_exercise(equipment_id);

        CREATE TABLE profile (
            id INTEGER PRIMARY KEY CHECK (id = 1),
            name TEXT NOT NULL,
            height INTEGER,
            height_unit TEXT,
            goals TEXT NOT NULL,
            CHECK ((height IS NULL) = (height_unit IS NULL))
        );
        CREATE TABLE body_fat (
            id BLOB PRIMARY KEY NOT NULL,
            date INTEGER NOT NULL,
            percent REAL NOT NULL CHECK (percent BETWEEN 1 AND 75)
        );
        CREATE INDEX body_fat_date ON body_fat(date);
        """

    /// Circuit options, rest for each set, backup exercises, targets in words,
    /// Apple Health activities, and unfinished drafts. `options` is JSON, and
    /// null means the defaults.
    private static let v3 = """
        ALTER TABLE workout ADD COLUMN activity TEXT;
        ALTER TABLE block ADD COLUMN options TEXT;
        ALTER TABLE block_exercise ADD COLUMN backup_exercise_id BLOB REFERENCES exercise(id) ON DELETE SET NULL;
        ALTER TABLE block_exercise ADD COLUMN goal TEXT NOT NULL DEFAULT '';
        CREATE INDEX block_exercise_backup ON block_exercise(backup_exercise_id);
        ALTER TABLE set_target ADD COLUMN rest_seconds INTEGER;

        ALTER TABLE session_block ADD COLUMN options TEXT;
        ALTER TABLE session_exercise ADD COLUMN backup_exercise_id BLOB REFERENCES exercise(id) ON DELETE SET NULL;
        ALTER TABLE session_exercise ADD COLUMN goal TEXT NOT NULL DEFAULT '';
        CREATE INDEX session_exercise_backup ON session_exercise(backup_exercise_id);

        -- What the user is still building. Never exported.
        CREATE TABLE draft (
            kind TEXT PRIMARY KEY NOT NULL,
            data TEXT NOT NULL
        );
        """

    /// Reps for each side (`reps` holds both, so every total stays right), the
    /// usual machine or bar of an exercise, and the gym a machine stands in.
    private static let v4 = """
        ALTER TABLE set_log ADD COLUMN left_reps INTEGER;
        ALTER TABLE session ADD COLUMN activity TEXT;
        ALTER TABLE equipment ADD COLUMN gym_id BLOB REFERENCES gym(id) ON DELETE SET NULL;
        CREATE INDEX equipment_gym ON equipment(gym_id);
        ALTER TABLE exercise ADD COLUMN equipment_id BLOB REFERENCES equipment(id) ON DELETE SET NULL;
        CREATE INDEX exercise_equipment ON exercise(equipment_id);
        ALTER TABLE exercise ADD COLUMN bar TEXT;
        ALTER TABLE exercise ADD COLUMN bar_weight INTEGER;
        ALTER TABLE exercise ADD COLUMN bar_unit TEXT;
        """

    /// Parts of muscles, such as the lower abs. Null means the whole muscle.
    private static let v5 = """
        ALTER TABLE exercise_muscle ADD COLUMN parts TEXT;
        ALTER TABLE session_exercise_muscle ADD COLUMN parts TEXT;
        """

    /// Sync between the iPhone and the Watch. A receipt says that the iPhone has
    /// a workout from the Watch, and it stays when that workout is deleted. Both
    /// tables are about this pair of devices, so neither is exported.
    private static let v6 = """
        CREATE TABLE sync_receipt (
            session_id BLOB PRIMARY KEY NOT NULL,
            revision INTEGER NOT NULL,
            received_at INTEGER NOT NULL
        );
        CREATE INDEX sync_receipt_received ON sync_receipt(received_at);
        CREATE TABLE sync_state (
            key TEXT PRIMARY KEY NOT NULL,
            value TEXT NOT NULL
        );
        """

    /// The body weight goal, and how many sessions a week each week asked for.
    private static let v7 = """
        ALTER TABLE profile ADD COLUMN weight_goal TEXT;
        ALTER TABLE profile ADD COLUMN weekly_goals TEXT;
        """

    /// Rotations, moved sessions, and the equipment that a gym, a machine and
    /// the user have. Days are whole days since 1970, as in the calendar.
    private static let v8 = """
        ALTER TABLE routine ADD COLUMN rotation INTEGER CHECK (rotation BETWEEN 1 AND 14);
        ALTER TABLE gym ADD COLUMN gear TEXT;
        ALTER TABLE equipment ADD COLUMN stack TEXT;
        ALTER TABLE profile ADD COLUMN equipment TEXT;
        CREATE TABLE plan_move (
            id BLOB PRIMARY KEY NOT NULL,
            workout_id BLOB NOT NULL REFERENCES workout(id) ON DELETE CASCADE,
            from_day INTEGER NOT NULL,
            to_day INTEGER NOT NULL
        );
        CREATE INDEX plan_move_workout ON plan_move(workout_id);
        """

    /// What each import from another app added, so it can be undone, and the
    /// exercise the user picked for each of its names.
    private static let v9 = """
        CREATE TABLE import_batch (id BLOB PRIMARY KEY NOT NULL, app TEXT NOT NULL, imported_at INTEGER NOT NULL);
        CREATE TABLE import_item (
            batch_id BLOB NOT NULL REFERENCES import_batch(id) ON DELETE CASCADE,
            item_id BLOB NOT NULL,
            is_exercise INTEGER NOT NULL,
            PRIMARY KEY (batch_id, item_id)
        ) WITHOUT ROWID;
        CREATE TABLE import_pick (name TEXT PRIMARY KEY NOT NULL, exercise_id BLOB NOT NULL REFERENCES exercise(id) ON DELETE CASCADE);
        CREATE INDEX import_pick_exercise ON import_pick(exercise_id);
        """

    /// Progression rules, and why a workout's targets were what they were.
    private static let v10 = """
        ALTER TABLE exercise ADD COLUMN progression TEXT;
        ALTER TABLE routine ADD COLUMN progression TEXT;
        ALTER TABLE session_exercise ADD COLUMN reason TEXT;
        """

    /// Progress pictures and sprint times. A time is in hundredths of a second.
    /// The large picture comes last, so a list never has to read past it.
    private static let v11 = """
        CREATE TABLE progress_entry (
            id BLOB PRIMARY KEY NOT NULL,
            date INTEGER NOT NULL,
            kind TEXT NOT NULL,
            note TEXT NOT NULL,
            distance TEXT,
            time INTEGER CHECK (time > 0),
            CHECK ((distance IS NULL) = (time IS NULL))
        );
        CREATE INDEX progress_entry_date ON progress_entry(date);
        CREATE TABLE progress_picture (
            id BLOB PRIMARY KEY NOT NULL REFERENCES progress_entry(id) ON DELETE CASCADE,
            thumbnail BLOB NOT NULL,
            picture BLOB NOT NULL
        );
        """

    /// Calories and watts for bikes and rowers, tenths of a second for sprints,
    /// and stretches that change sides.
    private static let v12 = """
        ALTER TABLE set_target ADD COLUMN calories INTEGER;
        ALTER TABLE set_target ADD COLUMN watts INTEGER;
        ALTER TABLE set_target ADD COLUMN easy_watts INTEGER;
        ALTER TABLE set_target ADD COLUMN sides INTEGER;
        ALTER TABLE set_log ADD COLUMN tenths INTEGER;
        ALTER TABLE set_log ADD COLUMN calories INTEGER;
        ALTER TABLE set_log ADD COLUMN watts INTEGER;
        ALTER TABLE block ADD COLUMN break_seconds INTEGER;
        ALTER TABLE session_block ADD COLUMN break_seconds INTEGER;
        """

    /// The body on the muscle maps.
    private static let v13 = "ALTER TABLE profile ADD COLUMN sex TEXT;"

    /// How to do an exercise, in the user's words.
    private static let v14 = "ALTER TABLE exercise ADD COLUMN notes TEXT;"

    /// Bookmarks, and the pictures the user shared of their workouts.
    private static let v15 = """
        ALTER TABLE exercise ADD COLUMN bookmarked_at INTEGER;
        CREATE TABLE story (
            id BLOB PRIMARY KEY NOT NULL REFERENCES session(id) ON DELETE CASCADE,
            date INTEGER NOT NULL,
            thumbnail BLOB NOT NULL,
            picture BLOB NOT NULL
        );
        """

    /// Favorite workouts.
    private static let v16 = "ALTER TABLE workout ADD COLUMN favorited_at INTEGER;"

    /// Plans and workouts that came from someone else's file.
    private static let v17 = """
        ALTER TABLE workout ADD COLUMN received_at INTEGER;
        ALTER TABLE routine ADD COLUMN received_at INTEGER;
        ALTER TABLE program ADD COLUMN received_at INTEGER;
        """
}
