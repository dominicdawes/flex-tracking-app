import FlexCore
import Foundation
import GRDB

// Reading and writing exercises, equipment and body weight.

extension Database {
    func write(_ exercise: Exercise) throws {
        try upsert("exercise", [
            "id": exercise.id, "name": exercise.name, "category": exercise.category.rawValue,
            "pattern": exercise.pattern?.rawValue, "default_equipment": exercise.defaultEquipment.rawValue,
            "created_by": exercise.createdBy.rawValue, "archived_at": exercise.archivedAt?.milliseconds,
            "equipment_id": exercise.equipmentId, "bar": exercise.bar?.kind.rawValue,
            "bar_weight": exercise.bar?.weight?.hundredths, "bar_unit": exercise.bar?.weight?.unit.rawValue,
            "progression": try exercise.progression.map { try JSONColumn.text($0) }, "notes": exercise.notes,
            "bookmarked_at": exercise.bookmarkedAt?.milliseconds,
        ])
        try execute(sql: "DELETE FROM exercise_muscle WHERE exercise_id = ?", arguments: [exercise.id])
        for (index, use) in exercise.muscles.enumerated() {
            try insert("exercise_muscle", [
                "exercise_id": exercise.id, "position": position(index),
                "muscle": use.muscle.rawValue, "role": use.role.rawValue,
                "parts": try use.parts.isEmpty ? nil : JSONColumn.text(use.parts),
            ])
        }
        try execute(sql: "DELETE FROM exercise_alternate WHERE exercise_id = ?", arguments: [exercise.id])
        for (index, alternate) in exercise.alternates.enumerated() {
            try insert("exercise_alternate", [
                "exercise_id": exercise.id, "alternate_id": alternate, "position": position(index),
            ])
        }
    }

    /// `condition` filters the `exercise` table.
    func exercises(where condition: String = "TRUE", _ arguments: StatementArguments = []) throws -> [Exercise] {
        let ids = "SELECT id FROM exercise WHERE \(condition)"
        let muscles = try children(
            "SELECT * FROM exercise_muscle WHERE exercise_id IN (\(ids)) ORDER BY position",
            arguments, of: "exercise_id"
        ) { row in
            MuscleUse(
                try row.value("muscle"), try row.value("role"),
                parts: try (row["parts"] as String?).map { try JSONColumn.value($0) } ?? []
            )
        }
        let alternates = try children(
            "SELECT * FROM exercise_alternate WHERE exercise_id IN (\(ids)) ORDER BY position",
            arguments, of: "exercise_id"
        ) { $0["alternate_id"] as UUID }
        return try Row.fetchAll(
            self, sql: "SELECT * FROM exercise WHERE \(condition) ORDER BY name COLLATE NOCASE, id", arguments: arguments
        ).map { row in
            let id: UUID = row["id"]
            let barWeight = try (row["bar_weight"] as Int?).map { Weight(hundredths: $0, unit: try row.value("bar_unit")) }
            return Exercise(
                id: id, name: row["name"], category: try row.value("category"),
                pattern: (row["pattern"] as String?) == nil ? nil : try row.value("pattern"),
                defaultEquipment: try row.value("default_equipment"), createdBy: try row.value("created_by"),
                archivedAt: row.date("archived_at"), muscles: muscles[id] ?? [], alternates: alternates[id] ?? [],
                equipmentId: row["equipment_id"], bar: try row.optional("bar").map { ExerciseBar($0, weight: barWeight) },
                progression: try (row["progression"] as String?).map { try JSONColumn.value($0) }, notes: row["notes"],
                bookmarkedAt: row.date("bookmarked_at")
            )
        }
    }

    func write(_ equipment: Equipment) throws {
        try upsert("equipment", [
            "id": equipment.id, "kind": equipment.kind.rawValue, "brand": equipment.brand, "name": equipment.name,
            "base_weight": equipment.baseWeight?.hundredths, "unit": equipment.baseWeight?.unit.rawValue,
            "gym_id": equipment.gymId, "archived_at": equipment.archivedAt?.milliseconds,
            "stack": try equipment.stack.map { try JSONColumn.text($0) },
        ])
    }

