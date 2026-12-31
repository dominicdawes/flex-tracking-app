import FlexCore
import Foundation
import GRDB

// The iPhone's and the Watch's side of sync (M15). Everything here can run twice,
// late or in the wrong order, and ends the same.

extension FlexStore {
    // MARK: On the iPhone

    /// How many workouts the Watch gets when the routine and the recent ones are fewer.
    static let workoutsForWatch = 12

    /// What the Watch should have now: the active routine, the five most recent
    /// workouts, and the exercises, machines and last times they need.
    public func watchPlan(settings: WatchSettings, recent count: Int = 5) throws -> WatchPlan {
        let recent = try recentWorkouts(limit: count)
        return try writer.read { db in
            var plan = WatchPlan(source: UUID(), number: 0)
            plan.settings = settings
            // A program sends this week's routine. The Watch looks for an active one.
            let all = try db.workouts(), finished = try db.finishedWorkoutIds(), today = LocalDay(.now, in: .current)
            let calendar = PlanCalendar(
                routines: try db.routines(), programs: try db.programs(), workouts: all, done: [], moves: try db.moves(), finished: finished, today: today
            )
            plan.routine = calendar.routine(on: today)
            plan.routine?.isActive = true
            plan.agenda = calendar.agenda()
            if calendar.isRotation { plan.finished = finished }
            let ahead = plan.agenda?.flatMap(\.workoutIds) ?? []
            var ids = Set(recent + (plan.routine?.days.compactMap(\.workoutId) ?? []) + ahead)
            for workout in all where ids.count < Self.workoutsForWatch { ids.insert(workout.id) }
            plan.workouts = all.filter { ids.contains($0.id) }

            let planned = plan.workouts.flatMap(\.blocks).flatMap(\.exercises)
            let exerciseIds = Set(planned.flatMap { [$0.exerciseId, $0.backupExerciseId].compactMap(\.self) })
            plan.exercises = try db.exercises(where: "id IN (\(exerciseIds.marks))", StatementArguments(Array(exerciseIds))).map { exercise in
                var copy = exercise
                copy.alternates.removeAll { !exerciseIds.contains($0) }
                return copy
            }
            plan.equipment = try db.equipment()
            plan.gyms = try db.gyms()
            plan.gymMachines = try db.gymMachines().filter { exerciseIds.contains($0.exerciseId) }

            // The last time on each machine, because the Watch compares like with like.
            var sessions: Set<UUID> = []
            let rows = try Row.fetchCursor(db, sql: """
                SELECT exercise_id, session.id AS session_id, MAX(start)
                FROM session
                JOIN session_block ON session_block.session_id = session.id
                JOIN session_exercise ON session_exercise.block_id = session_block.id
                WHERE exercise_id IS NOT NULL AND end IS NOT NULL
                    AND EXISTS (SELECT 1 FROM set_log WHERE session_exercise_id = session_exercise.id)
                GROUP BY exercise_id, equipment_id
                """)
            while let row = try rows.next() { if exerciseIds.contains(row["exercise_id"]) { sessions.insert(row["session_id"]) } }
            let last = try Row.fetchCursor(db, sql: """
                SELECT workout_id, id, MAX(start) FROM session WHERE workout_id IS NOT NULL AND end IS NOT NULL GROUP BY workout_id
                """)
            while let row = try last.next() { if ids.contains(row["workout_id"]) { sessions.insert(row["id"]) } }
            // A stall is three misses in a row, so exercises with a rule need more than their last time.
            let growing = exerciseIds.filter { id in plan.routine?.progression != nil || plan.exercises.contains { $0.id == id && $0.progression != nil } }
            for id in growing { sessions.formUnion(try db.newestSessions(with: id, before: .distantFuture, limit: ProgressionRule.missesForStall)) }
            plan.history = try db.sessions(where: "id IN (\(sessions.marks))", StatementArguments(Array(sessions))).reversed()
            plan.bests = try db.bestEfforts().filter { exerciseIds.contains($0.exerciseId) }
            plan.received = try Row.fetchAll(db, sql: "SELECT * FROM sync_receipt ORDER BY received_at DESC, session_id LIMIT 200")
                .map { Receipt(sessionId: $0["session_id"], revision: $0["revision"]) }
            if let start = settings.weekStart {
                let days = try Int.fetchAll(db, sql: "SELECT local_day FROM session WHERE end IS NOT NULL ORDER BY local_day").map(LocalDay.init(number:))
                let goals = try db.profile().weeklyGoals ?? []
                let streak = Streak(sessionDays: days, goals: goals, planned: goals.last?.sessions ?? 3, start: start, today: today)
                let week = try db.sessions(where: "end IS NOT NULL AND local_day >= ?", [streak.weekStart.number])
                plan.training = TrainingWeek(streak: streak, done: week.compactMap(DoneWorkout.init))
            }
            return plan
        }
    }

