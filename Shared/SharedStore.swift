import FlexCore
import FlexStore
import Foundation
import Synchronization

/// Opens the database once, for the screens and for messages from the other
/// device. Those can arrive while FLEX has no screen.
nonisolated final class SharedStore: Sendable {
    static let shared = SharedStore()
    private let opened = Mutex<FlexStore?>(nil)

    /// Reads files, so never call it on the main thread.
    func open() throws -> FlexStore {
        try opened.withLock { store in
            if let store { return store }
            let options = LaunchOptions.current
            let new = if let file = options.demoFile {
                try FlexStore.demo(in: file)
            } else {
                try options.usesDemoData ? FlexStore.demo() : FlexStore.onDevice()
            }
            #if os(watchOS)
            if options.usesDemoData, options.demoFile != .keep, options.demoFile != .empty { try new.addHybridDemo() }
            #endif
            store = new
            return new
        }
    }
}
