import FlexCore
import Foundation
import GRDB

/// FLEX's database on this device.
public final class FlexStore: Sendable {
    let writer: any DatabaseWriter

    /// Opens the database file, creating and updating it as needed. The Watch
    /// leaves out the starter library, because the iPhone sends what it needs.
    public convenience init(path: String, addsLibrary: Bool = true) throws {
        try self.init(writer: DatabasePool(path: path), addsLibrary: addsLibrary)
    }

    /// A temporary database, for tests and demo data.
    public static func inMemory() throws -> FlexStore {
        try FlexStore(writer: DatabaseQueue())
    }

    init(writer: any DatabaseWriter, addsLibrary: Bool = true) throws {
        self.writer = writer
        try Schema.migrator.migrate(writer)
        if addsLibrary { try addStarterLibrary() }
    }

    // MARK: Library

    static func starterLibrary() throws -> [Exercise] {
        try JSONDecoder().decode([Exercise].self, from: starterFile())
    }

    /// The library's own exercises by their first name, so a ready-made plan finds
    /// them even after the user renamed one.
    public static func starterIds() throws -> [String: UUID] {
        Dictionary(try starterLibrary().map { ($0.name, $0.id) }) { first, _ in first }
    }

    private static func starterFile() throws -> Data {
        guard let url = Bundle.module.url(forResource: "exercises", withExtension: "json") else {
            throw CocoaError(.fileNoSuchFile)
        }
        return try Data(contentsOf: url)
    }

    /// Starter exercises whose first name was misleading: the old name, then the new one.
    static let renamedStarters = [(old: "Air Bike", new: "Bicycle Crunch")]

    /// Muscles that FLEX learned after the first version.
    static let newMuscles: Set<Muscle> = [.erectorSpinae]

    /// Adds starter exercises that are missing. Never touches one that exists,
    /// so the user's edits survive app updates. The two exceptions are a misleading
    /// name and a list of muscles without a new one, if the user has not changed them. A fingerprint of the file kept
    /// in the database skips all of this when nothing changed since last time.
    private func addStarterLibrary() throws {
        let file = try Self.starterFile()
        let hash = file.reduce(UInt32(2_166_136_261)) { ($0 ^ UInt32($1)) &* 16_777_619 }
        let fingerprint = Int(hash & 0x7FFF_FFFF)
        guard try writer.read({ try Int.fetchOne($0, sql: "PRAGMA user_version") }) != fingerprint else { return }
        let starters = try JSONDecoder().decode([Exercise].self, from: file)
        try writer.write { db in
            let existing = try Set(UUID.fetchAll(db, sql: "SELECT id FROM exercise"))
            for exercise in starters where !existing.contains(exercise.id) {
                try db.write(exercise)
            }
            let grown = Dictionary(starters.filter { $0.muscles.contains { Self.newMuscles.contains($0.muscle) } }.map { ($0.id, $0.muscles) }) { first, _ in first }
            for var exercise in try db.exercises(where: "created_by = 'flex'") {
                guard let muscles = grown[exercise.id], exercise.muscles == muscles.filter({ !Self.newMuscles.contains($0.muscle) }) else { continue }
                exercise.muscles = muscles
                try db.write(exercise)
            }
            for name in Self.renamedStarters {
                guard let id = starters.first(where: { $0.name == name.new })?.id else { continue }
                try db.execute(sql: "UPDATE exercise SET name = ? WHERE id = ? AND name = ?", arguments: [name.new, id, name.old])
            }
            try db.execute(sql: "PRAGMA user_version = \(fingerprint)")
        }
    }

    public func save(_ exercise: Exercise) throws {
        try writer.write { try $0.write(exercise) }
    }

