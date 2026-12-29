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
        _ = WatchSync.shared // connects, also when the Watch woke FLEX without a screen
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
            .task {
                guard let sync = WatchSync.shared else { return }
                for await _ in NotificationCenter.default.notifications(named: UserDefaults.didChangeNotification).map({ _ in }) { sync.settingsMayHaveChanged() }
            }
        }
    }

    private func load() async {
        guard case .loading = phase else { return }
        do {
            let loaded = try await Task.detached { try AppModel.Loaded(store: SharedStore.shared.open()) }.value
            let model = AppModel(loaded)
            WatchSync.shared?.model = model
            phase = .ready(model)
        } catch {
            phase = .failed(error.localizedDescription)
        }
    }

    private enum Phase {
        case loading, ready(AppModel), failed(String)
    }
}
