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

    enum Route: Hashable { case session(UUID), day(LocalDay) }

    private struct Reload: Equatable { let version: Int, isActive: Bool }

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
            .collapsingHeader("Logs", below: titleBottom)
            .profileButton()
            .tabBarRoom()
            .background(ScreenBackground())
            .navigationDestination(for: Route.self) { route in
                switch route {
                case .session(let id): SessionPage(id: id)
                case .day(let day): DayPage(day: day)
                }
            }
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
        VStack(alignment: .leading, spacing: 16) {
            Text("\(history.days.count) \(history.days.count == 1 ? "day" : "days") trained").font(.flexTitle).foregroundStyle(Theme.text)
            ActivityGridView(grid: ActivityGrid(today: history.today, start: weekStart), trained: history.days, onOpen: open)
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
        guard !hasOpenedDetail, LaunchOptions.current.detail == .session else { return }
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
        .task(id: day) { sessions = await model.sessions(on: day) }
    }
}