    func equipment() throws -> [Equipment] {
        try Row.fetchAll(self, sql: "SELECT * FROM equipment ORDER BY name COLLATE NOCASE, brand, id").map { row in
            Equipment(
                id: row["id"], kind: try row.value("kind"), brand: row["brand"], name: row["name"],
                baseWeight: try row.weight("base_weight"), gymId: row["gym_id"], archivedAt: row.date("archived_at"),
                stack: try (row["stack"] as String?).map { try JSONColumn.value($0) }
            )
        }
    }

    func write(_ bodyWeight: BodyWeight) throws {
        try upsert("body_weight", [
            "id": bodyWeight.id, "date": bodyWeight.date.milliseconds,
            "value": bodyWeight.weight.hundredths, "unit": bodyWeight.weight.unit.rawValue,
        ])
    }

    func bodyWeights() throws -> [BodyWeight] {
        try Row.fetchAll(self, sql: "SELECT * FROM body_weight ORDER BY date, id").map { row in
            BodyWeight(
                id: row["id"], date: Date(milliseconds: row["date"]),
                weight: Weight(hundredths: row["value"], unit: try row.value("unit"))
            )
        }
    }

    func write(_ bodyFat: BodyFat) throws {
        try upsert("body_fat", ["id": bodyFat.id, "date": bodyFat.date.milliseconds, "percent": bodyFat.percent])
    }

    func bodyFats() throws -> [BodyFat] {
        try Row.fetchAll(self, sql: "SELECT * FROM body_fat ORDER BY date, id").map { row in
            BodyFat(id: row["id"], date: Date(milliseconds: row["date"]), percent: row["percent"])
        }
    }

    func write(_ profile: Profile) throws {
        try upsert("profile", [
            "id": 1, "name": profile.name, "height": profile.height?.tenths,
            "height_unit": profile.height?.unit.rawValue, "goals": try JSONColumn.listText(profile.goals),
            "weight_goal": try profile.weightGoal.map { try JSONColumn.text($0) },
            "weekly_goals": try profile.weeklyGoals.map { try JSONColumn.listText($0) },
            "equipment": try profile.equipment.map { try JSONColumn.listText($0) },
            "sex": profile.sex?.rawValue,
        ])
    }

    func profile() throws -> Profile {
        guard let row = try Row.fetchOne(self, sql: "SELECT * FROM profile") else { return Profile() }
        let height: Height? = try (row["height"] as Int?).map { Height(tenths: $0, unit: try row.value("height_unit")) }
        return Profile(
            name: row["name"], height: height, goals: try JSONColumn.list(row["goals"]),
            weightGoal: try (row["weight_goal"] as String?).map { try JSONColumn.value($0) },
            weeklyGoals: try (row["weekly_goals"] as String?).map { try JSONColumn.list($0) },
            equipment: try (row["equipment"] as String?).map { try JSONColumn.list($0) },
            sex: (row["sex"] as String?).flatMap(Sex.init)
        )
    }

    func write(_ gym: Gym) throws {
        try upsert("gym", ["id": gym.id, "name": gym.name, "archived_at": gym.archivedAt?.milliseconds, "gear": try gym.gear.map { try JSONColumn.text($0) }])
    }

    func gyms(where condition: String = "TRUE", _ arguments: StatementArguments = []) throws -> [Gym] {
        try Row.fetchAll(
            self, sql: "SELECT * FROM gym WHERE \(condition) ORDER BY name COLLATE NOCASE, id", arguments: arguments
        ).map { row in
            Gym(id: row["id"], name: row["name"], archivedAt: row.date("archived_at"), gear: try (row["gear"] as String?).map { try JSONColumn.value($0) })
        }
    }

    func write(_ machine: GymMachine) throws {
        try execute(
            sql: "INSERT OR REPLACE INTO gym_machine (gym_id, exercise_id, equipment_id) VALUES (?, ?, ?)",
            arguments: [machine.gymId, machine.exerciseId, machine.equipmentId]
        )
    }

    func gymMachines() throws -> [GymMachine] {
        try Row.fetchAll(self, sql: "SELECT * FROM gym_machine ORDER BY gym_id, exercise_id").map { row in
            GymMachine(gymId: row["gym_id"], exerciseId: row["exercise_id"], equipmentId: row["equipment_id"])
        }
    }
}
