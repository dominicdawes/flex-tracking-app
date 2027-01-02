import Testing
@testable import FlexCore

struct PlateStackTests {
    private func stack(_ total: Int, unit: WeightUnit = .lb, bar: Int = 45) -> (PlateStack, missing: Int) {
        let made = PlateMath.fewest(for: (total - bar) * 50, unit: unit)
        return (PlateStack(made.plates, unit: unit, total: Weight(hundredths: total * 100, unit: unit)), made.missing)
    }

    private func end(_ stack: PlateStack) -> Double {
        stack.plates.last.map { $0.place + $0.look.width(isThin: stack.isThin) } ?? 0
    }

    @Test func heavyBarsGetThinPlates() {
        #expect(!stack(405).0.isThin)
        #expect(stack(410).0.isThin)
        #expect(stack(600).0.isThin)
        #expect(!stack(180, unit: .kg, bar: 20).0.isThin) // 397 lb
        #expect(stack(190, unit: .kg, bar: 20).0.isThin) // 419 lb
    }

    /// The bar never gets longer, up to 1,000 lb and beyond.
    @Test func everyWeightFitsOnTheBar() {
        for total in stride(from: 45, through: 1_000, by: 5) {
            let (stack, missing) = stack(total)
            #expect(missing == 0)
            #expect(end(stack) <= PlateStack.sleeve, "\(total) lb")
            #expect(stack.plates.count <= 20)
        }
        for total in stride(from: 20, through: 455, by: 5) { #expect(end(stack(total, unit: .kg, bar: 20).0) <= PlateStack.sleeve, "\(total) kg") }
        let many = PlateStack(Array(repeating: 4_500, count: 20), unit: .lb, total: Weight(hundredths: 184_500, unit: .lb))
        #expect(end(many) <= PlateStack.sleeve + 0.1)
    }

    /// At 1,000 lb the plates are not pushed into each other yet.
    @Test func platesDoNotOverlap() {
        for total in [225, 405, 410, 500, 765, 1_000] {
            let stack = stack(total).0
            for (inner, outer) in zip(stack.plates, stack.plates.dropFirst()) {
                #expect(outer.place >= inner.place + inner.look.width(isThin: stack.isThin), "\(total) lb")
            }
        }
    }

    @Test func smallPlatesThatDoNotFitAreThin() {
        let light = Weight(hundredths: 40_500, unit: .lb)
        #expect(!PlateStack(Array(repeating: 1_000, count: 8), unit: .lb, total: light).isThin)
        #expect(PlateStack(Array(repeating: 1_000, count: 18), unit: .lb, total: light).isThin)
    }

    @Test func everySizeHasALook() {
        #expect(PlateMath.sizes(.lb).map { PlateLook(size: $0, unit: .lb) } == [.blue, .gold, .lime, .violet, .silver, .gray])
        #expect(PlateMath.sizes(.kg).map { PlateLook(size: $0, unit: .kg) } == [.red, .blue, .gold, .lime, .violet, .silver, .gray])
        #expect(PlateLook(size: 5_500, unit: .lb) == .red)
        #expect(PlateLook(size: 100, unit: .lb) == .gray)
    }

    @Test func saysWhatIsOnTheBar() {
        #expect(PlateStack.summary([2_500, 4_500, 4_500], unit: .lb) == "2×45 + 1×25")
        #expect(PlateStack.summary([250], unit: .lb) == "1×2.5")
        #expect(PlateStack.summary([], unit: .lb) == nil)
    }
}
