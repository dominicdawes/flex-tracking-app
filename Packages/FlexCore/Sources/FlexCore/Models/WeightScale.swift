import Foundation

/// The marks on the weight ruler of a live workout (M6): only weights that are there.
public struct WeightScale: Equatable, Sendable {
    /// In hundredths, lightest first.
    public let sizes: [Int]
    /// The marks that are long and have a number.
    public let labeled: Set<Int>

    /// `now` is the weight of the set, so that the ruler always reaches it.
    public init(_ setup: LoadSetup, now: Int) {
        let round = setup.unit == .lb ? 2_500 : 1_000 // 25 lb or 10 kg
        if let choices = setup.choices, choices.unit == setup.unit, !choices.sizes.isEmpty {
            let sizes = choices.sizes
            self.sizes = sizes
            let even = sizes.indices.filter { sizes[$0] % round == 0 }
            // An uneven stack may have no round weights at all.
            labeled = Set(even.count * 8 >= sizes.count ? even : sizes.indices.filter { $0 % 5 == 0 })
        } else {
            let usual = setup.unit == .lb ? 100_000 : 50_000, block = usual / 2
            let most = now < usual ? usual : (now / block + 1) * block
            let sizes = Array(stride(from: 0, through: most, by: setup.step))
            self.sizes = sizes
            labeled = Set(sizes.indices.filter { sizes[$0] % round == 0 })
        }
    }

    /// Where a weight stands, in marks. One that was typed can be between two.
    public func place(of weight: Int) -> Double {
        guard let next = sizes.firstIndex(where: { $0 >= weight }) else { return Double(sizes.count - 1) }
        guard next > 0, sizes[next] > weight else { return Double(next) }
        return Double(next - 1) + Double(weight - sizes[next - 1]) / Double(sizes[next] - sizes[next - 1])
    }
}

/// The part of the ruler that the Lock Screen shows. iOS allows little data there, so
/// it holds the marks around the needle only.
public struct WeightWindow: Codable, Hashable, Sendable {
    public struct Mark: Codable, Hashable, Sendable, Identifiable {
        /// Its place on the whole ruler, so that a mark keeps its identity while it slides.
        public var id: Int
        /// Only on a long mark.
        public var label: String?
    }

    public var marks: [Mark]
    /// Where the needle stands, between two marks for a typed weight.
    public var place: Double
    /// "185"
    public var weight: String
    public var unit: WeightUnit

    public init(_ setup: LoadSetup, now: Int, reach: Int = 24) {
        let scale = WeightScale(setup, now: now)
        func text(_ size: Int) -> String { Weight(hundredths: size, unit: setup.unit).text }
        place = scale.place(of: now)
        weight = text(now)
        unit = setup.unit
        let middle = Int(place)
        marks = (max(0, middle - reach)...min(scale.sizes.count - 1, middle + reach)).map {
            Mark(id: $0, label: scale.labeled.contains($0) ? text(scale.sizes[$0]) : nil)
        }
    }
}
