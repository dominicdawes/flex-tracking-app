import FlexCore
import FlexStore
import Foundation

extension FlexStore {
    /// Sample data in a file of its own, for tests that force-quit FLEX.
    nonisolated static func demo(in file: DemoFile) throws -> FlexStore {
        let folder = URL.temporaryDirectory.appending(path: "FLEXDemo", directoryHint: .isDirectory)
        if file == .new { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let store = try FlexStore(path: folder.appending(path: "demo.sqlite").path(percentEncoded: false))
        if file == .new { try store.fillWithDemoData() }
        return store
    }

    /// The user's own database, in the app's private folder.
    nonisolated static func onDevice(addsLibrary: Bool = true) throws -> FlexStore {
        let folder = URL.applicationSupportDirectory.appending(path: "Database", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return try FlexStore(path: folder.appending(path: "flex.sqlite").path(percentEncoded: false), addsLibrary: addsLibrary)
    }
}