    /// Library exercises whose name contains every word of `search`.
    public func exercises(
        search: String = "", muscle: Muscle? = nil, equipment: EquipmentKind? = nil,
        category: ExerciseCategory? = nil, includeArchived: Bool = false
    ) throws -> [Exercise] {
        var conditions = includeArchived ? [] : ["archived_at IS NULL"]
        var arguments: [any DatabaseValueConvertible] = []
        if let muscle {
            conditions.append("id IN (SELECT exercise_id FROM exercise_muscle WHERE muscle = ?)")
            arguments.append(muscle.rawValue)
        }
        if let equipment {
            conditions.append("default_equipment = ?")
            arguments.append(equipment.rawValue)
        }
        if let category {
            conditions.append("category = ?")
            arguments.append(category.rawValue)
        }
        let condition = conditions.isEmpty ? "TRUE" : conditions.joined(separator: " AND ")
        let found = try writer.read { [arguments = StatementArguments(arguments)] db in
            try db.exercises(where: condition, arguments)
        }
        // SQLite only ignores case for English letters, so match names in Swift.
        return search.isEmpty ? found : found.filter { $0.matches(search) }
    }

    public func exercise(_ id: UUID) throws -> Exercise? {
        try writer.read { try $0.exercises(where: "id = ?", [id]).first }
    }

    public func save(_ equipment: Equipment) throws {
        try writer.write { try $0.write(equipment) }
    }

    public func equipment() throws -> [Equipment] {
        try writer.read { try $0.equipment() }
    }

    public func save(_ bodyWeight: BodyWeight) throws {
        try writer.write { try $0.write(bodyWeight) }
    }

    public func bodyWeights() throws -> [BodyWeight] {
        try writer.read { try $0.bodyWeights() }
    }

    // MARK: The user

    public func save(_ bodyFat: BodyFat) throws {
        try writer.write { try $0.write(bodyFat) }
    }

    public func bodyFats() throws -> [BodyFat] {
        try writer.read { try $0.bodyFats() }
    }

    public func save(_ profile: Profile) throws {
        try writer.write { try $0.write(profile) }
    }

    public func profile() throws -> Profile {
        try writer.read { try $0.profile() }
    }

    // MARK: Gyms

    public func save(_ gym: Gym) throws {
        try writer.write { try $0.write(gym) }
    }

    public func gyms(includeArchived: Bool = false) throws -> [Gym] {
        try writer.read { try $0.gyms(where: includeArchived ? "TRUE" : "archived_at IS NULL") }
    }

    public func gymMachines() throws -> [GymMachine] {
        try writer.read { try $0.gymMachines() }
    }

    /// Remembers the machine for an exercise at a gym, replacing the last pick.
    public func save(_ machine: GymMachine) throws {
        try writer.write { try $0.write(machine) }
    }

    public func forgetMachine(at gymId: UUID, for exerciseId: UUID) throws {
        try writer.write {
            try $0.execute(sql: "DELETE FROM gym_machine WHERE gym_id = ? AND exercise_id = ?", arguments: [gymId, exerciseId])
        }
    }

    /// The machines picked so far at a gym.
    public func machines(at gymId: UUID) throws -> [GymMachine] {
        try writer.read { try $0.gymMachines().filter { $0.gymId == gymId } }
    }

    // MARK: Plans

    public func save(_ workout: Workout) throws {
        try writer.write { try $0.write(workout) }
    }

    public func workouts() throws -> [Workout] {
        try writer.read { try $0.workouts() }
    }

    public func deleteWorkout(_ id: UUID) throws {
        try writer.write { try $0.execute(sql: "DELETE FROM workout WHERE id = ?", arguments: [id]) }
    }

    /// Saving an active routine makes every other routine inactive.
    public func save(_ routine: Routine) throws {
        try writer.write { try $0.write(routine) }
    }

    public func routines() throws -> [Routine] {
        try writer.read { try $0.routines() }
    }

    public func save(_ program: Program) throws {
        try writer.write { try $0.write(program) }
    }

    public func programs() throws -> [Program] {
        try writer.read { try $0.programs() }
    }

    public func deleteProgram(_ id: UUID) throws {
        try writer.write { try $0.execute(sql: "DELETE FROM program WHERE id = ?", arguments: [id]) }
    }

    /// Sessions the user moved to another day (S30), oldest first.
    public func moves() throws -> [PlanMove] {
        try writer.read { try $0.moves() }
    }

    public func save(_ moves: [PlanMove]) throws {
        try writer.write { db in
            try db.execute(sql: "DELETE FROM plan_move")
            try moves.forEach(db.write)
        }
    }

