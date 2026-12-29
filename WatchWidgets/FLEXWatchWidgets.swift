import FlexCore
import SwiftUI
import WidgetKit

@main
struct FLEXWatchWidgets: WidgetBundle {
    var body: some Widget { TodayWidget() }
}

struct TodayEntry: TimelineEntry {
    let date: Date
    let text: GlanceText
}

/// One entry for each of the next seven days, so the watch face changes at
/// midnight without waking FLEX.
struct TodayProvider: TimelineProvider {
    private var sample: TodayEntry { TodayEntry(date: .now, text: GlanceText(Glance.read(), on: LocalDay(.now, in: .current))) }

    func placeholder(in context: Context) -> TodayEntry { sample }

    func getSnapshot(in context: Context, completion: @escaping (TodayEntry) -> Void) { completion(sample) }

    func getTimeline(in context: Context, completion: @escaping (Timeline<TodayEntry>) -> Void) {
        let week = Glance.read(), calendar = Calendar.current, midnight = calendar.startOfDay(for: .now)
        let entries = (0..<7).compactMap { step -> TodayEntry? in
            guard let date = calendar.date(byAdding: .day, value: step, to: midnight) else { return nil }
            return TodayEntry(date: step == 0 ? .now : date, text: GlanceText(week, on: LocalDay(date, in: .current)))
        }
        completion(Timeline(entries: entries, policy: .atEnd))
    }
}

struct TodayWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "FLEXToday", provider: TodayProvider()) { entry in
            TodayWidgetView(text: entry.text).containerBackground(.clear, for: .widget)
        }
        .configurationDisplayName("Today’s workout")
        .description("What is planned for today.")
        .supportedFamilies([.accessoryRectangular, .accessoryCircular, .accessoryCorner, .accessoryInline])
    }
}

private struct TodayWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let text: GlanceText

    var body: some View {
        switch family {
        case .accessoryRectangular: GlanceRectangle(text: text)
        case .accessoryCorner: Image(systemName: "dumbbell.fill").font(.title3).widgetLabel(text.title)
        case .accessoryInline: Label(text.title, systemImage: "dumbbell.fill")
        default:
            ZStack {
                AccessoryWidgetBackground()
                GlanceCircle(text: text)
            }
        }
    }
}
