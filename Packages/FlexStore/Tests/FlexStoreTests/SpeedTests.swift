import FlexCore
import Testing
@testable import FlexStore

/// The work behind each keystroke and each opened exercise, on the full library.
/// Limits are generous, because debug builds and shared machines are slow.
@Test func searchAndSuggestionsAreFast() throws {
    let library = try FlexStore.inMemory().exercises()
    let row = try #require(library.first { $0.name == "Seated Cable Rows" })
    let clock = ContinuousClock()
    let search = clock.measure { for _ in 0..<10 { _ = library.filter { $0.matches("cable row") } } } / 10
    let suggest = clock.measure { for _ in 0..<10 { _ = row.suggestedAlternates(from: library) } } / 10
    print("speed: search \(search), suggestions \(suggest)")
    #expect(search < .milliseconds(100))
    #expect(suggest < .milliseconds(100))
}
