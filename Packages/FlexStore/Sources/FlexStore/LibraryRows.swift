import FlexCore
import Foundation
import GRDB

// Reading and writing exercises, equipment and body weight.

extension Database {
    func write(_ exercise: Exercise) throws {
        try upsert("exercise", [
            "id": exercise.id, "name": exercise.name, "category": exercise.category.rawValue,
            "pattern": exercise.pattern?.rawValue, "default_equipment": exercise.defaultEquipment.rawValue,
            "is_custom": exercise.isCustom, "archived_at": exercise.archivedAt?.milliseconds,
        ])
        try execute(sql: "DELETE FROM exercise_muscle WHERE exercise_id = ?", arguments: [exercise.id])
        for (index, use) in exercise.muscles.enumerated() {
            try insert("exercise_muscle", [
                "exercise_id": exercise.id, "position": position(index),
                "muscle": use.muscle.rawValue, "role": use.role.rawValue,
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
        ) { MuscleUse(try $0.value("muscle"), try $0.value("role")) }
        let alternates = try children(
            "SELECT * FROM exercise_alternate WHERE exercise_id IN (\(ids)) ORDER BY position",
            arguments, of: "exercise_id"
        ) { $0["alternate_id"] as UUID }
        return try Row.fetchAll(
            self, sql: "SELECT * FROM exercise WHERE \(condition) ORDER BY name COLLATE NOCASE, id", arguments: arguments
        ).map { row in
            let id: UUID = row["id"]
            return Exercise(
                id: id, name: row["name"], category: try row.value("category"),
                pattern: (row["pattern"] as String?) == nil ? nil : try row.value("pattern"),
                defaultEquipment: try row.value("default_equipment"), isCustom: row["is_custom"],
                archivedAt: row.date("archived_at"), muscles: muscles[id] ?? [], alternates: alternates[id] ?? []
            )
        }
    }

    func write(_ equipment: Equipment) throws {
        try upsert("equipment", [
            "id": equipment.id, "kind": equipment.kind.rawValue, "brand": equipment.brand, "name": equipment.name,
            "base_weight": equipment.baseWeight?.hundredths, "unit": equipment.baseWeight?.unit.rawValue,
            "archived_at": equipment.archivedAt?.milliseconds,
        ])
    }

    func equipment() throws -> [Equipment] {
        try Row.fetchAll(self, sql: "SELECT * FROM equipment ORDER BY name COLLATE NOCASE, brand, id").map { row in
            Equipment(
                id: row["id"], kind: try row.value("kind"), brand: row["brand"], name: row["name"],
                baseWeight: try row.weight("base_weight"), archivedAt: row.date("archived_at")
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
}