    public func finishedWorkoutIds() throws -> [UUID] {
        try writer.read { try $0.finishedWorkoutIds() }
    }

    /// Adds a plan and the workouts it needs, or nothing if one fails.
    public func save(_ routine: Routine, with workouts: [Workout]) throws {
        try writer.write { db in
            try workouts.forEach(db.write)
            try db.write(routine)
        }
    }

    /// A plan from a file, all of it or none.
    public func save(_ copies: PlanFile.Copies) throws {
        try writer.write { db in
            try copies.exercises.forEach(db.write)
            try copies.workouts.forEach(db.write)
            try copies.routines.forEach(db.write)
            if let program = copies.program { try db.write(program) }
        }
    }

    public func deleteRoutine(_ id: UUID) throws {
        try writer.write { try $0.execute(sql: "DELETE FROM routine WHERE id = ?", arguments: [id]) }
    }

    // MARK: Drafts

    /// Keeps what the user is building, so quitting never loses it. Nil removes it.
    public func saveDraft<Draft: Codable & Sendable>(_ draft: Draft?, as kind: DraftKind) throws {
        let text = try draft.map(JSONColumn.text)
        try writer.write { db in
            if let text {
                try db.execute(
                    sql: "INSERT OR REPLACE INTO draft (kind, data) VALUES (?, ?)", arguments: [kind.rawValue, text]
                )
            } else {
                try db.execute(sql: "DELETE FROM draft WHERE kind = ?", arguments: [kind.rawValue])
            }
        }
    }

    /// A draft that this version cannot read counts as none.
    public func draft<Draft: Codable & Sendable>(_ kind: DraftKind, as type: Draft.Type = Draft.self) throws -> Draft? {
        let text = try writer.read {
            try String.fetchOne($0, sql: "SELECT data FROM draft WHERE kind = ?", arguments: [kind.rawValue])
        }
        return text.flatMap { try? JSONColumn.value($0) }
    }

    // MARK: Sessions

    /// Starts a workout from a saved template. Everything is copied in one
    /// transaction, so later edits to the plan never reach this session. Pass a
    /// gym when training somewhere other than the workout's usual one.
    public func startSession(
        workoutId: UUID, gymId: UUID? = nil, at start: Date, timeZone: String = TimeZone.current.identifier, owner: Device = .iPhone
    ) throws -> Session? {
        try writer.write { db in
            guard let workout = try db.workouts().first(where: { $0.id == workoutId }) else { return nil }
            let exercises = Dictionary(uniqueKeysWithValues: try db.exercises().map { ($0.id, $0) })
            let equipment = Dictionary(uniqueKeysWithValues: try db.equipment().map { ($0.id, $0) })
            let gym = try (gymId ?? workout.gymId).flatMap { try db.gyms(where: "id = ?", [$0]).first }
            var session = Session(
                starting: workout, exercises: exercises, equipment: equipment,
                gym: gym, machines: gym == nil ? [] : try db.gymMachines(), at: start, timeZone: timeZone, owner: owner
            )
            try db.progress(&session, exercises: exercises, equipment: equipment, gear: gym?.gear)
            try db.write(session)
            return session
        }
    }

    /// The best of these exercises before a workout (C2).
    public func records(of exerciseIds: Set<UUID>, before date: Date, settings: TrainingSettings = .init()) throws -> [UUID: LiftRecords] {
        try Dictionary(uniqueKeysWithValues: exerciseIds.compactMap { id in
            LiftRecords(try exerciseSets(id, before: date), settings: settings).map { (id, $0) }
        })
    }

    public func save(_ session: Session) throws {
        try writer.write { try $0.write(session) }
    }

    /// Several at once, or none if one fails.
    public func save(_ sessions: [Session]) throws {
        try writer.write { db in try sessions.forEach(db.write) }
    }

