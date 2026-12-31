import FlexCore
import SwiftUI

/// The training state, its two averages, and each day's load.
struct LoadPage: View {
    @State private var points: [ProgressPoint] = []
    @State private var selected: Date?
    let data: DashData

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(data.load.state.title).font(.flexReps).foregroundStyle(data.load.state.color)
                    Text(data.load.state.hint).foregroundStyle(Theme.textSecondary)
                }
                .accessibilityElement(children: .combine)
                if let warning = data.warning { LoadWarningRow(warning: warning).card() }
                VStack(alignment: .leading, spacing: 16) {
                    Text("Past 12 weeks").font(.flexTitle).foregroundStyle(Theme.text)
                    if points.allSatisfy({ $0.value == 0 }) {
                        Text("Finish a workout to see its load here.").foregroundStyle(Theme.textSecondary)
                    } else {
                        if let point = selected.flatMap(points.nearest) ?? points.last {
                            ChartReading(value: Int(point.value.rounded()).formatted(), detail: "7 days to \(point.day.text(.short))")
                        }
                        TimeChart(points: points, style: .bars, selected: $selected).accessibilityLabel("Training load of each week")
                    }
                }
                .card()
                fact("Average of the past 7 days", average(7))
                fact("Average of the past 28 days", average(28))
                if let ratio = data.load.ratio { fact("7 days against 28", ratio.formatted(.number.precision(.fractionLength(2)))) }
                Text("Load is your effort for the whole session times its minutes. These are estimates, not medical advice.")
                    .font(.flexFootnote).foregroundStyle(Theme.textSecondary)
            }
            .padding(16)
        }
        .tabBarRoom()
        .background(ScreenBackground())
        .navigationTitle("Training load")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: data, initial: true) {
            points = (0..<12).reversed().map { week in
                let last = data.today - week * 7
                return ProgressPoint(day: last, value: (0..<7).reduce(0) { $0 + (data.loads[last - $1] ?? 0) })
            }
        }
    }

    private func average(_ days: Int) -> String {
        Int(((0..<days).reduce(0) { $0 + (data.loads[data.today - $1] ?? 0) } / Double(days)).rounded()).formatted()
    }

    private func fact(_ title: String, _ value: String) -> some View {
        LabeledContent(title) { Text(value).font(.flexHeadline).foregroundStyle(Theme.text) }.foregroundStyle(Theme.textSecondary).card()
    }
}
