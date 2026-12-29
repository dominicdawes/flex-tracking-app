import FlexCore
import SwiftUI
import WidgetKit

struct StreakEntry: TimelineEntry {
    let date: Date
    /// Already on this entry's day.
    let streak: Streak

    var today: LocalDay { LocalDay(date, in: .current) }
}

/// One entry a day, so the warning comes without waking FLEX (S16).
struct StreakProvider: TimelineProvider {
    private var saved: Streak {
        SharedFile.read(SharedFile.streak) ?? Streak(sessionDays: [], goals: [], planned: 3, start: .local, today: LocalDay(.now, in: .current))
    }

    private func entry(_ date: Date, _ streak: Streak) -> StreakEntry {
        StreakEntry(date: date, streak: streak.on(LocalDay(date, in: .current)))
    }

    func placeholder(in context: Context) -> StreakEntry { entry(.now, saved) }

    func getSnapshot(in context: Context, completion: @escaping (StreakEntry) -> Void) { completion(entry(.now, saved)) }

    func getTimeline(in context: Context, completion: @escaping (Timeline<StreakEntry>) -> Void) {
        let streak = saved, calendar = Calendar.current, midnight = calendar.startOfDay(for: .now)
        let later = (1..<8).compactMap { step in calendar.date(byAdding: .day, value: step, to: midnight).map { entry($0, streak) } }
        completion(Timeline(entries: [entry(.now, streak)] + later, policy: .atEnd))
    }
}

struct StreakWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: SharedFile.streak, provider: StreakProvider()) { entry in
            StreakWidgetView(streak: entry.streak, today: entry.today).containerBackground(Theme.surface, for: .widget)
        }
        .configurationDisplayName("Streak")
        .description("Your weekly streak, and a warning before it ends.")
        .supportedFamilies([.systemSmall])
    }
}
