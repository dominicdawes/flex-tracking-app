import FlexCore
import SwiftUI

struct RootView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.scenePhase) private var scenePhase
    @State private var selection = LaunchOptions.current.initialTab
    @State private var barHeight: CGFloat = 0
    @State private var showsMenu = LaunchOptions.current.detail == .startMenu
    @State private var takesPicture = false
    @State private var opensCreate = false
    @Environment(\.accessibilityReduceTransparency) private var isSolid
    @State private var tool: QuickTimer.Tool?
    @State private var error: String?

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
                            case .music: MusicView()
                            }
                        }
                        .toolbarVisibility(.hidden, for: .tabBar)
                    }
                }
            }
            .environment(\.tabBarHeight, barHeight)
            .blur(radius: blur)
            .accessibilityHidden(showsMenu || model.createFrom != nil)
            VStack(spacing: 8) {
                // In front, because on iOS 26 its taps went to the page below once a tab had been tapped.
                if let live = model.running { LiveBanner(live: live).zIndex(1) }
                FlexTabBar(selection: $selection) { showsMenu = true }
            }
            .accessibilityHidden(showsMenu || model.createFrom != nil)
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 4)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { barHeight = $0 }
            .blur(radius: blur)
            if showsMenu {
                StartMenu(onPick: pick) { showsMenu = false }.transition(.asymmetric(insertion: .identity, removal: .opacity)) // it opens by itself
            }
            if let card = model.createFrom {
                CreateMenu(card: card, isOpen: $opensCreate) { picked in
                    model.createFrom = nil
                    model.wantsNew = picked
                }
                .transition(.identity) // it moves by itself
            }
        }
        .animation(.easeOut(duration: 0.18), value: showsMenu)
        .background(ScreenBackground())
        .ignoresSafeArea(.keyboard, edges: .bottom)
        .fullScreenCover(isPresented: $model.showsLive, onDismiss: { model.forgetLive() }) {
            if let live = model.live { LiveView(live: live) } else { ScreenBackground() }
        }
        .quietQuestion(model.showsLive ? nil : model.running) { model.showsLive = true }
        .errorAlert(Binding(get: { model.live == nil ? model.notice : nil }, set: { model.notice = $0 }), title: "Workout ended")
        .fullScreenCover(item: Binding(get: { model.live == nil ? model.story : nil }, set: { model.story = $0 })) { StoryFlow(card: $0.card, closesWithCamera: false) }
        .fullScreenCover(item: Binding(get: { model.live == nil ? model.win : nil }, set: { model.win = $0 }), onDismiss: { model.didCloseWin() }) { StreakWinPage(win: $0) }
        .fullScreenCover(item: $tool) { QuickTimerView(timer: model.quick, tool: $0) }
        .sheet(isPresented: $takesPicture) { ProgressEditor(kind: .physique, opensCamera: true) {} }
        .errorAlert($error)
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { model.enterForeground() }
            if phase == .background { model.enterBackground() }
        }
        .task { await openLiveDetail() }
        .onOpenURL { link in
            guard link.isFileURL, link.pathExtension.lowercased() == PlanFile.fileExtension else { return }
            selection = .workouts
            model.planToOpen = link
        }
        .task(priority: .utility) { await Task.detached { DotFigure.prepare() }.value } // ready before a page needs it
        .task { await followClock() }
    }

    private var blur: CGFloat { opensCreate && !isSolid ? 8 : 0 }

    private func pick(_ choice: StartMenu.Choice) {
        showsMenu = false
        switch choice {
        case .resume: model.showsLive = true
        case .next(let id):
            Task {
                do { try await model.start(id, at: model.finder.here) } catch { self.error = error.localizedDescription }
            }
        case .choose: selection = .start
        case .create:
            selection = .workouts
            model.wantsNew = .workout
        case .picture: takesPicture = true
        case .tool(let picked): tool = picked
        }
    }

    /// The phone's clock was changed while FLEX is open. Ends with this view.
    private func followClock() async {
        let changes = NotificationCenter.default.notifications(named: .NSSystemClockDidChange).map { _ in }
        for await _ in changes { model.live?.catchUp() }
    }

    /// Opens the live screen named in the launch arguments, for screenshots.
    private func openLiveDetail() async {
        if LaunchOptions.current.detail == .streakWin { return await model.showDemoWin() }
        guard let detail = LaunchOptions.current.detail, [.live, .liveList, .livePlates, .liveThousand, .liveRest, .liveLimit, .liveMinimized, .liveMusic, .interval, .finish, .liveQuiet, .liveForgotten, .liveComplete, .liveLast].contains(detail),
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
        #if DEBUG
        if detail == .liveQuiet || detail == .liveForgotten { return live.pretendQuiet(for: detail == .liveQuiet ? Quiet.askAfter : Quiet.endAfter) }
        #endif
        if detail == .liveComplete {
            for set in live.workout.exercises.flatMap(\.targets) { live.toggleDone(set.id) }
            return
        }
        if detail == .liveLast { // one exercise with one set to go, in the middle of a rest
            for other in live.workout.exercises.dropFirst() { live.remove(other.id) }
            for set in first.targets.dropLast() { live.toggleDone(set.id) }
            return
        }
        for set in first.targets.prefix(2) { live.toggleDone(set.id) }
        if detail == .liveLimit { return live.setRest(nil) }
        if detail != .liveRest { live.skipRest() }
        if detail == .livePlates || detail == .liveThousand { live.usePlates(true, for: first, set: first.targets[2].id) }
        if detail == .liveThousand { live.setPlates(Array(repeating: 4_500, count: 10) + [2_500, 250], of: first.targets[2].id) }
        if detail == .finish { live.showsFinish = true }
        if detail == .liveMinimized { model.showsLive = false }
    }
}

/// Four tabs in a floating pill, with START as a round button beside it.
private struct FlexTabBar: View {
    @Environment(\.colorScheme) private var colorScheme
    @Binding var selection: AppTab
    let onStart: () -> Void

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
        Button { if tab == .start { onStart() } else { selection = tab } } label: { label() }
            .buttonStyle(.plain)
            .accessibilityLabel(tab.title)
            .accessibilityAddTraits(selection == tab ? .isSelected : [])
            .accessibilityHint(tab == .start ? "Shows what you can start" : "")
            .accessibilityShowsLargeContentViewer { Label(tab.title, systemImage: tab.symbol) }
    }

    private func label(for tab: AppTab) -> some View {
        VStack(spacing: 2) {
            Group {
                if tab == .workouts {
                    if selection == tab { FlexIcon(symbol: "dumbbell.fill", size: 32) } else { Image("icon-dumbbell").resizable().interpolation(.high).frame(width: 32, height: 32) }
                } else {
                    Image(systemName: tab.symbol).symbolVariant(selection == tab ? .fill : .none).font(.title3)
                }
            }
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

private extension AppTab {
    var title: String { rawValue.capitalized }

    var symbol: String {
        switch self {
        case .dash: "square.grid.2x2"
        case .workouts: "dumbbell"
        case .start: "play"
        case .logs: "calendar"
        case .music: "music.note"
        }
    }
}
