import FlexCore
import SwiftUI

struct RootView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.scenePhase) private var scenePhase
    @State private var selection = LaunchOptions.current.initialTab
    @State private var barHeight: CGFloat = 0

    var body: some View {
        @Bindable var model = model
        ZStack(alignment: .bottom) {
            TabView(selection: $selection) {
                ForEach(AppTab.allCases, id: \.self) { tab in
                    Tab(tab.title, systemImage: tab.symbol, value: tab) {
                        Group {
                            switch tab {
                            case .dash: DashView { selection = .start }
                            case .workouts: WorkoutsView()
                            case .start: StartView()
                            case .logs: LogsView()
                            default: EmptyTabView(tab: tab)
                            }
                        }
                        .toolbarVisibility(.hidden, for: .tabBar)
                    }
                }
            }
            .environment(\.tabBarHeight, barHeight)
            VStack(spacing: 8) {
                if let live = model.running { LiveBanner(live: live) }
                FlexTabBar(selection: $selection)
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 4)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { barHeight = $0 }
        }
        .background(ScreenBackground())
        .ignoresSafeArea(.keyboard, edges: .bottom)
        .fullScreenCover(isPresented: $model.showsLive, onDismiss: { model.forgetLive() }) {
            if let live = model.live { LiveView(live: live) } else { ScreenBackground() }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { model.enterForeground() }
            if phase == .background { model.enterBackground() }
        }
        .task { await openLiveDetail() }
        .task(priority: .utility) { await Task.detached { _ = DotFigure.all }.value } // ready before a page needs it
        .task { await followClock() }
    }

    /// The phone's clock was changed while FLEX is open. Ends with this view.
    private func followClock() async {
        let changes = NotificationCenter.default.notifications(named: .NSSystemClockDidChange).map { _ in }
        for await _ in changes { model.live?.catchUp() }
    }

    /// Opens the live screen named in the launch arguments, for screenshots.
    private func openLiveDetail() async {
        guard let detail = LaunchOptions.current.detail, [.live, .liveList, .livePlates, .liveRest, .liveMinimized, .interval, .finish].contains(detail),
              model.live == nil
        else { return }
        let name = detail == .interval ? "Engine circuit" : "Push and pull"
        guard let workout = model.workouts.first(where: { $0.name == name }) else { return }
        try? await model.start(workout.id)
        guard let live = model.live, let first = live.workout.exercises.first else { return }
        if detail == .interval {
            live.startRun(live.session.blocks[0])
            for _ in 0..<2 { live.finishPhase(isDone: true) } // get ready and warm-up
            return
        }
        for set in first.targets.prefix(2) { live.toggleDone(set.id) }
        if detail != .liveRest { live.skipRest() }
        if detail == .livePlates { live.usePlates(true, for: first, set: first.targets[2].id) }
        if detail == .finish { live.showsFinish = true }
        if detail == .liveMinimized { model.showsLive = false }
    }
}

/// Four tabs in a floating pill, with START as a round button beside it.
private struct FlexTabBar: View {
    @Environment(\.colorScheme) private var colorScheme
    @Binding var selection: AppTab

    var body: some View {
        HStack(spacing: 8) {
            HStack(spacing: 0) {
                ForEach(AppTab.allCases.filter { $0 != .start }, id: \.self) { tab in
                    button(tab) { label(for: tab) }
                }
            }
            .padding(4)
            .floating()
            button(.start) { startLabel }.zIndex(-1) // so its glow stays behind the pill
        }
        .dynamicTypeSize(...DynamicTypeSize.large)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Tab bar")
    }

    private func button(_ tab: AppTab, @ViewBuilder label: () -> some View) -> some View {
        Button { selection = tab } label: { label() }
            .buttonStyle(.plain)
            .accessibilityLabel(tab.title)
            .accessibilityAddTraits(selection == tab ? .isSelected : [])
            .accessibilityShowsLargeContentViewer { Label(tab.title, systemImage: tab.symbol) }
    }

    private func label(for tab: AppTab) -> some View {
        VStack(spacing: 2) {
            Image(systemName: tab.symbol)
                .symbolVariant(selection == tab ? .fill : .none)
                .font(.title3)
                .frame(height: 26)
            Text(tab.title).font(.flexTab)
        }
        .foregroundStyle(selection == tab ? Theme.text : Theme.textSecondary)
        .frame(maxWidth: .infinity, minHeight: 56)
        .background(selection == tab ? Theme.surfaceSelected : .clear, in: .capsule)
        .contentShape(.rect)
    }

    private var startLabel: some View {
        Text("START")
            .font(.flexStart)
            .foregroundStyle(Theme.onAccent)
            .frame(width: 64, height: 64)
            .background { startCircle }
            .overlay { Circle().strokeBorder(Theme.text, lineWidth: selection == .start ? 3 : 0) }
            .contentShape(.circle)
    }

    /// Glows softly in dark mode. Light mode keeps the same shadow as the pill.
    @ViewBuilder
    private var startCircle: some View {
        if colorScheme == .dark {
            Circle().fill(Theme.accent).shadow(color: Theme.accent.opacity(0.4), radius: 14)
        } else {
            Circle().fill(Theme.accent).shadow(color: .black.opacity(0.3), radius: 12, y: 4)
        }
    }
}

/// Stands in for each tab until its own milestone.
private struct EmptyTabView: View {
    let tab: AppTab

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                TabHeader(lead: tab.titleLead, accent: tab.titleAccent)
                VStack(alignment: .leading, spacing: 12) {
                    PoseView(pose: .classic, muscles: .statue).frame(height: 220).frame(maxWidth: .infinity)
                    Text(tab.emptyTitle).font(.flexTitle).foregroundStyle(Theme.text)
                    Text(tab.emptyMessage).foregroundStyle(Theme.textSecondary)
                }
                .card()
            }
            .padding(16)
        }
        .tabBarRoom()
        .background(ScreenBackground())
    }
}

private extension AppTab {
    var title: String { rawValue.capitalized }

    var titleLead: String {
        switch self {
        case .dash: "Your"
        case .workouts: "Your"
        case .start: "Ready to"
        case .logs: "Training"
        case .music: "Now"
        }
    }

    var titleAccent: String {
        switch self {
        case .dash: "progress"
        case .workouts: "workouts"
        case .start: "train"
        case .logs: "history"
        case .music: "playing"
        }
    }

    var symbol: String {
        switch self {
        case .dash: "square.grid.2x2"
        case .workouts: "dumbbell"
        case .start: "play"
        case .logs: "calendar"
        case .music: "music.note"
        }
    }

    var emptyTitle: String {
        switch self {
        case .dash: "No training yet"
        case .workouts: "No workouts yet"
        case .start: "Nothing scheduled"
        case .logs: "No history yet"
        case .music: "Nothing playing"
        }
    }

    var emptyMessage: String {
        switch self {
        case .dash: "Your streak, muscle map and training load will appear here."
        case .workouts: "Your routines and templates will appear here."
        case .start: "Your next session and recent workouts will appear here."
        case .logs: "Finished workouts will appear here."
        case .music: "Apple Music controls will appear here."
        }
    }
}