    /// Writes one completed set before the screen shows it as done. Saving the
    /// same set again updates it in place.
    public func log(_ set: SetLog, in sessionExerciseId: UUID) throws {
        try writer.write { db in
            let current = try Int.fetchOne(db, sql: "SELECT position FROM set_log WHERE id = ?", arguments: [set.id])
            let last = try Int.fetchOne(
                db, sql: "SELECT MAX(position) FROM set_log WHERE session_exercise_id = ?", arguments: [sessionExerciseId]
            )
            try db.write(set, in: sessionExerciseId, at: current ?? (last ?? 0) + 1024)
        }
    }

    public func deleteSet(_ id: UUID) throws {
        try writer.write { try $0.execute(sql: "DELETE FROM set_log WHERE id = ?", arguments: [id]) }
    }

    /// The workout that was running when FLEX closed.
    public func unfinishedSession() throws -> Session? {
        try writer.read { try $0.sessions(where: "end IS NULL").last }
    }

    /// The newest finished session of the same workout, to compare against (S14).
    public func lastSession(of workoutId: UUID, before date: Date) throws -> Session? {
        try writer.read { db in
            guard let id = try UUID.fetchOne(db, sql: """
                SELECT id FROM session WHERE workout_id = ? AND start < ? AND end IS NOT NULL ORDER BY start DESC LIMIT 1
                """, arguments: [workoutId, date.milliseconds])
            else { return nil }
            return try db.sessions(where: "id = ?", [id]).first
        }
    }

    /// How long each workout usually takes, in seconds without pauses: the middle
    /// one of its last five sessions.
    public func usualSeconds() throws -> [UUID: Int] {
        try writer.read { db in
            var lengths: [UUID: [TimeInterval]] = [:]
            let rows = try Row.fetchCursor(db, sql: """
                SELECT workout_id, start, end, pauses FROM session
                WHERE workout_id IS NOT NULL AND end IS NOT NULL ORDER BY start DESC
                """)
            while let row = try rows.next() {
                let id: UUID = row["workout_id"]
                guard lengths[id, default: []].count < 5 else { continue }
                let session = Session(
                    name: "", start: Date(milliseconds: row["start"]), end: row.date("end"), pauses: try JSONColumn.list(row["pauses"])
                )
                if let seconds = session.activeSeconds { lengths[id, default: []].append(seconds) }
            }
            return lengths.compactMapValues { all in all.isEmpty ? nil : Int(all.sorted()[all.count / 2]) }
        }
    }

    /// The workouts done most recently, newest first, each once.
    public func recentWorkouts(limit: Int = 5) throws -> [UUID] {
        try writer.read { db in
            try UUID.fetchAll(db, sql: """
                SELECT workout_id FROM session WHERE workout_id IS NOT NULL AND end IS NOT NULL
                GROUP BY workout_id ORDER BY MAX(start) DESC LIMIT ?
                """, arguments: [limit])
        }
    }

    /// Workouts, routines and programs in the order they were added, newest first.
    /// A change keeps a row's place, so this needs no date of its own.
    public func newestPlans() throws -> [UUID] {
        try writer.read { db in
            try ["workout", "routine", "program"].flatMap { try UUID.fetchAll(db, sql: "SELECT id FROM \($0) ORDER BY rowid DESC") }
        }
    }

    public func session(_ id: UUID) throws -> Session? {
        try writer.read { try $0.sessions(where: "id = ?", [id]).first }
    }

    /// The newest finished sets of an exercise, from history. Looks for the same
    /// machine first, because the same weight feels different on another one.
    public func lastPerformance(
        of exerciseId: UUID, on equipmentId: UUID? = nil, before date: Date = .distantFuture
    ) throws -> LastPerformance? {
        try writer.read { db in
            func newest(_ condition: String, _ arguments: StatementArguments) throws -> LastPerformance? {
                guard let row = try Row.fetchOne(db, sql: """
                    SELECT session_exercise.id, session_exercise.equipment_id, session.id AS session_id
                    FROM session_exercise
                    JOIN session_block ON session_block.id = session_exercise.block_id
                    JOIN session ON session.id = session_block.session_id
                    WHERE session_exercise.exercise_id = ? AND session.start < ? AND \(condition)
                        AND EXISTS (SELECT 1 FROM set_log WHERE session_exercise_id = session_exercise.id)
                    ORDER BY session.start DESC LIMIT 1
                    """, arguments: [exerciseId, date.milliseconds] + arguments)
                else { return nil }
                let id: UUID = row["id"], sessionId: UUID = row["session_id"], used: UUID? = row["equipment_id"]
                guard let session = try db.sessions(where: "id = ?", [sessionId]).first,
                      let exercise = session.blocks.flatMap(\.exercises).first(where: { $0.id == id })
                else { return nil }
                return LastPerformance(
                    date: session.start, gymName: session.gymName, exercise: exercise, isSameMachine: used == equipmentId
                )
            }
            if let equipmentId, let same = try newest("session_exercise.equipment_id = ?", [equipmentId]) { return same }
            return try newest("TRUE", [])
        }
    }

