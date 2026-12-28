import FlexCore
import SwiftUI

struct RootView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.scenePhase) private var scenePhase
    @State private var selection = LaunchOptions.current.initialTab

    var body: some View {
        @Bindable var model = model
        VStack(spacing: 0) {
            TabView(selection: $selection) {
                ForEach(AppTab.allCases, id: \.self) { tab in
                    Tab(tab.title, systemImage: tab.symbol, value: tab) {
                        Group {
                            switch tab {
                            case .workouts: WorkoutsView()
                            case .start: StartView()
                            default: EmptyTabView(tab: tab)
                            }
                        }
                        .toolbarVisibility(.hidden, for: .tabBar)
                    }
                }
            }
            if let live = model.running { LiveBanner(live: live).padding(.bottom, 20) }
            FlexTabBar(selection: $selection)
        }
        .background(ScreenBackground())
        .ignoresSafeArea(.keyboard, edges: .bottom)
        .fullScreenCover(isPresented: $model.showsLive, onDismiss: { model.forgetLive() }) {
            if let live = model.live { LiveView(live: live) } else { ScreenBackground() }
        }
        .onChange(of: scenePhase) { _, phase in if phase == .active { model.live?.catchUp() } }
        .task { await openLiveDetail() }
    }

    /// Opens the live screen named in the launch arguments, for screenshots.
    private func openLiveDetail() async {
        guard let detail = LaunchOptions.current.detail, [.live, .liveList, .livePlates, .liveRest, .interval, .finish].contains(detail),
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
    }
}

/// Five tabs with a large START in the middle, which the system bar cannot show.
private struct FlexTabBar: View {
    @Binding var selection: AppTab

    var body: some View {
        HStack(spacing: 0) {
            ForEach(AppTab.allCases, id: \.self) { tab in
                Button { selection = tab } label: {
                    if tab == .start { startLabel } else { label(for: tab) }
                }
                .buttonStyle(.plain)
                .frame(maxWidth: .infinity)
                .accessibilityLabel(tab.title)
                .accessibilityAddTraits(selection == tab ? .isSelected : [])
                .accessibilityShowsLargeContentViewer {
                    Label(tab.title, systemImage: tab.symbol)
                }
            }
        }
        .padding(.top, 6)
        .dynamicTypeSize(...DynamicTypeSize.large)
        .background(alignment: .top) {
            // Behind the buttons, so the line does not cross START.
            Rectangle().fill(Theme.border).frame(height: 0.5)
        }
        .background(Theme.surface.ignoresSafeArea(edges: .bottom))
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Tab bar")
    }

    private func label(for tab: AppTab) -> some View {
        VStack(spacing: 4) {
            Image(systemName: tab.symbol)
                .symbolVariant(selection == tab ? .fill : .none)
                .font(.title3)
                .frame(height: 26)
            Text(tab.title).font(.flexTab)
        }
        .foregroundStyle(selection == tab ? Theme.text : Theme.textSecondary)
        .frame(maxWidth: .infinity, minHeight: 50)
        .contentShape(.rect)
    }

    private var startLabel: some View {
        Text("START")
            .font(.flexStart)
            .foregroundStyle(Theme.onAccent)
            .frame(width: 66, height: 66)
            .background(Theme.accent, in: .circle)
            .overlay { Circle().strokeBorder(Theme.text, lineWidth: selection == .start ? 3 : 0) }
            .padding(.top, -22)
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
                    Image(systemName: tab.symbol)
                        .font(.title)
                        .foregroundStyle(Theme.textSecondary)
                        .accessibilityHidden(true)
                    Text(tab.emptyTitle).font(.flexTitle).foregroundStyle(Theme.text)
                    Text(tab.emptyMessage).foregroundStyle(Theme.textSecondary)
                }
                .card()
            }
            .padding(16)
        }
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
