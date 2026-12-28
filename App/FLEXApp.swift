import FlexCore
import FlexStore
import SwiftUI

@main
struct FLEXApp: App {
    @State private var phase = Phase.loading
    @AppStorage("appearance") private var appearance = Appearance.system

    var body: some Scene {
        WindowGroup {
            Group {
                switch phase {
                case .loading:
                    ScreenBackground()
                case .ready(let model):
                    RootView().environment(model)
                case .failed(let message):
                    ContentUnavailableView(
                        "Your data could not be opened", systemImage: "xmark.octagon.fill",
                        description: Text("Nothing was deleted. Close FLEX and open it again.\n\n\(message)")
                    )
                    .background(ScreenBackground())
                }
            }
            .tint(Theme.accentText)
            .preferredColorScheme(appearance.colorScheme)
            .task { await load() }
        }
    }

    private func load() async {
        guard case .loading = phase else { return }
        do {
            let isDemo = LaunchOptions.current.usesDemoData
            let store = try await Task.detached { try isDemo ? FlexStore.demo() : FlexStore.onDevice() }.value
            phase = .ready(try AppModel(store: store))
        } catch {
            phase = .failed(error.localizedDescription)
        }
    }

    private enum Phase {
        case loading, ready(AppModel), failed(String)
    }
}

extension FlexStore {
    /// The user's own database, in the app's private folder.
    nonisolated static func onDevice() throws -> FlexStore {
        let folder = URL.applicationSupportDirectory.appending(path: "Database", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return try FlexStore(path: folder.appending(path: "flex.sqlite").path(percentEncoded: false))
    }
}
