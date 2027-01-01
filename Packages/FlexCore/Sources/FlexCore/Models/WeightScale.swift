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