    /// The heaviest set of each exercise's newest session, in kilograms.
    public func lastKilograms() throws -> [UUID: Double] {
        try writer.read { db in
            let rows = try Row.fetchCursor(db, sql: """
                SELECT exercise_id, MAX(set_log.load / 100.0 * CASE set_log.unit WHEN 'lb' THEN ? ELSE 1 END) AS weight
                FROM session
                JOIN session_block ON session_block.session_id = session.id
                JOIN session_exercise ON session_exercise.block_id = session_block.id
                JOIN set_log ON set_log.session_exercise_id = session_exercise.id
                WHERE exercise_id IS NOT NULL AND set_log.load > 0 AND set_log.type <> 'warmUp'
                GROUP BY session.id, exercise_id ORDER BY session.start
                """, arguments: [Weight(hundredths: 100, unit: .lb).kilograms])
            var weights: [UUID: Double] = [:]
            while let row = try rows.next() { weights[row["exercise_id"]] = row["weight"] }
            return weights
        }
    }

    /// Sessions on these days, oldest first.
    public func sessions(from first: LocalDay, through last: LocalDay) throws -> [Session] {
        try writer.read { try $0.sessions(where: "local_day BETWEEN ? AND ?", [first.number, last.number]) }
    }

    /// How many workouts were finished on each day, for the activity grid (S15).
    public func trainedDays() throws -> [LocalDay: Int] {
        try writer.read { db in
            let rows = try Row.fetchAll(db, sql: "SELECT local_day, COUNT(*) AS count FROM session WHERE end IS NOT NULL GROUP BY local_day")
            return Dictionary(uniqueKeysWithValues: rows.map { (LocalDay(number: $0["local_day"]), $0["count"]) })
        }
    }

    /// Finished workouts, newest first. `skip` is how many the list already has.
    public func sessionSummaries(on day: LocalDay? = nil, skip: Int = 0, limit: Int = 50) throws -> [SessionSummary] {
        try sessionSummaries(from: day ?? LocalDay(number: -1_000_000), through: day ?? LocalDay(number: 1_000_000), skip: skip, limit: limit)
    }

    /// Finished workouts of these days, newest first.
    public func sessionSummaries(from first: LocalDay, through last: LocalDay, skip: Int = 0, limit: Int = -1) throws -> [SessionSummary] {
        try writer.read { db in
            try Row.fetchAll(db, sql: """
                SELECT id, workout_id, name, start, end, pauses, local_day, gym_name, (
                    SELECT COUNT(*) FROM session_block
                    JOIN session_exercise ON session_exercise.block_id = session_block.id
                    JOIN set_log ON set_log.session_exercise_id = session_exercise.id
                    WHERE session_block.session_id = session.id
                ) AS sets
                FROM session WHERE end IS NOT NULL AND local_day BETWEEN ?1 AND ?2
                ORDER BY start DESC, id LIMIT ?3 OFFSET ?4
                """, arguments: [first.number, last.number, limit, skip]).map { row in
                let session = Session(
                    name: row["name"], start: Date(milliseconds: row["start"]), end: row.date("end"), pauses: try JSONColumn.list(row["pauses"])
                )
                return SessionSummary(
                    id: row["id"], workoutId: row["workout_id"], name: session.name, day: LocalDay(number: row["local_day"]),
                    activeSeconds: Int(session.activeSeconds ?? 0), sets: row["sets"], gymName: row["gym_name"]
                )
            }
        }
    }