    /// Saves a workout from the Watch. Returns whether it is new. The same one
    /// again, an older copy, and one that the user has deleted since change nothing.
    public func receive(_ session: Session, at date: Date = .now) throws -> Bool {
        guard session.end != nil else { return false }
        return try writer.write { db in
            let seen = try Int.fetchOne(db, sql: """
                SELECT MAX(revision) FROM (
                    SELECT revision FROM sync_receipt WHERE session_id = ?1 UNION ALL SELECT revision FROM session WHERE id = ?1
                )
                """, arguments: [session.id])
            let isNew = session.revision > seen ?? 0
            if isNew { try db.write(session) }
            try db.confirm(Receipt(sessionId: session.id, revision: max(session.revision, seen ?? 0)), at: date)
            return isNew
        }
    }

    /// The fastest time of each exercise over each distance or number of calories.
    /// The Watch adds what the iPhone told it, because it only has a few workouts.
    public func bestEfforts() throws -> [BestEffort] {
        try writer.read { db in
            let known: [BestEffort] = try JSONColumn.list(try db.syncValue("bests") ?? "[]")
            return BestEffort.fastest(try db.bestEfforts() + known)
        }
    }

    // MARK: On the Watch

    /// Finished here, and not yet confirmed by the iPhone. Oldest first.
    public func waitingSessions() throws -> [Session] {
        try writer.read { db in
            try db.sessions(where: """
                owner = 'watch' AND end IS NOT NULL
                AND NOT EXISTS (SELECT 1 FROM sync_receipt WHERE session_id = session.id AND sync_receipt.revision >= session.revision)
                """)
        }
    }

    /// The next seven days on the Watch: the iPhone's dates first, then the routine.
    public func weekAhead(from today: LocalDay = LocalDay(.now, in: .current), workouts: [Workout]) throws -> WeekAhead {
        let waiting = try waitingSessions().compactMap(\.workoutId) // the iPhone has not counted these yet
        let doneToday = Set(try sessions(from: today, through: today).filter { $0.end != nil }.compactMap(\.workoutId))
        return try writer.read { db in
            let agenda: [WeekAhead.Slot] = try JSONColumn.list(try db.syncValue("agenda") ?? "[]")
            let finished: [UUID] = try JSONColumn.list(try db.syncValue("finished") ?? "[]")
            return WeekAhead(
                from: today, routine: try db.routines().first(where: \.isActive), workouts: workouts, agenda: agenda,
                finished: finished + waiting, doneToday: doneToday
            )
        }
    }

    /// This week and the streak on the Watch, with its own workouts. Nil until an iPhone sent them.
    public func trainingWeek(on today: LocalDay) throws -> TrainingWeek? {
        let sent: [TrainingWeek] = try writer.read { try JSONColumn.list(try $0.syncValue("training") ?? "[]") }
        guard let week = sent.first?.on(today) else { return nil }
        return week.adding(try sessions(from: week.streak.weekStart, through: today).compactMap(DoneWorkout.init))
    }

    /// Whether the iPhone ever sent a plan.
    public func hasPlan() throws -> Bool {
        try writer.read { try $0.syncValue("plan_source") != nil }
    }

    /// Every workout on this device, for cleaning up files that belong to one.
    public func sessionIds() throws -> Set<UUID> {
        try writer.read { Set(try UUID.fetchAll($0, sql: "SELECT id FROM session")) }
    }

    public func confirm(_ receipt: Receipt, at date: Date = .now) throws {
        try writer.write { try $0.confirm(receipt, at: date) }
    }

