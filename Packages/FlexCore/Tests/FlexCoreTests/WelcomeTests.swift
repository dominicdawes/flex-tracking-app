import Testing
@testable import FlexCore

@Test func welcomeStepsRunInOrder() {
    #expect(WelcomeStep.allCases == [.name, .height, .weight, .bodyFat, .goals, .health, .location])
    #expect(WelcomeStep.name.previous == nil)
    #expect(WelcomeStep.name.next == .height)
    #expect(WelcomeStep.goals.previous == .bodyFat)
    #expect(WelcomeStep.health.next == .location && WelcomeStep.location.next == nil)
    #expect(WelcomeStep.health.number == 6)
}

@Test func welcomeShowsOnceAndNeverInScreenshots() {
    #expect(LaunchOptions().showsWelcome(isDone: false))
    #expect(!LaunchOptions().showsWelcome(isDone: true))
    #expect(!LaunchOptions(arguments: ["FLEX", "-FLEXDemo", "YES"]).showsWelcome(isDone: false))
    #expect(!LaunchOptions(arguments: ["FLEX", "-FLEXScreen", "library"]).showsWelcome(isDone: false))
    #expect(LaunchOptions(arguments: ["FLEX", "-FLEXWelcome", "restart"]).showsWelcome(isDone: true))
}

@Test(arguments: WelcomeStep.allCases)
func screenArgumentOpensThatWelcomeStep(step: WelcomeStep) {
    let options = LaunchOptions(arguments: ["FLEX", "-FLEXDemo", "YES", "-FLEXScreen", "welcome-\(step.rawValue)"])
    #expect(options.welcomeStep == step)
    #expect(options.showsWelcome(isDone: true))
}

@Test(arguments: WeightUnit.allCases)
func rulerMarksGiveBackTheirWeight(unit: WeightUnit) {
    let ruler = WeightRuler(unit: unit)
    #expect(ruler.ticks.allSatisfy { ruler.tick(nearest: ruler.weight(at: $0)) == $0 })
    #expect(ruler.weight(at: ruler.tick(nearest: ruler.start)) == ruler.start)
}

@Test func rulerConvertsAndStaysInRange() {
    let kilograms = WeightRuler(unit: .kg)
    #expect(kilograms.weight(at: kilograms.tick(nearest: Weight(hundredths: 16_000, unit: .lb))).text == "72.5")
    #expect(kilograms.tick(nearest: Weight(hundredths: 0, unit: .lb)) == kilograms.ticks.lowerBound)
    #expect(kilograms.tick(nearest: Weight(hundredths: 999_900, unit: .lb)) == kilograms.ticks.upperBound)
}

@Test func heightsConvertToWholeUnits() {
    #expect(Height(tenths: 700, unit: .inches).picked(in: .centimeters).tenths == 1_780)
    #expect(Height(tenths: 1_780, unit: .centimeters).picked(in: .inches).tenths == 700)
    for inches in Height.choices(.inches) {
        let height = Height(tenths: inches * 10, unit: .inches)
        #expect(height.picked(in: .centimeters).picked(in: .inches) == height)
    }
    #expect(Height(tenths: 10, unit: .inches).picked(in: .inches).tenths == 360)
}

@Test(arguments: BodyFatScale.allCases)
func bodyFatRangesHaveNoGaps(scale: BodyFatScale) {
    let ranges = scale.ranges
    #expect(ranges.count == 6)
    for (range, next) in zip(ranges, ranges.dropFirst()) { #expect(next.lower == (range.upper ?? 0) + 1) }
    for range in ranges {
        #expect(scale.range(for: range.estimate) == range)
        #expect(BodyFat.allowed.contains(range.estimate))
    }
    #expect(scale.range(for: 4) == nil)
}

@Test(arguments: [("18", 18.0), (" 18.5 ", 18.5), ("18,5", 18.5), ("3", 3), ("60", 60)])
func readsTypedBodyFat(text: String, percent: Double) {
    #expect(BodyFat.percent(typed: text) == percent)
}

@Test(arguments: ["", "2.9", "61", "-18", "1e1", "18%", "1.2.3", "nan", "inf", "."])
func rejectsOtherBodyFat(text: String) {
    #expect(BodyFat.percent(typed: text) == nil)
}

@Test func bodyFatReadsNaturally() {
    #expect(BodyFat.text(18) == "18")
    #expect(BodyFat.text(18.5) == "18.5")
    #expect(BodyFatScale.men.ranges.map(\.text) == ["8–12%", "13–17%", "18–22%", "23–27%", "28–34%", "35%+"])
}
