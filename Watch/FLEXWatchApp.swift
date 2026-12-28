import FlexCore
import FlexStore
import SwiftUI

@main
struct FLEXWatchApp: App {
    @State private var phase = Phase.loading

    init() {
        let settings = UserDefaults.standard
        settings.register(defaults: ["weightUnit": Locale.current.measurementSystem == .us ? "lb" : "kg"])
        settings.register(defaults: AlertSetting.defaults)
        _ = WatchSync.shared // connects, also when watchOS starts FLEX without a screen
    }

    var body: some Scene {
        WindowGroup {
            Group {
                switch phase {
                case .loading: ProgressView().tint(Theme.accent)
                case .ready(let model): WatchRoot().environment(model)
                case .failed(let message):
                    ScrollView { Text("Your data could not be opened. Nothing was deleted.\n\n\(message)") }
                }
            }
            .flexStyle()
            .task { await load() }
        }
        .backgroundTask(.watchConnectivity) { await WatchSync.shared?.finishPending() }
    }

    private func load() async {
        guard case .loading = phase else { return }
        do {
            let loaded = try await Task.detached { try WatchModel.Loaded(store: SharedStore.shared.open()) }.value
            let model = WatchModel(loaded, sensor: LaunchOptions.current.usesDemoData ? FakeSensor() : HealthSensor())
            phase = .ready(model)
            if let sync = WatchSync.shared {
                sync.model = model
                await model.refresh() // a plan may have come while FLEX opened
            }
        } catch {
            phase = .failed(error.localizedDescription)
        }
    }

    private enum Phase {
        case loading, ready(WatchModel), failed(String)
    }
}

/// The running workout fills the Watch. Without one, today's plan does.
private struct WatchRoot: View {
    @Environment(WatchModel.self) private var model
    @Environment(\.scenePhase) private var scenePhase
    @State private var isPrepared = false

    var body: some View {
        @Bindable var model = model
        Group {
            if LaunchOptions.current.watchScreen == .complications {
                GlancePreview(week: model.plan.week, today: model.plan.today)
            } else if let live = model.live {
                WatchLiveView(live: live).id(live.session.id)
            } else {
                TodayView()
            }
        }
        .errorAlert($model.error)
        .task { await prepare() }
        .task {
            // The Watch's clock follows the iPhone's, also when that one is changed.
            for await _ in NotificationCenter.default.notifications(named: .NSSystemClockDidChange).map({ _ in }) { model.live?.catchUp() }
        }
        .onChange(of: scenePhase) {
            if scenePhase == .background { model.enterBackground() }
            guard scenePhase == .active else { return }
            model.live?.catchUp()
            if model.plan.today != LocalDay(.now, in: .current) { Task { await model.refresh() } }
            Task { await WatchSync.shared?.sendWaiting() }
        }
    }

    /// Goes to the screen a screenshot asked for.
    private func prepare() async {
        let options = LaunchOptions.current
        guard options.usesDemoData, !isPrepared, model.live == nil else { return }
        isPrepared = true
        let name: String? = switch options.watchScreen {
        case .today, .before, .complications: nil
        case .interval: "Engine circuit"
        default: "Push and pull"
        }
        guard let id = model.plan.workouts.values.first(where: { $0.name == name })?.id else { return }
        await model.start(id)
        guard let live = model.live else { return }
        switch options.watchScreen {
        case .rest, .controls, .exercises, .finish:
            if let first = live.workout.state.currentSetId { live.toggleDone(first) }
        case .interval:
            if let block = live.session.blocks.first {
                live.startRun(block)
                live.finishPhase(isDone: false) // the start delay
                live.finishPhase(isDone: false) // the warm-up
            }
        default: break
        }
    }
}

/// The complications side by side, so a screenshot can check them.
private struct GlancePreview: View {
    let week: WeekAhead
    let today: LocalDay

    var body: some View {
        let text = GlanceText(week, on: today)
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                GlanceRectangle(text: text)
                GlanceRectangle(text: GlanceText(nil, on: today))
                HStack(spacing: 12) {
                    GlanceCircle(text: text).frame(width: 46, height: 46).background(Theme.surfaceRaised, in: .circle)
                    GlanceCircle(text: GlanceText(nil, on: today)).frame(width: 46, height: 46).background(Theme.surfaceRaised, in: .circle)
                }
            }
            .padding(.horizontal, 8)
        }
    }
}
