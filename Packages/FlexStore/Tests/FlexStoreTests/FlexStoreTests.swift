import Testing
import FlexStore

@Test func opensAnInMemoryDatabase() throws {
    #expect(try FlexStore.sqliteVersion().hasPrefix("3."))
}