    /// Notes of finished workouts, their exercises and their sets that hold every
    /// word of `search`, newest first (M13).
    public func notes(matching search: String, limit: Int = 100) throws -> [NoteMatch] {
        guard search.contains(where: { !$0.isWhitespace }) else { return [] }
        return try writer.read { db in
            let rows = try Row.fetchCursor(db, sql: """
                SELECT id, id AS session_id, name, local_day, NULL AS exercise, notes AS note, start, 0 AS block, 0 AS slot, 0 AS place
                FROM session WHERE end IS NOT NULL AND notes <> ''
                UNION ALL
                SELECT session_exercise.id, session.id, session.name, local_day, session_exercise.name, note, start,
                    session_block.position + 1, session_exercise.position, 0
                FROM session_exercise
                JOIN session_block ON session_block.id = block_id
                JOIN session ON session.id = session_id
                WHERE end IS NOT NULL AND note <> ''
                UNION ALL
                SELECT set_log.id, session.id, session.name, local_day, session_exercise.name, set_log.note, start,
                    session_block.position + 1, session_exercise.position, set_log.position + 1
                FROM set_log
                JOIN session_exercise ON session_exercise.id = session_exercise_id
                JOIN session_block ON session_block.id = block_id
                JOIN session ON session.id = session_id
                WHERE end IS NOT NULL AND set_log.note <> ''
                ORDER BY start DESC, session_id, block, slot, place
                """)
            // SQLite only ignores case for English letters, so match in Swift.
            var found: [NoteMatch] = []
            while found.count < limit, let row = try rows.next() {
                let note: String = row["note"]
                guard note.holdsEveryWord(of: search) else { continue }
                found.append(NoteMatch(
                    id: row["id"], sessionId: row["session_id"], sessionName: row["name"], day: LocalDay(number: row["local_day"]),
                    exerciseName: row["exercise"], note: note, search: search
                ))
            }
            return found
        }
    }

    public func deleteSession(_ id: UUID) throws {
        try writer.write { try $0.execute(sql: "DELETE FROM session WHERE id = ?", arguments: [id]) }
    }

    // MARK: Totals

    /// Kilograms per muscle, added up in SQL. Matches `Training.volumeByMuscle`.
    public func volumeByMuscle(
        from first: LocalDay, through last: LocalDay, settings: TrainingSettings = .init()
    ) throws -> [Muscle: Double] {
        try writer.read { db in
            let rows = try Row.fetchAll(db, sql: """
                SELECT muscle, SUM(
                    set_log.load / 100.0 * CASE set_log.unit WHEN 'lb' THEN ? ELSE 1 END * reps
                    * CASE role WHEN 'primary' THEN 1 WHEN 'secondary' THEN ? ELSE ? END
                ) AS volume
                FROM session
                JOIN session_block ON session_block.session_id = session.id
                JOIN session_exercise ON session_exercise.block_id = session_block.id
                JOIN session_exercise_muscle ON session_exercise_muscle.session_exercise_id = session_exercise.id
                JOIN set_log ON set_log.session_exercise_id = session_exercise.id
                WHERE local_day BETWEEN ? AND ? AND set_log.type <> 'warmUp' AND set_log.load > 0 AND reps > 0
                GROUP BY muscle
                """, arguments: [
                    Weight(hundredths: 100, unit: .lb).kilograms, settings.secondaryMuscleShare,
                    settings.auxiliaryMuscleShare, first.number, last.number,
                ])
            return Dictionary(uniqueKeysWithValues: try rows.map { (try $0.value("muscle"), $0["volume"]) })
        }
    }

