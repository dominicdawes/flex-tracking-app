import Testing
@testable import FlexCore

@Test func theWeightRulerHasOnlyWeightsThatAreThere() {
    let pounds = WeightScale(LoadSetup(kind: .barbell, unit: .lb), now: 18_500)
    #expect(pounds.sizes.prefix(3) == [0, 500, 1_000] && pounds.sizes.last == 100_000)
    #expect(pounds.place(of: 18_500) == 37 && pounds.place(of: 5_750) == 11.5)
    #expect(pounds.labeled.contains(5) && !pounds.labeled.contains(6))
    let kilograms = WeightScale(LoadSetup(kind: .barbell, unit: .kg), now: 6_000)
    #expect(kilograms.sizes[1] == 250 && kilograms.labeled.contains(4) && !kilograms.labeled.contains(5))

    // A dumbbell rack with a gap, and a stack without round numbers.
    let rack = LoadSetup(kind: .dumbbell, unit: .lb).fitted(to: GymGear(dumbbells: GearSizes([500, 1_000, 2_500, 5_000], unit: .lb)), stack: nil)
    let dumbbells = WeightScale(rack, now: 1_750)
    #expect(dumbbells.sizes == [500, 1_000, 2_500, 5_000] && dumbbells.labeled == [2, 3])
    #expect(dumbbells.place(of: 1_750) == 1.5 && dumbbells.place(of: 0) == 0 && dumbbells.place(of: 9_000) == 3)
    let stack = GearSizes((0..<12).map { 1_300 + $0 * 700 }, unit: .lb)
    #expect(WeightScale(LoadSetup(kind: .machine, unit: .lb).fitted(to: nil, stack: stack), now: 1_300).labeled == [0, 5, 10])
}

@Test func theWeightRulerReachesAnyWeight() {
    for now in stride(from: 0, through: 400_000, by: 12_500) {
        let scale = WeightScale(LoadSetup(kind: .barbell, unit: .lb), now: now)
        #expect(scale.sizes[Int(scale.place(of: now))] == now && scale.sizes.last! > now)
    }
}
