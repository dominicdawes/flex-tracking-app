import FlexCore
import FlexStore
import SwiftUI

@main
struct FLEXApp: App {
    @State private var phase = Phase.loading
    @State private var showsWelcome: Bool
    @AppStorage("appearance") private var appearance = Appearance.system

    init() {
        let settings = UserDefaults.standard
        settings.register(defaults: ["weightUnit": WeightUnit.local.rawValue])
        settings.register(defaults: AlertSetting.defaults)
        if LaunchOptions.current.restartsWelcome {
            for key in [WelcomeView.doneKey, WelcomeView.stepKey] { settings.removeObject(forKey: key) }
        }
        let isDone = settings.bool(forKey: WelcomeView.doneKey)
        _showsWelcome = State(initialValue: LaunchOptions.current.showsWelcome(isDone: isDone))
        useFlexFontInNavigationBars()
        #if DEBUG
        HangMonitor.startIfAsked()
        #endif
    }

    var body: some Scene {
        WindowGroup {
            Group {
                switch phase {
                case .loading:
                    ScreenBackground()
                case .ready(let model):
                    Group {
                        if showsWelcome {
                            WelcomeView(model: model) { showsWelcome = false }
                        } else {
                            RootView()
                        }
                    }
                    .environment(model)
                case .failed(let message):
                    ContentUnavailableView(
                        "Your data could not be opened", systemImage: "xmark.octagon.fill",
                        description: Text("Nothing was deleted. Close FLEX and open it again.\n\n\(message)")
                    )
                    .background(ScreenBackground())
                }
            }
            .flexStyle()
            .preferredColorScheme(appearance.colorScheme)
            .task { await load() }
        }
    }

    private func load() async {
        guard case .loading = phase else { return }
        do {
            let options = LaunchOptions.current
            let loaded = try await Task.detached {
                let store = if let file = options.demoFile {
                    try FlexStore.demo(in: file)
                } else {
                    try options.usesDemoData ? FlexStore.demo() : FlexStore.onDevice()
                }
                return try AppModel.Loaded(store: store)
            }.value
            phase = .ready(AppModel(loaded))
        } catch {
            phase = .failed(error.localizedDescription)
        }
    }

    private enum Phase {
        case loading, ready(AppModel), failed(String)
    }
}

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
    nonisolated static func onDevice() throws -> FlexStore {
        let folder = URL.applicationSupportDirectory.appending(path: "Database", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return try FlexStore(path: folder.appending(path: "flex.sqlite").path(percentEncoded: false))
    }
}
