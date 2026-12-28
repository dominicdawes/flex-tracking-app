import Foundation

public enum Muscle: String, Codable, CaseIterable, Sendable {
    case abdominals, abductors, adductors, biceps, calves, chest, forearms, glutes, hamstrings
    case lats, lowerBack, middleBack, neck, quadriceps, shoulders, traps, triceps

    /// Large muscles recover more slowly in the fatigue model.
    public var isLarge: Bool {
        switch self {
        case .chest, .glutes, .hamstrings, .lats, .lowerBack, .middleBack, .quadriceps: true
        default: false
        }
    }
}

public enum MuscleRole: String, Codable, CaseIterable, Sendable {
    /// Auxiliary muscles hold the body steady.
    case primary, secondary, auxiliary
}

public struct MuscleUse: Codable, Hashable, Sendable {
    public var muscle: Muscle
    public var role: MuscleRole

    public init(_ muscle: Muscle, _ role: MuscleRole) {
        self.muscle = muscle
        self.role = role
    }
}

public enum ExerciseCategory: String, Codable, CaseIterable, Sendable {
    case bodybuilding, athletic, sportSpecific, recovery
}

public enum MovementPattern: String, Codable, CaseIterable, Sendable {
    case push, pull, hold
}

public enum EquipmentKind: String, Codable, CaseIterable, Sendable {
    case barbell, machine, dumbbell, band, bodyweight, other
}

public struct Exercise: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var name: String
    public var category: ExerciseCategory
    public var pattern: MovementPattern?
    public var defaultEquipment: EquipmentKind
    public var createdBy: Creator
    /// Archived exercises leave the library but stay in history.
    public var archivedAt: Date?
    public var muscles: [MuscleUse]
    /// Best alternate first.
    public var alternates: [UUID]
    /// The machine used at any gym that has no pick of its own.
    public var equipmentId: UUID?
    /// For barbell exercises. Nil means a standard barbell.
    public var bar: ExerciseBar?

    public init(
        id: UUID = UUID(), name: String, category: ExerciseCategory = .bodybuilding,
        pattern: MovementPattern? = nil, defaultEquipment: EquipmentKind = .other,
        createdBy: Creator = .user, archivedAt: Date? = nil,
        muscles: [MuscleUse] = [], alternates: [UUID] = [], equipmentId: UUID? = nil, bar: ExerciseBar? = nil
    ) {
        self.id = id
        self.name = name
        self.category = category
        self.pattern = pattern
        self.defaultEquipment = defaultEquipment
        self.createdBy = createdBy
        self.archivedAt = archivedAt
        self.muscles = muscles
        self.alternates = alternates
        self.equipmentId = equipmentId
        self.bar = bar
    }

    /// Drops a machine or bar that no longer fits the kind of equipment.
    public mutating func dropUnusedGear() {
        if defaultEquipment != .machine { equipmentId = nil }
        if defaultEquipment != .barbell { bar = nil }
    }
}

public struct Equipment: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var kind: EquipmentKind
    public var brand: String?
    public var name: String
    /// A machine's starting weight, or a bar's weight.
    public var baseWeight: Weight?
    /// The gym a machine stands in. Nil when the user has not said.
    public var gymId: UUID?
    public var archivedAt: Date?

    public init(
        id: UUID = UUID(), kind: EquipmentKind, brand: String? = nil, name: String,
        baseWeight: Weight? = nil, gymId: UUID? = nil, archivedAt: Date? = nil
    ) {
        self.id = id
        self.kind = kind
        self.brand = brand
        self.name = name
        self.baseWeight = baseWeight
        self.gymId = gymId
        self.archivedAt = archivedAt
    }

    /// "Hammer Strength Leg Press"
    /// Another gym's machine never fills in by itself, because its weight would be wrong.
    public func canFillIn(at gym: UUID?) -> Bool {
        gymId == nil || gym == nil || gymId == gym
    }

    public var fullName: String {
        [brand, name].compactMap { $0 }.joined(separator: " ")
    }
}

public struct BodyWeight: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var date: Date
    public var weight: Weight

    public init(id: UUID = UUID(), date: Date, weight: Weight) {
        self.id = id
        self.date = date
        self.weight = weight
    }
}
