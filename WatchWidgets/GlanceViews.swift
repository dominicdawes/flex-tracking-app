import FlexCore
import SwiftUI

/// What a complication says about one day.
struct GlanceText: Equatable {
    /// "Push and pull" or "Rest day"
    let title: String
    /// "about 45 min · 18 sets" or "Next: Leg day, Tuesday"
    let details: String
    /// "45 min", "Rest" or "Tue"
    let short: String

    init(_ week: WeekAhead?, on day: LocalDay) {
        if let plan = week?.plans(on: day).first {
            title = plan.name
            details = plan.details
            short = plan.length?.replacingOccurrences(of: "about ", with: "") ?? "Go"
        } else if let next = week?.next(after: day), let plan = next.plans.first {
            title = "Rest day"
            details = "Next: \(plan.name), \(Weekday.name(next.day.weekday))"
            short = String(Weekday.name(next.day.weekday).prefix(3))
        } else {
            title = "FLEX"
            details = "Nothing planned"
            short = "FLEX"
        }
    }
}

/// The wide complication.
struct GlanceRectangle: View {
    let text: GlanceText

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 4) {
                Image(systemName: "dumbbell.fill").font(.caption2)
                Text("FLEX").font(.caption2.weight(.semibold))
            }
            .foregroundStyle(Color(red: 0.773, green: 0.925, blue: 0.365))
            Text(text.title).font(.headline).lineLimit(1).minimumScaleFactor(0.8)
            Text(text.details).font(.caption2).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

/// The round complication.
struct GlanceCircle: View {
    let text: GlanceText

    var body: some View {
        VStack(spacing: 1) {
            Image(systemName: "dumbbell.fill").font(.system(size: 14))
            Text(text.short).font(.system(size: 11, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.6)
        }
        .padding(4)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(text.title), \(text.details)")
    }
}
