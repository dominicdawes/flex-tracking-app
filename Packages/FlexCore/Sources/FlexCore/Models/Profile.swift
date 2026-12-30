import Foundation

public enum Goal: String, Codable, CaseIterable, Sendable {
    case buildMuscle, getStronger, loseFat, conditioning, hybrid, sport, pilates, recovery, stayHealthy
}

/// Picks the body on the muscle maps, and which body fat pictures come first.
public enum Sex: String, Codable, CaseIterable, Sendable {
    case female, male

    public var title: String { rawValue.capitalized }
}

public enum HeightUnit: String, Codable, Sendable {
    case inches, centimeters
}

/// Height as typed, in tenths of its unit.
public struct Height: Codable, Hashable, Sendable {
    public var tenths: Int
    public var unit: HeightUnit

    public init(tenths: Int, unit: HeightUnit) {
        self.tenths = tenths
        self.unit = unit
    }

    /// `5 ft 10 in` or `178 cm`
    public var text: String {
        func short(_ tenths: Int) -> String { tenths % 10 == 0 ? "\(tenths / 10)" : "\(tenths / 10).\(tenths % 10)" }
        return switch unit {
        case .inches: "\(tenths / 120) ft \(short(tenths % 120)) in"
        case .centimeters: "\(short(tenths)) cm"
        }
    }
}

/// The user. Everything is optional, because every welcome step can be skipped.
public struct Profile: Codable, Hashable, Sendable {
    public var name: String
    public var height: Height?
    public var goals: [Goal]
    public var weightGoal: BodyWeightGoal?
    /// Oldest first. Nil before version 7 of the database.
    public var weeklyGoals: [WeeklyGoal]?
    /// What the user can train with (S17). Nil means everything.
    public var equipment: [EquipmentKind]?
    /// Nil when the user did not say.
    public var sex: Sex?

    public init(name: String = "", height: Height? = nil, goals: [Goal] = [], weightGoal: BodyWeightGoal? = nil, weeklyGoals: [WeeklyGoal]? = nil, equipment: [EquipmentKind]? = nil, sex: Sex? = nil) {
        self.sex = sex
        self.equipment = equipment
        self.name = name
        self.height = height
        self.goals = goals
        self.weightGoal = weightGoal
        self.weeklyGoals = weeklyGoals
    }
}

/// An estimate the user picked or typed. Never a measurement by FLEX.
public struct BodyFat: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var date: Date
    public var percent: Double

    public init(id: UUID = UUID(), date: Date, percent: Double) {
        self.id = id
        self.date = date
        self.percent = percent
    }
}
