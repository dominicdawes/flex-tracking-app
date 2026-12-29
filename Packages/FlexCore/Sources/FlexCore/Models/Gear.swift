import Foundation

/// The weights that exist somewhere: plates, dumbbells, or the pins of one
/// machine, with uneven steps if need be (S37). In hundredths, smallest first.
public struct GearSizes: Codable, Hashable, Sendable {
    public let unit: WeightUnit
    public let sizes: [Int]

    public init(_ sizes: [Int], unit: WeightUnit) {
        self.unit = unit
        self.sizes = Array(Set(sizes.filter { $0 > 0 })).sorted()
    }

    /// Reads "5-50 by 5, 60, 70". Nil when any part makes no sense.
    public init?(text: String, unit: WeightUnit) {
        var sizes: [Int] = []
        for part in text.lowercased().split(separator: ",") {
            let halves = part.components(separatedBy: "by").map { $0.trimmingCharacters(in: .whitespaces) }
            let ends = halves[0].split(omittingEmptySubsequences: false, whereSeparator: { "-–—".contains($0) }).map { Weight(text: $0.trimmingCharacters(in: .whitespaces), unit: unit)?.hundredths ?? -1 }
            guard halves.count <= 2, (1...2).contains(ends.count), ends.allSatisfy({ $0 > 0 && $0 <= 200_000 }) else { return nil }
            if ends.count == 1 {
                guard halves.count == 1 else { return nil }
                sizes.append(ends[0])
            } else {
                guard halves.count == 2, let step = Weight(text: halves[1], unit: unit)?.hundredths, step > 0, ends[1] > ends[0], (ends[1] - ends[0]) / step <= 400
                else { return nil }
                sizes += Array(stride(from: ends[0], through: ends[1], by: step))
            }
        }
        guard !sizes.isEmpty else { return nil }
        self.init(sizes, unit: unit)
    }

    /// The shortest way to type them again.
    public var text: String {
        var parts: [String] = [], index = 0
        func name(_ size: Int) -> String { Weight(hundredths: size, unit: unit).text }
        while index < sizes.count {
            var end = index + 1
            if end < sizes.count {
                let step = sizes[end] - sizes[index]
                while end + 1 < sizes.count, sizes[end + 1] - sizes[end] == step { end += 1 }
                if end - index >= 2 {
                    parts.append("\(name(sizes[index]))-\(name(sizes[end])) by \(name(step))")
                    index = end + 1
                    continue
                }
            }
            parts.append(name(sizes[index]))
            index += 1
        }
        return parts.joined(separator: ", ")
    }

    /// The size a number of steps away. In between two sizes, the first step goes to the nearest one that way.
    public func turning(_ now: Int, by steps: Int) -> Int {
        guard steps != 0, let first = sizes.first else { return now }
        if steps > 0 {
            let place = sizes.firstIndex { $0 > now } ?? sizes.count - 1
            return max(now, sizes[min(place + steps - 1, sizes.count - 1)])
        }
        guard let place = sizes.lastIndex(where: { $0 < now }) else { return min(now, first) }
        return sizes[max(place + steps + 1, 0)]
    }

    /// The heaviest one that is not heavier, or the lightest there is.
    public func fitting(_ weight: Int) -> Int { sizes.last { $0 <= weight } ?? sizes.first ?? weight }
}

/// What one gym has (S37). Nil means the usual sizes, or any.
public struct GymGear: Codable, Hashable, Sendable {
    public var plates: GearSizes?
    public var dumbbells: GearSizes?
    /// Bars that weigh something else here than usual.
    public var bars: [ExerciseBar]?

    public init(plates: GearSizes? = nil, dumbbells: GearSizes? = nil, bars: [ExerciseBar]? = nil) {
        self.plates = plates
        self.dumbbells = dumbbells
        self.bars = bars
    }

    public var isEmpty: Bool { plates == nil && dumbbells == nil && (bars ?? []).isEmpty }

    /// This gym's own bar of the same kind. A weight typed for the exercise itself wins.
    public func bar(for bar: ExerciseBar?) -> ExerciseBar? {
        guard bar?.weight == nil else { return bar }
        return bars?.first { $0.kind == bar?.kind ?? .barbell } ?? bar
    }
}

extension LoadSetup {
    /// The same setup with what this gym and machine have.
    public func fitted(to gear: GymGear?, stack: GearSizes?) -> LoadSetup {
        var setup = self
        setup.plateSizes = gear?.plates
        setup.choices = kind == .dumbbell ? gear?.dumbbells : kind == .machine ? stack : nil
        return setup
    }

    /// The plates to offer, largest first.
    public var plates: [Int] {
        if let plateSizes, plateSizes.unit == unit, !plateSizes.sizes.isEmpty { return plateSizes.sizes.reversed() }
        return PlateMath.sizes(unit)
    }

    /// − and +, or the Digital Crown: only weights that are there. In hundredths.
    public func turning(_ now: Int, by steps: Int) -> Int {
        if let choices, choices.unit == unit { return choices.turning(now, by: steps) }
        return max(0, now + steps * step)
    }

    /// A suggestion that can be loaded here. What the user typed or lifted is never changed.
    func fitting(_ load: Load?) -> Load? {
        guard let choices, choices.unit == unit, !usesPlates, let load, load.selected.hundredths > 0 else { return load }
        let now = load.selected.converted(to: unit).hundredths, size = choices.fitting(now)
        return size == now ? load : self.load(selected: Weight(hundredths: size, unit: unit)).keepingBands(of: load)
    }
}

extension Exercise {
    /// Whether the user has what it needs (S17). Nil means everything.
    public func canBeDone(with kinds: Set<EquipmentKind>?) -> Bool {
        kinds == nil || defaultEquipment == .bodyweight || kinds?.contains(defaultEquipment) == true
    }
}

extension EquipmentKind {
    /// The checklist, in the user's words. Bodyweight needs nothing, so it is not on it.
    public static let checklist: [EquipmentKind] = [.barbell, .dumbbell, .machine, .band, .other]

    public var checklistTitle: String {
        switch self {
        case .barbell: "Barbell and plates"
        case .dumbbell: "Dumbbells"
        case .machine: "Machines and cables"
        case .band: "Bands"
        case .bodyweight: "Bodyweight"
        case .other: "Kettlebells, sleds and more"
        }
    }
}