    /// Replaces the plan with a newer one. Returns false for one that is older,
    /// or from a later version of FLEX. A running workout, and finished ones that
    /// the iPhone does not have yet, are never touched.
    public func apply(_ plan: WatchPlan) throws -> Bool {
        guard plan.formatVersion <= WatchPlan.currentVersion else { return false }
        return try writer.write { db in
            if try db.syncValue("plan_source") == plan.source.uuidString,
               let last = try db.syncValue("plan_number").flatMap(Int.init), last >= plan.number { return false }

            // The iPhone decides what it has. After it went back to an older backup,
            // its missing workouts wait here again. One too many only repeats a message.
            try db.execute(sql: "DELETE FROM sync_receipt")
            for receipt in plan.received + plan.history.map({ Receipt(sessionId: $0.id, revision: $0.revision) }) {
                try db.confirm(receipt, at: .now)
            }

            // Machines point to their gym, and exercises to their usual machine.
            try plan.gyms.forEach(db.write)
            try plan.equipment.forEach(db.write)
            try plan.exercises.forEach(db.write)
            try db.execute(sql: "DELETE FROM gym_machine")
            try plan.gymMachines.forEach(db.write)
            try plan.workouts.forEach(db.write)
            try db.execute(sql: "DELETE FROM routine")
            if let routine = plan.routine { try db.write(routine) }
            try db.setSyncValue("agenda", try JSONColumn.listText(plan.agenda ?? []))
            try db.setSyncValue("finished", try JSONColumn.listText(plan.finished ?? []))
            try db.setSyncValue("training", try JSONColumn.listText([plan.training].compactMap(\.self)))
            try db.setSyncValue("bests", try JSONColumn.listText(plan.bests ?? []))

            // This Watch's own copy of its workouts is as good as the iPhone's.
            for session in plan.history {
                let own = try Int.fetchOne(db, sql: "SELECT revision FROM session WHERE id = ?", arguments: [session.id])
                if own ?? 0 < session.revision { try db.write(session) }
            }

            // What the Watch must keep: the plan, and whatever its own unsent workouts use.
            let kept = """
                (end IS NULL OR (owner = 'watch' AND NOT EXISTS (
                    SELECT 1 FROM sync_receipt WHERE session_id = session.id AND sync_receipt.revision >= session.revision
                )))
                """
            func remove(_ table: String, except ids: [UUID], or condition: String) throws {
                try db.execute(
                    sql: "DELETE FROM \(table) WHERE id NOT IN (\(ids.marks)) AND NOT (\(condition))", arguments: StatementArguments(ids)
                )
            }
            try remove("session", except: plan.history.map(\.id), or: kept)
            try remove("workout", except: plan.workouts.map(\.id), or: "id IN (SELECT workout_id FROM session WHERE workout_id IS NOT NULL AND \(kept))")
            try remove("exercise", except: plan.exercises.map(\.id), or: """
                id IN (SELECT exercise_id FROM block_exercise)
                OR id IN (SELECT backup_exercise_id FROM block_exercise WHERE backup_exercise_id IS NOT NULL)
                OR id IN (SELECT exercise_id FROM session_exercise WHERE exercise_id IS NOT NULL)
                """)
            try remove("equipment", except: plan.equipment.map(\.id), or: """
                id IN (SELECT equipment_id FROM block_exercise WHERE equipment_id IS NOT NULL)
                OR id IN (SELECT equipment_id FROM session_exercise WHERE equipment_id IS NOT NULL)
                """)
            try remove("gym", except: plan.gyms.map(\.id), or: "id IN (SELECT gym_id FROM session WHERE gym_id IS NOT NULL)")

            try db.setSyncValue("plan_source", plan.source.uuidString)
            try db.setSyncValue("plan_number", String(plan.number))
            return true
        }
    }

    // MARK: Counting

    /// Gives a changed plan its number. It follows the clock, so it still goes up
    /// after the iPhone went back to an older backup.
    public func numbered(_ plan: WatchPlan, at date: Date = .now) throws -> WatchPlan {
        try writer.write { db in
            var next = plan
            if let known = try db.syncValue("source").flatMap(UUID.init) {
                next.source = known
            } else {
                next.source = UUID()
                try db.setSyncValue("source", next.source.uuidString)
            }
            next.number = max(try db.syncValue("sent_number").flatMap(Int.init) ?? 0, Int(date.milliseconds)) + 1
            try db.setSyncValue("sent_number", String(next.number))
            return next
        }
    }
}

private extension Collection {
    /// "?, ?, ?" for a list in SQL.
    var marks: String { map { _ in "?" }.joined(separator: ", ") }
}

private extension Database {
    func confirm(_ receipt: Receipt, at date: Date) throws {
        try execute(sql: """
            INSERT INTO sync_receipt (session_id, revision, received_at) VALUES (?, ?, ?)
            ON CONFLICT(session_id) DO UPDATE SET revision = MAX(revision, excluded.revision)
            """, arguments: [receipt.sessionId, receipt.revision, date.milliseconds])
    }

    func syncValue(_ key: String) throws -> String? {
        try String.fetchOne(self, sql: "SELECT value FROM sync_state WHERE key = ?", arguments: [key])
    }

    func setSyncValue(_ key: String, _ value: String) throws {
        try execute(sql: "INSERT OR REPLACE INTO sync_state (key, value) VALUES (?, ?)", arguments: [key, value])
    }
}

private extension Database {
    /// Sorted, so that the same history always makes the same plan.
    func bestEfforts() throws -> [BestEffort] {
        try Row.fetchAll(self, sql: """
            SELECT exercise_id, meters, CASE WHEN meters IS NULL THEN set_log.calories END AS calories, MIN(seconds * 10 + COALESCE(tenths, 0)) AS time
            FROM set_log
            JOIN session_exercise ON session_exercise.id = session_exercise_id
            JOIN session_block ON session_block.id = block_id
            JOIN session ON session.id = session_id
            WHERE exercise_id IS NOT NULL AND end IS NOT NULL AND set_log.type = 'working' AND set_log.reps IS NULL
                AND seconds * 10 + COALESCE(tenths, 0) > 0 AND (meters > 0 OR set_log.calories > 0)
            GROUP BY 1, 2, 3 ORDER BY 1, 2, 3
            """).map { BestEffort(exerciseId: $0["exercise_id"], meters: $0["meters"], calories: $0["calories"], tenths: $0["time"]) }
    }
}
