import FlexCore
import Foundation
import GRDB

/// FLEX's database on this device.
public final class FlexStore: Sendable {
    private let writer: any DatabaseWriter

    /// Opens the database file, creating and updating it as needed.
    public convenience init(path: String) throws {
        try self.init(writer: DatabasePool(path: path))
    }

    /// A temporary database, for tests and demo data.
    public static func inMemory() throws -> FlexStore {
        try FlexStore(writer: DatabaseQueue())
    }

    init(writer: any DatabaseWriter) throws {
        self.writer = writer
        try Schema.migrator.migrate(writer)
        try addStarterLibrary()
    }

    // MARK: Library

    static func starterLibrary() throws -> [Exercise] {
        try JSONDecoder().decode([Exercise].self, from: starterFile())
    }

    private static func starterFile() throws -> Data {
        guard let url = Bundle.module.url(forResource: "exercises", withExtension: "json") else {
            throw CocoaError(.fileNoSuchFile)
        }
        return try Data(contentsOf: url)
    }

    /// Adds starter exercises that are missing. Never touches one that exists,
    /// so the user's edits survive app updates. A fingerprint of the file kept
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

    // MARK: Sessions

    /// Starts a workout from a saved template. Everything is copied in one
    /// transaction, so later edits to the plan never reach this session.
    public func startSession(
        workoutId: UUID, at start: Date, timeZone: String = TimeZone.current.identifier, owner: Device = .iPhone
    ) throws -> Session? {
        try writer.write { db in
            guard let workout = try db.workouts().first(where: { $0.id == workoutId }) else { return nil }
            let exercises = Dictionary(uniqueKeysWithValues: try db.exercises().map { ($0.id, $0) })
            let equipment = Dictionary(uniqueKeysWithValues: try db.equipment().map { ($0.id, $0) })
            let session = Session(
                starting: workout, exercises: exercises, equipment: equipment,
                at: start, timeZone: timeZone, owner: owner
            )
            try db.write(session)
            return session
        }
    }

    public func save(_ session: Session) throws {
        try writer.write { try $0.write(session) }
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

    public func session(_ id: UUID) throws -> Session? {
        try writer.read { try $0.sessions(where: "id = ?", [id]).first }
    }

    /// Sessions on these days, oldest first.
    public func sessions(from first: LocalDay, through last: LocalDay) throws -> [Session] {
        try writer.read { try $0.sessions(where: "local_day BETWEEN ? AND ?", [first.number, last.number]) }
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
                    * CASE role WHEN 'primary' THEN 1 ELSE ? END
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
                    first.number, last.number,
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

    public func exportArchive() throws -> Archive {
        try writer.read { db in
            var archive = Archive()
            archive.exercises = try db.exercises()
            archive.equipment = try db.equipment()
            archive.workouts = try db.workouts()
            archive.routines = try db.routines()
            archive.programs = try db.programs()
            archive.sessions = try db.sessions()
            archive.bodyWeights = try db.bodyWeights()
            return archive
        }
    }

    /// Replaces everything on this device with the archive. If any part fails,
    /// nothing changes.
    public func restore(_ archive: Archive) throws {
        try writer.write { db in
            try db.execute(sql: "PRAGMA user_version = 0") // so missing starters are added back
            for table in ["session", "program", "routine", "workout", "exercise", "equipment", "body_weight"] {
                try db.execute(sql: "DELETE FROM \(table)")
            }
            try archive.exercises.forEach(db.write)
            try archive.equipment.forEach(db.write)
            try archive.workouts.forEach(db.write)
            try archive.routines.forEach(db.write)
            try archive.programs.forEach(db.write)
            try archive.sessions.forEach(db.write)
            try archive.bodyWeights.forEach(db.write)
        }
        try addStarterLibrary()
    }
}