    /// The total session load of each day with a finished session.
    public func dailyLoads(settings: TrainingSettings = .init()) throws -> [LocalDay: Double] {
        try writer.read { db in
            let rows = try Row.fetchCursor(db, sql: """
                SELECT start, end, pauses, local_day, session.rpe, (
                    SELECT AVG(set_log.rpe)
                    FROM session_block
                    JOIN session_exercise ON session_exercise.block_id = session_block.id
                    JOIN set_log ON set_log.session_exercise_id = session_exercise.id
                    WHERE session_block.session_id = session.id AND set_log.type <> 'warmUp'
                ) AS set_rpe
                FROM session WHERE end IS NOT NULL
                """)
            var loads: [LocalDay: Double] = [:]
            while let row = try rows.next() {
                let session = Session(
                    name: "", start: Date(milliseconds: row["start"]), end: row.date("end"),
                    pauses: try JSONColumn.list(row["pauses"])
                )
                loads[LocalDay(number: row["local_day"]), default: 0] += Training.sessionLoad(
                    activeSeconds: session.activeSeconds ?? 0, sessionRPE: row["rpe"],
                    averageSetRPE: row["set_rpe"], settings: settings
                )
            }
            return loads
        }
    }

    // MARK: Export and restore

    /// Everything. Spreadsheets leave the pictures out, because they can take a lot of memory.
    public func exportArchive(withPictures: Bool = true) throws -> Archive {
        try writer.read { db in
            var archive = Archive()
            archive.exercises = try db.exercises()
            archive.equipment = try db.equipment()
            archive.workouts = try db.workouts()
            archive.routines = try db.routines()
            archive.programs = try db.programs()
            archive.sessions = try db.sessions()
            archive.bodyWeights = try db.bodyWeights()
            archive.bodyFats = try db.bodyFats()
            archive.gyms = try db.gyms()
            archive.gymMachines = try db.gymMachines()
            archive.profile = try db.profile()
            let moves = try db.moves()
            archive.moves = moves.isEmpty ? nil : moves
            if withPictures {
                let progress = try db.progressEntries().map { ProgressRecord(entry: $0, picture: try db.progressPicture($0.id)) }
                archive.progress = progress.isEmpty ? nil : progress
                let stories = try db.stories()
                archive.stories = stories.isEmpty ? nil : stories
            }
            return archive
        }
    }

    /// Leaves an empty FLEX with its exercise library (N6). The ids of workouts
    /// that came from the Watch stay, so the Watch clears its copies instead of
    /// sending them back.
    public func eraseAll() throws {
        try writer.write { db in
            try db.execute(sql: "PRAGMA user_version = 0") // so the library is added back
            for table in Self.userTables { try db.execute(sql: "DELETE FROM \(table)") }
        }
        try addStarterLibrary()
        // Deleted rows otherwise stay readable in the file until something else needs the space.
        try writer.writeWithoutTransaction { db in
            try db.execute(sql: "VACUUM")
            try db.checkpoint(.truncate)
        }
    }

    private static let userTables = [
        "session", "program", "routine", "plan_move", "workout", "exercise", "equipment", "gym", "body_weight", "body_fat", "profile", "draft",
        "import_batch", "import_pick", "progress_entry",
    ]

    /// Replaces everything on this device with the archive. If any part fails,
    /// nothing changes.
    public func restore(_ archive: Archive) throws {
        try writer.write { db in
            try db.execute(sql: "PRAGMA user_version = 0") // so missing starters are added back
            // The Watch sends again whatever this copy does not have.
            for table in Self.userTables + ["sync_receipt", "sync_state"] {
                try db.execute(sql: "DELETE FROM \(table)")
            }
            // Machines point to their gym, and exercises to their usual machine.
            try archive.gyms.forEach(db.write)
            try archive.equipment.forEach(db.write)
            try archive.exercises.forEach(db.write)
            try archive.gymMachines.forEach(db.write)
            try archive.workouts.forEach(db.write)
            try archive.routines.forEach(db.write)
            try archive.moves?.forEach(db.write)
            try archive.programs.forEach(db.write)
            try archive.sessions.forEach(db.write)
            try archive.bodyWeights.forEach(db.write)
            try archive.bodyFats.forEach(db.write)
            try archive.progress?.forEach(db.write)
            try archive.stories?.forEach(db.write)
            try db.write(archive.profile)
        }
        try addStarterLibrary()
    }
}

/// Things that take several steps to build.
public enum DraftKind: String, Sendable {
    case workout, routine
    /// What a running workout needs besides its session.
    case live
}
