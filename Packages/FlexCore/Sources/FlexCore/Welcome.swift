import Foundation

/// The welcome flow (S22), one question at a time, then Apple Health and the location.
/// Raw values follow `welcome-` in `FLEXScreen` names.
public enum WelcomeStep: String, CaseIterable, Codable, Sendable {
    case name, height, weight
    case bodyFat = "body-fat"
    case goals, health, location

    /// The ones that Profile lists under "You".
    public static let questions = allCases.filter { !$0.isPermission }

    /// Asks for something of iOS, and not about the user.
    public var isPermission: Bool { self == .health || self == .location }

    public var number: Int { Self.allCases.firstIndex(of: self)! + 1 }

    public var next: WelcomeStep? {
        number < Self.allCases.count ? Self.allCases[number] : nil
    }

    public var previous: WelcomeStep? {
        number > 1 ? Self.allCases[number - 2] : nil
    }

    /// The question, whose second part is shown in italics.
    public var question: (lead: String, accent: String) {
        switch self {
        case .name: ("Tell me about", "yourself")
        case .height: ("How tall", "are you?")
        case .weight: ("What do you", "weigh?")
        case .bodyFat: ("Your body", "fat level")
        case .goals: ("What are you", "training for?")
        case .health: ("Use Apple", "Health?")
        case .location: ("Use your", "location?")
        }
    }

    public var hint: String {
        switch self {
        case .name: "Your sex picks the body on your muscle maps. All of it stays on this iPhone."
        case .height: "Used only for your own body stats."
        case .weight: "The start of your body weight chart. Drag the ruler to set it."
        case .bodyFat: "Pick the closest picture or type a number. It is a rough estimate, not medical advice."
        case .goals: "Pick as many as you like."
        case .health: "iOS asks what FLEX may use. FLEX works without it, and you can change this in Profile."
        case .location: "Only while FLEX is open. FLEX works without it, and you can change this in Settings."
        }
    }

    /// The row title in Profile.
    public var title: String {
        switch self {
        case .name: "About you"
        case .height: "Height"
        case .weight: "Body weight"
        case .bodyFat: "Body fat"
        case .goals: "Goals"
        case .health: "Apple Health"
        case .location: "Location"
        }
    }
}

/// The marks on the body weight ruler (S18), half a pound or kilogram apart.
public struct WeightRuler: Equatable, Sendable {
    public static let ticksPerUnit = 2
    public let unit: WeightUnit

    public init(unit: WeightUnit) {
        self.unit = unit
    }

    public var ticks: ClosedRange<Int> {
        let range = unit == .lb ? 50...800 : 20...360
        return range.lowerBound * Self.ticksPerUnit...range.upperBound * Self.ticksPerUnit
    }

    public func weight(at tick: Int) -> Weight {
        Weight(hundredths: tick * 100 / Self.ticksPerUnit, unit: unit)
    }

    /// The closest mark, for a weight in either unit.
    public func tick(nearest weight: Weight) -> Int {
        let hundredths = Double(weight.converted(to: unit).hundredths)
        let tick = Int((hundredths * Double(Self.ticksPerUnit) / 100).rounded())
        return min(max(tick, ticks.lowerBound), ticks.upperBound)
    }

    /// Where the ruler starts when no weight is known. Only a starting point.
    public var start: Weight {
        Weight(hundredths: unit == .lb ? 16_000 : 7_300, unit: unit)
    }
}

extension Height {
    public static func start(_ unit: HeightUnit) -> Height {
        Height(tenths: unit == .inches ? 680 : 1_730, unit: unit)
    }

    /// Whole inches or centimeters that the picker offers.
    public static func choices(_ unit: HeightUnit) -> ClosedRange<Int> {
        unit == .inches ? 36...95 : 90...242
    }

    /// The closest whole inch or centimeter that the picker offers.
    public func picked(in target: HeightUnit) -> Height {
        let inches = unit == .inches ? Double(tenths) / 10 : Double(tenths) / 25.4
        let whole = Int((target == .inches ? inches : unit == .centimeters ? Double(tenths) / 10 : inches * 2.54).rounded())
        let choices = Self.choices(target)
        return Height(tenths: min(max(whole, choices.lowerBound), choices.upperBound) * 10, unit: target)
    }
}

/// Rough body fat ranges for the picture picker (S19). The same look sits about
/// eight points higher for women. Starting values, not measurements.
public enum BodyFatScale: String, CaseIterable, Sendable {
    case men, women

    public var title: String { rawValue.capitalized }

    /// The ranges to show first.
    public init(_ sex: Sex?) { self = sex == .female ? .women : .men }

    public var ranges: [BodyFatRange] {
        let shift = self == .men ? 0 : 8
        let bounds: [(Int, Int?)] = [(8, 12), (13, 17), (18, 22), (23, 27), (28, 34), (35, nil)]
        return bounds.enumerated().map { level, bound in
            BodyFatRange(level: level, lower: bound.0 + shift, upper: bound.1.map { $0 + shift })
        }
    }

    /// The picture for a percentage, or nil when it is leaner than all of them.
    public func range(for percent: Double) -> BodyFatRange? {
        ranges.last { Double($0.lower) <= percent }
    }
}

public struct BodyFatRange: Hashable, Identifiable, Sendable {
    /// 0 is the leanest picture.
    public let level: Int
    public let lower: Int
    /// Nil for the last, open range.
    public let upper: Int?

    public var id: Int { level }

    public var text: String { upper.map { "\(lower)–\($0)%" } ?? "\(lower)%+" }

    public var spoken: String { upper.map { "\(lower) to \($0) percent" } ?? "\(lower) percent or more" }

    /// What picking the picture saves.
    public var estimate: Double { Double(upper.map { (lower + $0) / 2 } ?? lower + 3) }
}

extension BodyFat {
    public static let allowed = 3.0...60.0

    /// Reads "18", "18.5" or "18,5". Nil for anything else or out of range.
    public static func percent(typed text: String) -> Double? {
        let trimmed = text.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")
        guard trimmed.allSatisfy({ $0 == "." || ("0"..."9").contains($0) }),
              let value = Double(trimmed), allowed.contains(value)
        else { return nil }
        return (value * 10).rounded() / 10
    }

    /// "18" or "18.5"
    public static func text(_ percent: Double) -> String {
        percent == percent.rounded() ? "\(Int(percent))" : "\(percent)"
    }
}
