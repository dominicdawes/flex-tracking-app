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
        QuietQuestion.shared.start { answer in await WatchModel.ready()?.answer(answer) }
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
            } else if let live = model.live, let count = model.startCount {
                // The tap that closes the first hint of watchOS must not cancel the workout or skip the count.
                StartCountPage(count: count, name: live.session.name) {
                    if !model.isFirstStart, scenePhase == .active { live.discard() }
                } onSkip: {
                    if !model.isFirstStart, scenePhase == .active { model.skipCount() }
                }
                    .transition(.opacity)
            } else if let live = model.live {
                WatchLiveView(live: live).id(live.session.id).allowsHitTesting(!model.ignoresTouches)
            } else {
                TodayView()
            }
        }
        .errorAlert($model.error)
        .errorAlert($model.notice, title: "Workout ended")
        .task { await prepare() }
        .task {
            // The Watch's clock follows the iPhone's, also when that one is changed.
            for await _ in NotificationCenter.default.notifications(named: .NSSystemClockDidChange).map({ _ in }) {
                model.live?.catchUp()
                model.quick.catchUp()
            }
        }
        .onChange(of: scenePhase) {
            model.isCovered(scenePhase != .active)
            if scenePhase == .background { model.enterBackground() }
            guard scenePhase == .active else { return }
            model.live?.catchUp()
            model.quick.catchUp()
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
        case .today, .week, .streak, .before, .complications, .timers, .timerWork, .sprints, .sprintRun: nil
        case .interval: "Engine circuit"
        case .handover, .ready, .count, .sprint, .recover, .bike, .hard, .result, .easy, .stretch, .holding: "Squats and sprints"
        default: "Push and pull"
        }
        guard let id = model.plan.workouts.values.first(where: { $0.name == name })?.id else { return }
        await model.start(id, countsIn: options.watchScreen == .starting)
        guard let live = model.live else { return }
        switch options.watchScreen {
        #if DEBUG
        case .quiet: live.pretendQuiet(for: Quiet.askAfter)
        #endif
        case .rest, .rating, .scrolling, .controls, .exercises, .finish:
            if let first = live.workout.state.currentSetId { live.toggleDone(first) }
        case .restNext:
            live.focus(live.workout.exercises[1].id)
            for _ in 0..<2 { // both halves of the superset, because only then comes a rest
                if let set = live.workout.state.currentSetId { live.toggleDone(set) }
            }
            live.focus(live.workout.exercises[0].id)
        case .interval:
            if let block = live.session.blocks.first {
                live.startRun(block)
                live.finishPhase(isDone: false) // the start delay
                live.finishPhase(isDone: false) // the warm-up
            }
        case .handover, .ready, .count, .sprint, .recover, .bike, .hard, .result, .easy, .stretch, .holding:
            await prepareHybrid(live, for: options.watchScreen)
        default: break
        }
    }

    /// Goes through the workout as a user would, up to the screen that was asked for.
    private func prepareHybrid(_ live: LiveModel, for screen: WatchScreen) async {
        func go(to exercise: Int) {
            live.focus(live.workout.exercises[exercise].id)
            if live.workout.state.rest != nil { live.skipRest() }
        }
        if let squat = live.workout.state.currentSetId { live.toggleDone(squat) }
        switch screen {
        case .handover: break
        case .ready: go(to: 1)
        case .count:
            go(to: 1)
            live.startEffort()
        case .sprint, .recover:
            go(to: 1)
            live.startEffort(at: .now - 7, countIn: 0)
            if screen == .recover { live.finishEffort(at: .now + 1.9) }
        case .bike, .hard, .result, .easy:
            go(to: 2)
            guard screen != .bike, let block = live.session.blocks.dropFirst(2).first else { return }
            live.startRun(block, at: .now - (screen == .hard ? 0 : 22)) // a hard part takes 20 seconds
            guard screen != .hard else { return }
            live.finishPhase(isDone: true)
            if screen == .easy, let id = live.workout.exercises[2].targets.first?.id { live.saveResult(id, watts: 410, calories: 7) }
        case .stretch, .holding:
            go(to: 3)
            if screen == .holding { live.startEffort(countIn: 0) }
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
