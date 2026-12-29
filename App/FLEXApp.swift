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
