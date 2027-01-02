import FlexCore
import FlexStore
import SwiftUI

@main
struct FLEXApp: App {
    @State private var phase = Phase.loading
    @State private var showsWelcome: Bool
    @State private var showsIntro = LaunchOptions.current.showsIntro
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
        // Also when a Lock Screen button started FLEX without a screen.
        LiveButtons.handle = { command in await (try? ModelLoader.shared.model())?.run(command) }
        QuietQuestion.shared.start { answer in await (try? ModelLoader.shared.model())?.answer(answer) }
        _ = WatchSync.shared // connects, also when the Watch woke FLEX without a screen
        if !LaunchOptions.current.usesDemoData {
            // iOS opens FLEX in the background when the user walks into a saved gym.
            ApplePlaces.shared.onArrival = { gym in
                let work = UIApplication.shared.beginBackgroundTask()
                Task {
                    await (try? ModelLoader.shared.model())?.arrive(at: gym)
                    UIApplication.shared.endBackgroundTask(work)
                }
            }
        }
        #if DEBUG
        HangMonitor.startIfAsked()
        #endif
    }

    var body: some Scene {
        WindowGroup {
            ZStack { // not a Group, which would start the opening again once the data is there
                switch phase {
                case .loading:
                    ScreenBackground()
                case .ready(let model):
                    Group {
                        if showsWelcome || model.wasErased {
                            WelcomeView(model: model) {
                                showsWelcome = false
                                model.wasErased = false
                            }
                        } else {
                            #if DEBUG
                            if LaunchOptions.current.detail == .outside { OutsidePreview() } else { RootView() }
                            #else
                            RootView()
                            #endif
                        }
                    }
                    .environment(model)
                    .environment(\.bodySex, LaunchOptions.current.detail == .musclesFemale ? .female : model.profile.sex ?? .male)
                case .failed(let message):
                    ContentUnavailableView(
                        "Your data could not be opened", systemImage: "xmark.octagon.fill",
                        description: Text("Nothing was deleted. Close FLEX and open it again.\n\n\(message)")
                    )
                    .background(ScreenBackground())
                }
            }
            .overlay {
                if showsIntro {
                    FlexIntro(isReady: !isLoading, isUrgent: isTraining) { showsIntro = false }
                }
            }
            .flexStyle()
            .preferredColorScheme(appearance.colorScheme)
            .task { await load() }
            .task {
                for await _ in NotificationCenter.default.notifications(named: UserDefaults.didChangeNotification).map({ _ in }) {
                    WatchSync.shared?.settingsMayHaveChanged()
                    if case .ready(let model) = phase { model.settingsMayHaveChanged() }
                }
            }
        }
    }

    private var isLoading: Bool { if case .loading = phase { true } else { false } }
    private var isTraining: Bool { if case .ready(let model) = phase { model.running != nil } else { false } }

    private func load() async {
        guard case .loading = phase else { return }
        do {
            phase = .ready(try await ModelLoader.shared.model())
        } catch {
            phase = .failed(error.localizedDescription)
        }
    }

    private enum Phase {
        case loading, ready(AppModel), failed(String)
    }
}

/// Opens the data once, whether a screen or a Lock Screen button asks first.
@MainActor
final class ModelLoader {
    static let shared = ModelLoader()

    private var loading: Task<AppModel, any Error>?

    func model() async throws -> AppModel {
        if let loading { return try await loading.value }
        let task = Task {
            let loaded = try await Task.detached { try AppModel.Loaded(store: SharedStore.shared.open()) }.value
            let model = AppModel(loaded)
            WatchSync.shared?.model = model
            return model
        }
        loading = task
        do {
            return try await task.value
        } catch {
            loading = nil // so the next one tries again
            throw error
        }
    }
}
