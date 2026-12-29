import FlexCore
import Foundation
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

/// Every launch after the first must not read the starter file again.
@Test func laterLaunchesOpenQuickly() throws {
    let path = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID()).sqlite").path
    let clock = ContinuousClock()
    let first = try clock.measure { _ = try FlexStore(path: path) }
    // Reading the file again would slow every open. A busy machine slows one, so the fastest decides.
    let later = try (0..<5).map { _ in try clock.measure { _ = try FlexStore(path: path) } }.min() ?? first
    print("speed: first open \(first), later opens \(later)")
    #expect(later < .milliseconds(100))
    #expect(try FlexStore(path: path).exercises().count == FlexStore.starterLibrary().count)
}

@Test func restoringAnEmptyArchiveBringsStartersBack() throws {
    let store = try FlexStore.inMemory()
    try store.restore(Archive())
    #expect(try store.exercises().count == FlexStore.starterLibrary().count)
}

/// Each pause in typing reads every note, over 2,500 workouts. The limit is generous, as above.
@Test func searchingNotesIsFast() throws {
    let store = try FlexStore.inMemory()
    _ = try Sample.fill(store, sessions: 2_500)
    let clock = ContinuousClock()
    var found = 0
    let some = try clock.measure { found = try store.notes(matching: "knee").count }
    let none = try clock.measure { _ = try store.notes(matching: "nowhere") }
    print("speed: notes found \(some), notes not found \(none)")
    #expect(found == 100 && some < .seconds(1) && none < .seconds(1))
}
