import FlexCore
import SwiftUI
import WidgetKit

struct GridEntry: TimelineEntry {
    let date: Date
    let snapshot: GridSnapshot

    var today: LocalDay { LocalDay(date, in: .current) }
}

/// One entry for each of the next seven days, so the grid moves on at midnight
/// without waking FLEX. The app asks for a new timeline after each workout.
struct GridProvider: TimelineProvider {
    private func entry(_ date: Date) -> GridEntry {
        let today = LocalDay(date, in: .current)
        return GridEntry(date: date, snapshot: SharedFile.read(SharedFile.grid) ?? GridSnapshot(days: [LocalDay](), start: .local, today: today))
    }

    func placeholder(in context: Context) -> GridEntry { entry(.now) }

    func getSnapshot(in context: Context, completion: @escaping (GridEntry) -> Void) { completion(entry(.now)) }

    func getTimeline(in context: Context, completion: @escaping (Timeline<GridEntry>) -> Void) {
        let now = entry(.now), calendar = Calendar.current, midnight = calendar.startOfDay(for: .now)
        let later = (1..<7).compactMap { step in
            calendar.date(byAdding: .day, value: step, to: midnight).map { GridEntry(date: $0, snapshot: now.snapshot) }
        }
        completion(Timeline(entries: [now] + later, policy: .atEnd))
    }
}

struct GridWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: SharedFile.grid, provider: GridProvider()) { entry in
            GridWidgetContent(entry: entry).containerBackground(Theme.surface, for: .widget)
        }
        .configurationDisplayName("Training grid")
        .description("The days you trained, at a glance.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

private struct GridWidgetContent: View {
    @Environment(\.widgetFamily) private var family
    let entry: GridEntry

    var body: some View {
        if family == .systemSmall {
            WeekWidgetView(snapshot: entry.snapshot, today: entry.today)
        } else {
            GridWidgetView(snapshot: entry.snapshot, today: entry.today)
        }
    }
}
