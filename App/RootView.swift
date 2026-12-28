import FlexCore
import SwiftUI

struct RootView: View {
    @State private var selection = LaunchOptions.current.initialTab

    var body: some View {
        VStack(spacing: 0) {
            TabView(selection: $selection) {
                ForEach(AppTab.allCases, id: \.self) { tab in
                    Tab(tab.title, systemImage: tab.symbol, value: tab) {
                        Group {
                            if tab == .workouts { WorkoutsView() } else { EmptyTabView(tab: tab) }
                        }
                        .toolbarVisibility(.hidden, for: .tabBar)
                    }
                }
            }
            FlexTabBar(selection: $selection)
        }
        .background(ScreenBackground())
        .ignoresSafeArea(.keyboard, edges: .bottom)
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
