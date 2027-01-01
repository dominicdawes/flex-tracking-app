import FlexCore
import SwiftUI

/// The activity grid and every finished workout, newest first (S15).
struct LogsView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("weekStart") private var weekStart = WeekStart.local
    @State private var path: [Route] = []
    @State private var history: AppModel.History?
    @State private var titleBottom: CGFloat = 0
    @State private var isLoadingMore = false
    @State private var hasOpenedDetail = false
    @State private var showsMonth = LaunchOptions.current.detail == .logsMonth
    @State private var month = LocalDay(.now, in: .current)
    /// The block of the activity grid on screen. 0 is the newest.
    @State private var block = 0
    @State private var calendar: PlanCalendar?
    @State private var stories: [LocalDay: UIImage] = [:]
    @State private var showsWeeks = false
    @State private var picksPast = false
    @State private var picked: SessionEdit?
    @State private var past: SessionEdit?

    enum Route: Hashable { case session(UUID), day(LocalDay), notes }

    private struct Reload: Equatable { let version: Int, isActive: Bool }
    private struct MonthReload: Equatable { let shows: Bool, version: Int, month: LocalDay, plan: Int, stories: Int }

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 12) {
                    DisplayTitle(lead: "Training", accent: "history").largeTitle(bottom: $titleBottom).padding(.bottom, 12)
                    if let history {
                        if history.sessions.isEmpty { empty } else { filled(history) }
                    }
                }
                .padding(16)
                .headerPage()
            }
            .collapsingHeader("Logs", isLeading: true, below: titleBottom)
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button { path = [.notes] } label: { Image(systemName: "magnifyingglass").foregroundStyle(Theme.text) }.accessibilityLabel("Search notes")
                }
                ToolbarItem(placement: .primaryAction) {
                    Button { picksPast = true } label: { Image(systemName: "plus").foregroundStyle(Theme.text) }.accessibilityLabel("Log past workout")
                }
            }
            .profileButton()
            .tabBarRoom()
            .background(ScreenBackground())
            .navigationDestination(for: Route.self) { route in
                switch route {
                case .session(let id): SessionPage(id: id)
                case .day(let day): DayPage(day: day)
                case .notes: NoteSearchPage()
                }
            }
        }
        // The editor opens once the list of workouts has closed.
        .sheet(isPresented: $picksPast, onDismiss: {
            past = picked
            picked = nil
        }) { PastWorkoutPicker { picked = $0 } }
        .sheet(isPresented: $showsWeeks) { WeeksAheadView(start: weekStart) }
        .sheet(item: $past) { SessionEditor(edit: $0) }
        .task(id: MonthReload(shows: showsMonth, version: model.historyVersion, month: month, plan: model.planVersion, stories: model.storyVersion)) {
            guard showsMonth else { return stories = [:] }
            let days = MonthGrid(containing: month, start: weekStart).days
            async let loaded = model.calendar(from: month - 45, through: month + 45)
            async let tiles = model.storyTiles(from: days.first ?? month, through: days.last ?? month)
            let (plan, pictures) = await (loaded, tiles)
            if !Task.isCancelled { (calendar, stories) = (plan, pictures) }
        }
        .task(id: Reload(version: model.historyVersion, isActive: scenePhase == .active)) {
            let loaded = await model.history(count: history?.sessions.count ?? 0)
            guard !Task.isCancelled else { return }
            if history != loaded { history = loaded }
            openDetail()
        }
    }

    @ViewBuilder
    private func filled(_ history: AppModel.History) -> some View {
        // Always of the days on screen, not of all time.
        let grid = MonthGrid(containing: month, start: weekStart)
        let weeks = ActivityGrid(today: history.today, start: weekStart, weeks: ActivityGrid.block, blocksBack: block)
        let trained = showsMonth ? grid.trained(history.days) : weeks.trained(history.days)
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("\(trained) of \(showsMonth ? grid.length : weeks.dayCount) days trained")
                    .font(.flexTitle).foregroundStyle(Theme.text)
                    .contentTransition(.numericText())
                    .animation(.snappy, value: trained)
                Spacer(minLength: 8)
                Button { showsMonth.toggle() } label: {
                    Image(systemName: showsMonth ? "square.grid.3x3.fill" : "calendar").foregroundStyle(Theme.accentText).frame(width: 44, height: 44).contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(showsMonth ? "Show activity grid" : "Show month")
            }
            if showsMonth {
                if let calendar {
                    VStack(spacing: 12) {
                        PageButtons(title: grid.first.number(style: .month), unit: "month", onMove: move)
                        MonthView(grid: grid, calendar: calendar, selected: nil, stories: stories, onPick: open)
                    }
                    .swipesPages(move)
                    CalendarKey()
                    Button("View weeks ahead", systemImage: "calendar.day.timeline.left") { showsWeeks = true }
                        .buttonStyle(TextButtonStyle())
                }
            } else {
                let blocks = ActivityGrid.blocks(back: history.days.min(), today: history.today, start: weekStart)
                VStack(spacing: 12) {
                    PageButtons(title: weeks.dates, unit: "3 months", isFirst: block == blocks - 1, isLast: block == 0) { change in
                        withAnimation(.snappy) { block = min(blocks - 1, max(0, block - change)) }
                    }
                    ActivityGridView(today: history.today, start: weekStart, trained: history.days, blocks: blocks, block: $block, onOpen: open)
                }
            }
        }
        .card()
        Text("Workouts").font(.flexTitle).foregroundStyle(Theme.text).accessibilityAddTraits(.isHeader).padding(.top, 12)
        ForEach(history.sessions) { session in
            NavigationLink(value: Route.session(session.id)) { SessionRow(session: session) }
                .buttonStyle(.plain)
                .onAppear { if session.id == history.sessions.last?.id { loadMore() } }
        }
    }

    private var empty: some View {
        VStack(alignment: .leading, spacing: 12) {
            PoseView(pose: .classic, muscles: .statue).frame(height: 220).frame(maxWidth: .infinity)
            Text("No history yet").font(.flexTitle).foregroundStyle(Theme.text)
            Text("Finished workouts will appear here.").foregroundStyle(Theme.textSecondary)
        }
        .card()
    }

    /// One workout opens straight away. A day with more shows its list.
    private func open(_ day: LocalDay) {
        Task {
            let sessions = await model.sessions(on: day)
            guard path.isEmpty, let first = sessions.first else { return }
            path = [sessions.count == 1 ? .session(first.id) : .day(day)]
        }
    }

    private func move(_ change: Int) {
        month = MonthGrid(containing: month, start: weekStart).moved(by: change, start: weekStart).first
    }

    private func loadMore() {
        guard !isLoadingMore, let shown = history?.sessions.count else { return }
        isLoadingMore = true
        Task {
            let more = await model.olderSessions(skip: shown)
            isLoadingMore = false
            // The list may have been loaded again in the meantime.
            guard history?.sessions.count == shown, !more.isEmpty else { return }
            history?.sessions += more
        }
    }

    /// Opens the page named in the launch arguments, for screenshots.
    private func openDetail() {
        if !hasOpenedDetail, LaunchOptions.current.detail == .searchNotes {
            hasOpenedDetail = true
            path = [.notes]
        }
        guard !hasOpenedDetail, [.session, .story, .editSession, .share, .sharePlace, .shareMuscles, .shareStickers, .storyCamera].contains(LaunchOptions.current.detail) else { return }
        hasOpenedDetail = true
        // The newest one when it is not the demo's history, for the sync check.
        let page = history?.sessions.first { !LaunchOptions.current.usesDemoData || $0.name == "Leg day" }
        if let page { path = [.session(page.id)] }
    }
}

private struct SessionRow: View {
    let session: SessionSummary

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(session.name).font(.flexHeadline).foregroundStyle(Theme.text)
                Text(session.day.text(.short)).font(.flexSubheadline).foregroundStyle(Theme.text)
                Text(session.details).font(.flexSubheadline).foregroundStyle(Theme.textSecondary)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right").foregroundStyle(Theme.textSecondary).accessibilityHidden(true)
        }
        .multilineTextAlignment(.leading)
        .card()
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}

/// A day with more than one workout.
private struct DayPage: View {
    @Environment(AppModel.self) private var model
    @State private var sessions: [SessionSummary] = []
    let day: LocalDay

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                ForEach(sessions) { session in
                    NavigationLink(value: LogsView.Route.session(session.id)) { SessionRow(session: session) }.buttonStyle(.plain)
                }
            }
            .padding(16)
        }
        .tabBarRoom()
        .background(ScreenBackground())
        .navigationTitle(day.text(.long))
        .navigationBarTitleDisplayMode(.inline)
        .task(id: model.historyVersion) { sessions = await model.sessions(on: day) }
    }
}
