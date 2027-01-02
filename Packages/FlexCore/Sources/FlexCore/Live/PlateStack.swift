import Foundation

/// How a plate looks. One color for each size, close to the ones in gyms.
/// Raw values are picture names, made by scripts/barbell/render.py.
public enum PlateLook: String, CaseIterable, Sendable {
    case red, blue, gold, lime, violet, silver, gray

    /// The picture for a plate of any size. A gym can have a 55 or a 1 lb one.
    public init(size: Int, unit: WeightUnit) {
        let weight = Double(size) / 100
        let steps: [(Double, PlateLook)] = unit == .lb
            ? [(50, .red), (40, .blue), (30, .gold), (15, .lime), (7, .violet), (4, .silver)]
            : [(22, .red), (17, .blue), (12, .gold), (7, .lime), (4, .violet), (2, .silver)]
        self = steps.first { weight >= $0.0 }?.1 ?? .gray
    }

    /// Half the height, in units of the drawing. The loading part of the bar is 2.5 long.
    public var radius: Double {
        switch self {
        case .red, .blue: 1.24
        case .gold: 1.12
        case .lime: 0.99
        case .violet: 0.77
        case .silver: 0.59
        case .gray: 0.46
        }
    }

    public func width(isThin: Bool) -> Double {
        switch self {
        case .red, .blue: isThin ? 0.19 : 0.35
        case .gold: isThin ? 0.165 : 0.3
        case .lime: isThin ? 0.14 : 0.25
        case .violet: isThin ? 0.1 : 0.18
        case .silver: isThin ? 0.075 : 0.13
        case .gray: isThin ? 0.06 : 0.1
        }
    }
}

/// Where the plates of one side sit on the bar.
public struct PlateStack: Equatable, Sendable {
    public struct Plate: Equatable, Sendable {
        /// In hundredths of the unit.
        public let size: Int
        public let look: PlateLook
        /// The side toward the lifter, from the collar.
        public let place: Double
    }

    /// Up to this weight the plates are the usual ones. Above it, thin competition plates.
    public static let heaviest = Weight(hundredths: 40_500, unit: .lb)
    /// From the collar to the end of the bar.
    public static let sleeve = 2.5
    private static let start = 0.035

    public let plates: [Plate]
    public let isThin: Bool

    /// `total` is the whole bar. Largest plates go on first.
    public init(_ sizes: [Int], unit: WeightUnit, total: Weight) {
        let sizes = sizes.sorted(by: >), looks = sizes.map { PlateLook(size: $0, unit: unit) }
        func length(_ thin: Bool) -> Double {
            looks.reduce(Self.start) { $0 + $1.width(isThin: thin) + Self.gap(thin) }
        }
        // Many small plates can also be too much for the bar.
        let thin = total.converted(to: .lb).hundredths > Self.heaviest.hundredths || length(false) > Self.sleeve
        // Nothing gets a longer bar: past that, the plates move closer together.
        let squeeze = min(1, (Self.sleeve - Self.start) / max(length(thin) - Self.start, 0.001))
        var place = Self.start, plates: [Plate] = []
        for (size, look) in zip(sizes, looks) {
            plates.append(Plate(size: size, look: look, place: place))
            place += (look.width(isThin: thin) + Self.gap(thin)) * squeeze
        }
        (self.plates, isThin) = (plates, thin)
    }

    private static func gap(_ thin: Bool) -> Double { thin ? 0.012 : 0.023 }

    /// "2×45 + 1×25", or nil without plates.
    public static func summary(_ sizes: [Int], unit: WeightUnit) -> String? {
        let parts = Set(sizes).sorted(by: >).map { size in "\(sizes.count { $0 == size })×\(Weight(hundredths: size, unit: unit).text)" }
        return parts.isEmpty ? nil : parts.joined(separator: " + ")
    }
}
