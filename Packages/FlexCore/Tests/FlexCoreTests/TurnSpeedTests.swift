import Testing
@testable import FlexCore

/// Clicks at an even pace. Returns the steps in all.
private func turn(_ clicks: Int, perSecond: Double) -> Int {
    var speed = TurnSpeed()
    return (0..<abs(clicks)).reduce(0) { $0 + speed.steps(clicks.signum(), at: Double($1) / perSecond) }
}

@Test func slowTurnsCountOneByOne() {
    #expect(turn(10, perSecond: 3) == 10 && turn(-10, perSecond: 8) == -10)
}

@Test func fastTurnsCountMore() {
    let medium = turn(30, perSecond: 25), fast = turn(30, perSecond: 50)
    #expect(medium > 45 && fast > medium * 3 / 2 && fast <= 30 * 8)
    #expect(turn(-30, perSecond: 50) == -fast, "Both ways alike")
}

@Test func aPauseOrATurnBackIsExactAgain() {
    var speed = TurnSpeed()
    for click in 0..<30 { _ = speed.steps(1, at: Double(click) / 50) }
    #expect(speed.steps(-1, at: 0.62) == -1, "Going back a step too far")
    for click in 0..<30 { _ = speed.steps(1, at: 1 + Double(click) / 50) }
    #expect(speed.steps(1, at: 3) == 1)
    #expect(speed.steps(0, at: 3.1) == 0)
}
