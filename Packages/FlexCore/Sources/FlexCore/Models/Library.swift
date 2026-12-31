import Foundation

public enum Muscle: String, Codable, CaseIterable, Sendable {
    // In the order that lists show them
    case abdominals, abductors, adductors, biceps, calves, chest, erectorSpinae, forearms, glutes, hamstrings, hipFlexors
    case lats, lowerBack, middleBack, neck, quadriceps, rotatorCuff, serratus, shoulders, tibialis, traps, triceps

    /// Large muscles recover more slowly in the fatigue model.
    public var isLarge: Bool {
        switch self {
        case .chest, .erectorSpinae, .glutes, .hamstrings, .lats, .lowerBack, .middleBack, .quadriceps: true
        default: false
        }
    }
}

/// A smaller area of one muscle. It never counts on its own: volume and fatigue go to the whole muscle.
public enum MusclePart: String, Codable, CaseIterable, Sendable {
    case upperAbs, lowerAbs, obliques
    case upperChest, middleChest, lowerChest
    case frontDelts, sideDelts, rearDelts
    case tricepsLongHead, tricepsOuterHead
    case wristFlexors, wristExtensors
    case upperTraps, lowerTraps
    /// The gluteus medius and maximus. Saved workouts hold these names, so they stay.
    case upperGlutes, lowerGlutes
    case innerQuads, middleQuads, outerQuads
    case innerHamstrings, outerHamstrings
    case upperCalves, lowerCalves

    public var muscle: Muscle {
        switch self {
        case .upperAbs, .lowerAbs, .obliques: .abdominals
        case .upperChest, .middleChest, .lowerChest: .chest
        case .frontDelts, .sideDelts, .rearDelts: .shoulders
        case .tricepsLongHead, .tricepsOuterHead: .triceps
        case .wristFlexors, .wristExtensors: .forearms
        case .upperTraps, .lowerTraps: .traps
        case .upperGlutes, .lowerGlutes: .glutes
        case .innerQuads, .middleQuads, .outerQuads: .quadriceps
        case .innerHamstrings, .outerHamstrings: .hamstrings
        case .upperCalves, .lowerCalves: .calves
        }
    }
}

extension Muscle {
    /// Empty for muscles that FLEX does not divide.
    public var parts: [MusclePart] { MusclePart.allCases.filter { $0.muscle == self } }
}

public enum MuscleRole: String, Codable, CaseIterable, Sendable {
    /// Auxiliary muscles hold the body steady.
    case primary, secondary, auxiliary
}

public struct MuscleUse: Codable, Hashable, Sendable {
    public var muscle: Muscle
    public var role: MuscleRole
    /// The parts it works most. Empty means the whole muscle.
    public var parts: [MusclePart]

    public init(_ muscle: Muscle, _ role: MuscleRole, parts: [MusclePart] = []) {
        self.muscle = muscle
        self.role = role
        self.parts = parts
    }

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        muscle = try values.decode(Muscle.self, forKey: .muscle)
        role = try values.decode(MuscleRole.self, forKey: .role)
        parts = try values.decodeIfPresent([MusclePart].self, forKey: .parts) ?? []
    }

    /// Whether it lights up this part of the map.
    public func covers(_ part: MusclePart?) -> Bool {
        parts.isEmpty || part.map(parts.contains) == true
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
    /// Wins over the routine's rule (S39).
    public var progression: ProgressionRule?
    /// How to do it, in the user's own words: the motion, tempo and cues. Nil in files from before 0.19.
    public var notes: String?
    /// When the user bookmarked it. Nil without a bookmark (S61).
    public var bookmarkedAt: Date?

    public init(
        id: UUID = UUID(), name: String, category: ExerciseCategory = .bodybuilding,
        pattern: MovementPattern? = nil, defaultEquipment: EquipmentKind = .other,
        createdBy: Creator = .user, archivedAt: Date? = nil,
        muscles: [MuscleUse] = [], alternates: [UUID] = [], equipmentId: UUID? = nil, bar: ExerciseBar? = nil,
        progression: ProgressionRule? = nil, notes: String? = nil, bookmarkedAt: Date? = nil
    ) {
        self.bookmarkedAt = bookmarkedAt
        self.notes = notes
        self.progression = progression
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
    /// The weights on its pins. Nil means every step.
    public var stack: GearSizes?

    public init(
        id: UUID = UUID(), kind: EquipmentKind, brand: String? = nil, name: String,
        baseWeight: Weight? = nil, gymId: UUID? = nil, archivedAt: Date? = nil, stack: GearSizes? = nil
    ) {
        self.stack = stack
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
