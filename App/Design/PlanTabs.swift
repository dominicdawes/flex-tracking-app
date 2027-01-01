import FlexCore
import SwiftUI

/// The two halves of a plan's page (S67).
enum PlanTab: String, CaseIterable {
    case overview, details

    /// Overview, unless a screenshot asks for the other one.
    static var first: PlanTab {
        switch LaunchOptions.current.detail {
        case .planCalendar, .presetDetails, .programDetails, .routineDetails, .seasonPlanDetails: .details
        default: .overview
        }
    }
}

/// Two words to tap, with a line that slides below the picked one.
struct PlanTabs: View {
    @Binding var tab: PlanTab
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var space

    var body: some View {
        HStack(spacing: 28) {
            ForEach(PlanTab.allCases, id: \.self) { choice in
                Button { tab = choice } label: {
                    Text(choice.rawValue.capitalized)
                        .font(.flexHeadline)
                        .foregroundStyle(tab == choice ? Theme.text : Theme.textSecondary)
                        .frame(minHeight: 44)
                        .overlay(alignment: .bottom) {
                            if tab == choice { Capsule().fill(Theme.accentText).frame(height: 3).matchedGeometryEffect(id: "line", in: space) }
                        }
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(tab == choice ? .isSelected : [])
            }
            Spacer(minLength: 0)
            DictionaryLink()
        }
        .animation(reduceMotion ? nil : .snappy(duration: 0.25), value: tab)
        .background(alignment: .bottom) { Theme.border.frame(height: 1) }
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
        .sensoryFeedback(.selection, trigger: tab)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Parts of this page")
    }
}

/// A heading with text or rows, straight on the page.
struct OverviewSection<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title).font(.flexTitle).foregroundStyle(Theme.text).accessibilityAddTraits(.isHeader)
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// "Mon  Upper heavy" for each day, with a moon on days of rest.
struct SplitList: View {
    let days: [SplitDay]
    /// Wide enough for the widest day, so that the workouts line up.
    @ScaledMetric(relativeTo: .body) private var wide = 42.0

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            ForEach(days) { day in
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    Text(day.day).foregroundStyle(Theme.textSecondary).frame(minWidth: day.day.count > 3 ? wide * 1.3 : wide, alignment: .leading)
                    if let plan = day.plan {
                        Text(plan).foregroundStyle(Theme.text)
                    } else {
                        Label("Rest", systemImage: "moon.fill").labelStyle(RestLabel()).foregroundStyle(Theme.textSecondary)
                    }
                    Spacer(minLength: 0)
                    if day.isNext { Text("Next").foregroundStyle(Theme.accentText) }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(day.spokenDay), \(day.plan ?? "Rest")\(day.isNext ? ", next" : "")")
            }
        }
    }

    private struct RestLabel: LabelStyle {
        func makeBody(configuration: Configuration) -> some View {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                configuration.icon.font(.flexFootnote)
                configuration.title
            }
        }
    }
}

/// "Weeks 1 to 3, Base", with what those weeks are for.
struct PhaseList: View {
    let spans: [PhaseSpan]
    let note: (PhaseSpan) -> String?

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            ForEach(spans) { span in
                VStack(alignment: .leading, spacing: 2) {
                    Text(span.weeks).font(.flexFootnote).foregroundStyle(Theme.textSecondary)
                    if let title = span.type.title { Text(title).font(.flexHeadline).foregroundStyle(Theme.text) }
                    if let note = note(span) { Text(note).foregroundStyle(span.type.title == nil ? Theme.text : Theme.textSecondary) }
                }
                .accessibilityElement(children: .combine)
            }
        }
    }
}
