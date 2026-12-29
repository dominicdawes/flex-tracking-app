import Foundation

/// How plates go on: the same on both sides, on one side, or in a single stack.
public enum PlateLoading: String, Codable, CaseIterable, Sendable {
    case bothSides, oneSide, singleStack

    /// How many times each plate the user adds is counted.
    public var count: Int { self == .bothSides ? 2 : 1 }

    public var title: String {
        switch self {
        case .bothSides: "Both sides"
        case .oneSide: "One side"
        case .singleStack: "Single stack"
        }
    }
}

public enum Bar: String, Codable, CaseIterable, Sendable {
    case barbell, training, trapBar, ezBar, none

    public var title: String {
        switch self {
        case .barbell: "Standard barbell"
        case .training: "Training barbell"
        case .trapBar: "Hex bar"
        case .ezBar: "EZ bar"
        case .none: "No bar"
        }
    }

    /// The usual weight. Bars vary, so the user can change it.
    public func usualWeight(_ unit: WeightUnit) -> Weight {
        let pounds = unit == .lb
        let whole = switch self {
        case .barbell: pounds ? 45 : 20
        case .training: pounds ? 35 : 15
        case .ezBar: pounds ? 25 : 10
        case .trapBar: pounds ? 60 : 25
        case .none: 0
        }
        return Weight(hundredths: whole * 100, unit: unit)
    }
}

/// The bar an exercise is done with. No weight means the usual one for that bar.
public struct ExerciseBar: Codable, Hashable, Sendable {
    public var kind: Bar
    public var weight: Weight?

    public init(_ kind: Bar = .barbell, weight: Weight? = nil) {
        self.kind = kind
        self.weight = weight
    }

    /// A custom weight keeps the unit it was typed in.
    public func weight(in unit: WeightUnit) -> Weight { weight ?? kind.usualWeight(unit) }

    /// "Hex bar, 55 lb".
    public func summary(in unit: WeightUnit) -> String {
        let weight = weight(in: unit)
        return kind == .none ? kind.title : "\(kind.title), \(weight.text) \(weight.unit.rawValue)"
    }
}

/// Every number is in hundredths of the unit.
public enum PlateMath {
    /// Largest first.
    public static func sizes(_ unit: WeightUnit) -> [Int] {
        unit == .lb ? [4_500, 3_500, 2_500, 1_000, 500, 250] : [2_500, 2_000, 1_500, 1_000, 500, 250, 125]
    }

    /// The fewest plates that add up to `amount`, largest first, and what is
    /// left when no plates can make it exactly.
    public static func fewest(for amount: Int, unit: WeightUnit, sizes own: [Int]? = nil) -> (plates: [Int], missing: Int) {
        let sizes = own ?? sizes(unit)
        // Steps that every size fits into. A gym can have an odd plate.
        func common(_ a: Int, _ b: Int) -> Int { b == 0 ? a : common(b, a % b) }
        let step = max(sizes.reduce(0, common), 1)
        guard amount > 0 else { return ([], amount) }
        let steps = min(amount, 200_000) / step
        // Taking the largest first is not always fewest: 60 is 35 + 25, not 45 + 10 + 5.
        var best: [(count: Int, size: Int)] = [(0, 0)]
        for place in 0..<steps {
            let total = (place + 1) * step
            var choice = (count: Int.max, size: 0)
            for size in sizes where size <= total {
                let rest = best[(total - size) / step].count
                if rest != Int.max, rest + 1 < choice.count { choice = (rest + 1, size) }
            }
            best.append(choice)
        }
        // Without small plates, some totals cannot be made. Take the closest below.
        var plates: [Int] = [], place = best.lastIndex { $0.count != Int.max } ?? 0
        let missing = amount - place * step
        while place > 0 {
            plates.append(best[place].size)
            place -= best[place].size / step
        }
        return (plates.sorted(by: >), missing)
    }

    /// "45 + 10 + 2.5"
    public static func text(_ plates: [Int], unit: WeightUnit) -> String {
        plates.sorted(by: >).map { Weight(hundredths: $0, unit: unit).text }.joined(separator: " + ")
    }
}

/// How one exercise is loaded today, and whether the user enters a weight or plates.
public struct LoadSetup: Codable, Hashable, Sendable {
    public var kind: EquipmentKind
    public var unit: WeightUnit
    /// The machine's own weight.
    public var base: Weight?
    public var bar: Weight?
    /// Dumbbells held at once.
    public var hands = 2
    public var usesPlates = false
    public var loading = PlateLoading.bothSides
    /// What this gym has. Nil means the usual plates.
    public var plateSizes: GearSizes?
    /// The dumbbells here, or the pins of this machine. Nil means every step.
    public var choices: GearSizes?

    public init(kind: EquipmentKind, unit: WeightUnit, base: Weight? = nil) {
        self.kind = kind
        self.unit = unit
        self.base = kind == .machine ? base : nil
        bar = kind == .barbell ? Bar.barbell.usualWeight(unit) : nil
    }

