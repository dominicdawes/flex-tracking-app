import Foundation
import Testing
@testable import FlexCore

@Test(arguments: [("135", 13500), ("57.5", 5750), ("2.25", 225), ("0.05", 5), ("-20", -2000), ("-0.5", -50), (" 45 ", 4500)])
func readsTypedWeights(text: String, hundredths: Int) throws {
    let weight = try #require(Weight(text: text, unit: .lb))
    #expect(weight.hundredths == hundredths)
    #expect(weight.text == text.trimmingCharacters(in: .whitespaces))
}

@Test(arguments: ["", ".", "-", "1.234", "1.2.3", "12a", "1e3", "5.", ".5", "+5", "--5", "9999999", "٣"])
func rejectsOtherText(text: String) {
    #expect(Weight(text: text, unit: .kg) == nil)
}

@Test func kilogramsSurviveShowingPounds() {
    for hundredths in stride(from: 0, through: 50_000, by: 25) {
        let typed = Weight(hundredths: hundredths, unit: .kg)
        #expect(typed.converted(to: .lb).converted(to: .kg) == typed)
    }
}

@Test func typedPoundsAreNeverRewritten() throws {
    let typed = Weight(hundredths: 13_500, unit: .lb)
    #expect(typed.converted(to: .kg).text == "61.23")
    #expect(typed.converted(to: .lb) == typed)
    let copy = try JSONDecoder().decode(Weight.self, from: JSONEncoder().encode(typed))
    #expect(copy == typed)
}

@Test func loadsAddUpTheirParts() {
    #expect(Load(parts: LoadParts(bar: 4500, plates: 9000), unit: .lb).total.text == "135")
    #expect(Load(parts: LoadParts(plates: 18_000, base: 11_800), unit: .lb).total.text == "298")
    #expect(Load(parts: LoadParts(perHand: 5000), unit: .lb).total.text == "100")
    #expect(Load(parts: LoadParts(perHand: 5000, hands: 1), unit: .lb).total.text == "50")
    #expect(Load(parts: LoadParts(bodyweightChange: -2000), unit: .kg).total.text == "-20")
    #expect(Load(parts: LoadParts(band: "Green"), unit: .lb).total.text == "0")
}
