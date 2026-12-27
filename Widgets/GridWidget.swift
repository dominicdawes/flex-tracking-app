import SwiftUI
import WidgetKit

struct GridEntry: TimelineEntry {
    let date: Date
}

/// Shows an empty grid until Milestone 5 adds the App Group snapshot.
struct GridProvider: TimelineProvider {
    func placeholder(in context: Context) -> GridEntry {
        GridEntry(date: .now)
    }

    func getSnapshot(in context: Context, completion: @escaping (GridEntry) -> Void) {
        completion(GridEntry(date: .now))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<GridEntry>) -> Void) {
        completion(Timeline(entries: [GridEntry(date: .now)], policy: .never))
    }
}

struct GridWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "FLEXGrid", provider: GridProvider()) { _ in
            EmptyGridView()
                .containerBackground(.background, for: .widget)
        }
        .configurationDisplayName("Training grid")
        .description("Your training days at a glance.")
        .supportedFamilies([.systemMedium])
    }
}

private struct EmptyGridView: View {
    private let weeks = 16
    private let days = 7

    var body: some View {
        Grid(horizontalSpacing: 4, verticalSpacing: 4) {
            ForEach(0..<days, id: \.self) { _ in
                GridRow {
                    ForEach(0..<weeks, id: \.self) { _ in
                        RoundedRectangle(cornerRadius: 3)
                            .fill(.quaternary)
                    }
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Training grid, no workouts yet")
    }
}
