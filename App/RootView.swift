import FlexCore
import SwiftUI

struct RootView: View {
    @State private var selection = LaunchOptions.current.initialTab

    var body: some View {
        TabView(selection: $selection) {
            ForEach(AppTab.allCases, id: \.self) { tab in
                Tab(tab.title, systemImage: tab.symbol, value: tab) {
                    EmptyTabView(tab: tab)
                }
            }
        }
    }
}

/// Stands in for each tab until its own milestone.
private struct EmptyTabView: View {
    let tab: AppTab

    var body: some View {
        NavigationStack {
            ContentUnavailableView(
                tab.emptyTitle,
                systemImage: tab.symbol,
                description: Text(tab.emptyMessage)
            )
            .navigationTitle(tab.title)
        }
    }
}

private extension AppTab {
    var title: String {
        switch self {
        case .dash: "Dash"
        case .workouts: "Workouts"
        case .start: "Start"
        case .logs: "Logs"
        case .music: "Music"
        }
    }

    var symbol: String {
        switch self {
        case .dash: "square.grid.2x2"
        case .workouts: "dumbbell"
        case .start: "play.circle.fill"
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

#Preview {
    RootView()
}
