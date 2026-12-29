import Foundation

public enum WeightUnit: String, Codable, CaseIterable, Sendable {
    case lb, kg

    static let kilogramsPerPound = 0.45359237
}

/// A weight exactly as the user typed it: whole hundredths plus the unit.
/// Convert to kilograms only for calculations, never for storage.
public struct Weight: Codable, Hashable, Sendable {
    public var hundredths: Int
    public var unit: WeightUnit

    public init(hundredths: Int, unit: WeightUnit) {
        self.hundredths = hundredths
        self.unit = unit
    }

    /// Reads typed text such as "135", "57.5" or "-20". Returns nil for anything
    /// else, including more than two decimals, so nothing is silently rounded.
    public init?(text: String, unit: WeightUnit) {
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        let isNegative = trimmed.hasPrefix("-")
        let parts = trimmed.dropFirst(isNegative ? 1 : 0)
            .split(separator: ".", omittingEmptySubsequences: false)
        let isNumber = parts.allSatisfy { $0.allSatisfy { ("0"..."9").contains($0) } }
        guard (1...2).contains(parts.count), isNumber,
              let whole = Int(parts[0]), whole <= 1_000_000
        else { return nil }
        var fraction = 0
        if parts.count == 2 {
            guard (1...2).contains(parts[1].count), let digits = Int(parts[1]) else { return nil }
            fraction = parts[1].count == 1 ? digits * 10 : digits
        }
        let magnitude = whole * 100 + fraction
        self.init(hundredths: isNegative ? -magnitude : magnitude, unit: unit)
    }

    public var kilograms: Double {
        let value = Double(hundredths) / 100
        return unit == .kg ? value : value * WeightUnit.kilogramsPerPound
    }

    /// For display only. Always convert from the original, so rounding never builds up.
    public func converted(to target: WeightUnit) -> Weight {
        guard target != unit else { return self }
        let factor = target == .kg ? WeightUnit.kilogramsPerPound : 1 / WeightUnit.kilogramsPerPound
        return Weight(hundredths: Int((Double(hundredths) * factor).rounded()), unit: target)
    }

    /// The number without its unit: "135", "57.5", "2.25".
    public var text: String {
        let magnitude = abs(hundredths)
        let whole = "\(hundredths < 0 ? "-" : "")\(magnitude / 100)"
        let fraction = magnitude % 100
        if fraction == 0 { return whole }
        if fraction % 10 == 0 { return "\(whole).\(fraction / 10)" }
        return "\(whole).\(fraction < 10 ? "0" : "")\(fraction)"
    }
}

/// How a load was entered. Every number is in hundredths of the load's unit.
public struct LoadParts: Codable, Hashable, Sendable {
    public var bar: Int?
    public var plates: Int?
    /// A machine's starting weight at the time of the set.
    public var base: Int?
    public var perHand: Int?
    /// How many hands hold `perHand`. One for single-arm work.
    public var hands: Int
    /// Added to bodyweight, or negative for assistance.
    public var bodyweightChange: Int?
    public var band: String?
    public var bandResistance: Int?
    /// Whether the band helps with the movement. Kept apart, because a band may have no known resistance.
    public var bandHelps: Bool?
    /// The plates on one side or on the stack, when the user entered plates.
    public var stack: [Int]?
    public var loading: PlateLoading?

    public init(
        bar: Int? = nil, plates: Int? = nil, base: Int? = nil, perHand: Int? = nil, hands: Int = 2,
        bodyweightChange: Int? = nil, band: String? = nil, bandResistance: Int? = nil, bandHelps: Bool? = nil,
        stack: [Int]? = nil, loading: PlateLoading? = nil
    ) {
        self.bar = bar
        self.plates = plates
        self.base = base
        self.perHand = perHand
        self.hands = hands
        self.bodyweightChange = bodyweightChange
        self.band = band
        self.bandResistance = bandResistance
        self.bandHelps = bandHelps
        self.stack = stack
        self.loading = loading
    }

    public var total: Int {
        (bar ?? 0) + (plates ?? 0) + (base ?? 0) + (perHand ?? 0) * hands
            + (bodyweightChange ?? 0) + (bandResistance ?? 0)
    }
}

public struct Load: Codable, Hashable, Sendable {
    public var total: Weight
    public var parts: LoadParts?

    public init(_ total: Weight) {
        self.total = total
    }

    public init(parts: LoadParts, unit: WeightUnit) {
        self.total = Weight(hundredths: parts.total, unit: unit)
        self.parts = parts
    }
}

extension WeightUnit {
    /// For charts and totals only, never for storage.
    public func value(ofKilograms kilograms: Double) -> Double {
        self == .kg ? kilograms : kilograms / Self.kilogramsPerPound
    }
}