    /// Carries over how the exercise was loaded last time.
    public init(kind: EquipmentKind, unit: WeightUnit, base: Weight?, last: Load?) {
        self.init(kind: kind, unit: last?.total.unit ?? unit, base: base)
        guard let last, let parts = last.parts else { return }
        if kind == .dumbbell { hands = parts.hands }
        guard parts.stack != nil, canUsePlates else { return }
        usesPlates = true
        loading = parts.loading ?? .bothSides
        if kind == .barbell { bar = parts.bar.map { Weight(hundredths: $0, unit: last.total.unit) } }
    }

    /// Dumbbells and pin machines have no plates to add. A pin machine looks the
    /// same as a plate-loaded one here, so every machine offers the choice.
    public var canUsePlates: Bool { kind == .barbell || kind == .machine }

    private func amount(_ weight: Weight?) -> Int? {
        weight.map { $0.converted(to: unit).hundredths }
    }

    /// The load for the number the user reads on the machine, dumbbell or bar.
    public func load(selected: Weight) -> Load {
        var setup = self
        setup.unit = selected.unit
        switch kind {
        case .machine:
            guard let base = setup.amount(base) else { return Load(selected) }
            return Load(parts: LoadParts(plates: selected.hundredths, base: base), unit: selected.unit)
        case .dumbbell:
            return Load(parts: LoadParts(perHand: selected.hundredths, hands: hands), unit: selected.unit)
        case .bodyweight:
            return Load(parts: LoadParts(bodyweightChange: selected.hundredths), unit: selected.unit)
        case .barbell, .band, .other:
            return Load(selected)
        }
    }

    /// The load for the plates on one side, or on the stack.
    public func load(plates: [Int]) -> Load {
        Load(parts: LoadParts(
            bar: amount(bar), plates: plates.reduce(0, +) * loading.count, base: amount(base),
            stack: plates.sorted(by: >), loading: loading
        ), unit: unit)
    }

    /// The same weight or plates, worked out again with this setup, such as after
    /// picking another machine. Bands stay on.
    public func load(again old: Load) -> Load {
        let load = if usesPlates, let stack = old.parts?.stack, old.total.unit == unit {
            load(plates: stack)
        } else {
            load(selected: old.selected)
        }
        return load.keepingBands(of: old)
    }

    /// The fewest plates for a load, and whether they make it exactly.
    public func plates(for load: Load?) -> (plates: [Int], isExact: Bool) {
        if let stack = load?.parts?.stack, load?.total.unit == unit, load?.parts?.loading == loading { return (stack, true) }
        guard let selected = load?.selected.converted(to: unit) else { return ([], true) }
        let onPlates = selected.hundredths - (amount(bar) ?? 0)
        let side = PlateMath.fewest(for: max(0, onPlates / loading.count), unit: unit, sizes: plates)
        return (side.plates, side.missing == 0 && onPlates >= 0 && onPlates % loading.count == 0)
    }

    /// The small line under the large weight: "220 lb with the machine".
    public func detail(for load: Load?) -> String? {
        guard let load, let parts = load.parts else { return nil }
        let unit = load.total.unit
        func text(_ hundredths: Int) -> String { "\(Weight(hundredths: hundredths, unit: unit).text) \(unit.rawValue)" }
        var lines: [String] = []
        if let stack = parts.stack {
            let plates = stack.isEmpty ? "No plates" : PlateMath.text(stack, unit: unit)
            lines.append(stack.isEmpty || parts.loading != .bothSides ? plates : "\(plates) per side")
            if let bar = parts.bar, bar > 0 { lines.append("\(text(bar)) bar") }
        }
        if let base = parts.base, base > 0 { lines.append("\(text(load.total.hundredths)) with the machine") }
        if parts.perHand != nil, parts.hands > 1 { lines.append("\(text(load.total.hundredths)) together") }
        if let band = parts.band { lines.append(parts.bandHelps == true ? "\(band) band helping" : "\(band) band") }
        return lines.isEmpty ? nil : lines.joined(separator: " · ")
    }
}

extension Load {
    /// A new weight with the bands that are already on.
    public func keepingBands(of old: Load?) -> Load {
        guard let bands = old?.parts, bands.band != nil else { return self }
        var parts = parts ?? LoadParts(plates: total.hundredths)
        parts.band = bands.band
        parts.bandHelps = bands.bandHelps
        parts.bandResistance = bands.bandResistance.flatMap { resistance in
            old.map { Weight(hundredths: resistance, unit: $0.total.unit).converted(to: total.unit).hundredths }
        }
        return Load(parts: parts, unit: total.unit)
    }

    /// Adds bands to a load, or takes them off with none. Helping bands count
    /// against the weight, as in an assisted pull-up.
    public func with(bands: [Equipment], isHelping: Bool) -> Load? {
        var parts = parts ?? LoadParts(plates: total.hundredths)
        parts.band = bands.isEmpty ? nil : bands.map(\.name).joined(separator: " + ")
        let known = bands.compactMap { $0.baseWeight?.converted(to: total.unit).hundredths }
        let sum = known.reduce(0, +)
        parts.bandResistance = known.isEmpty ? nil : isHelping ? -sum : sum
        parts.bandHelps = bands.isEmpty ? nil : isHelping
        return Load(parts: parts, unit: total.unit)
    }
}
