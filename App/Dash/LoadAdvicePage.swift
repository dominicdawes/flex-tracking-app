import FlexCore
import SwiftUI

/// One sentence about too much training, with "Learn more" (C15). On Dash it is under the muscle map.
struct LoadWarningRow: View {
    let warning: LoadWarning

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Image(systemName: "exclamationmark.circle.fill").foregroundStyle(Theme.strainOver).accessibilityHidden(true)
                Text(warning.sentence).font(.flexSubheadline).foregroundStyle(Theme.text).fixedSize(horizontal: false, vertical: true)
            }
            NavigationLink(value: DashView.Route.advice) {
                Text("Learn more")
                    .font(.flexSubheadlineMedium)
                    .foregroundStyle(Theme.text)
                    .padding(.horizontal, 18)
                    .frame(minHeight: 44)
                    .background(Theme.surfaceRaised, in: .capsule)
                    .contentShape(.capsule)
            }
            .buttonStyle(.plain)
            .accessibilityHint("Explains the training load warning")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// What FLEX saw, how it worked it out, and what to do now.
struct LoadAdvicePage: View {
    let warning: LoadWarning
    let data: DashData

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                DisplayTitle(lead: "Time to", accent: "ease off")
                Text(warning.sentence).foregroundStyle(Theme.text)
                if !warning.muscles.isEmpty {
                    HStack(spacing: 24) {
                        ForEach(BodySide.allCases, id: \.self) { MuscleMapView(side: $0, muscles: [], tooMuch: warning.muscles.map(\.muscle)) }
                    }
                    .frame(height: 240)
                    .frame(maxWidth: .infinity)
                    .accessibilityHidden(true) // the numbers below say the same
                }
                part("What FLEX saw") {
                    ForEach(warning.muscles) { item in
                        Comparison(title: item.muscle.title, now: item.sets, usual: item.usual, unit: "sets")
                    }
                    if warning.state != nil {
                        Comparison(title: "All your training", now: week(7), usual: week(28), unit: "load")
                    }
                }
                part("How FLEX worked it out") {
                    if !warning.muscles.isEmpty {
                        text("Your sets of the past 7 days, against an average week of the past four. Helping muscles get half of a set, and lightly used ones a quarter.")
                        text("A muscle is marked at one and a half times its usual week, from 10 sets up, and only while it is still tired.")
                    }
                    if warning.state != nil {
                        text("Load is your effort for the whole session times its minutes. The past 7 days are more than 1.3 times your usual.")
                    }
                }
                part("What to do") {
                    ForEach(Array(warning.advice.enumerated()), id: \.offset) { index, step in
                        HStack(alignment: .firstTextBaseline, spacing: 12) {
                            Text("\(index + 1)").font(.flexHeadline).monospacedDigit().foregroundStyle(Theme.accentText).accessibilityHidden(true)
                            text(step)
                        }
                    }
                }
                Text("These are estimates about your training, not a diagnosis. The mark goes away by itself as you rest.")
                    .font(.flexFootnote).foregroundStyle(Theme.textSecondary)
            }
            .padding(16)
        }
        .tabBarRoom()
        .background(ScreenBackground())
        .navigationTitle("Training load")
        .navigationBarTitleDisplayMode(.inline)
    }

    /// The load of a week, as an average of the past `days`.
    private func week(_ days: Int) -> Double {
        (0..<days).reduce(0) { $0 + (data.loads[data.today - $1] ?? 0) } * 7 / Double(days)
    }

    private func text(_ words: String) -> some View {
        Text(words).foregroundStyle(Theme.textSecondary).fixedSize(horizontal: false, vertical: true)
    }

    private func part(_ title: String, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title).font(.flexTitle).foregroundStyle(Theme.text).accessibilityAddTraits(.isHeader)
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }
}

/// This week above a usual week, as two bars.
private struct Comparison: View {
    let title: String
    let now: Double
    let usual: Double
    let unit: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.flexHeadline).foregroundStyle(Theme.text)
            bar("This week", now, Theme.strainOver)
            bar("A usual week", usual, Theme.dotOff)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue("\(number(now)) \(unit) this week, \(number(usual)) in a usual week")
    }

    private func bar(_ name: String, _ value: Double, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            LabeledContent(name) { Text("\(number(value)) \(unit)").foregroundStyle(Theme.text) }
                .font(.flexSubheadline).foregroundStyle(Theme.textSecondary)
            Capsule().fill(color).frame(height: 8)
                .scaleEffect(x: max(0.02, value / max(now, usual, 0.01)), anchor: .leading)
        }
    }

    private func number(_ value: Double) -> String {
        unit == "sets" ? value.formatted(.number.precision(.fractionLength(0...1))) : Int(value.rounded()).formatted()
    }
}
