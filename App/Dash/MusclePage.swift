import FlexCore
import SwiftUI

/// Muscle maps for volume, recovery and gaps, and every muscle over 12 weeks (M4).
struct MusclePage: View {
    @AppStorage("weightUnit") private var unit = WeightUnit.lb
    @State private var view = MuscleView.volume
    @State private var picked: Muscle?
    let stats: MuscleStats

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 16) {
                Picker("Muscle view", selection: $view) {
                    ForEach(MuscleView.allCases, id: \.self) { Text($0.title) }
                }
                .pickerStyle(.segmented)
                Text(view.hint).font(.flexSubheadline).foregroundStyle(Theme.textSecondary)
                MuscleMaps(muscles: stats.map(view), tooMuch: tooMuch) { picked = $0 }.equatable()
                if stats.isEmpty {
                    Text("Finish a workout to light up your muscles.").foregroundStyle(Theme.textSecondary)
                } else {
                    let ranked = stats.ranked(view)
                    if ranked.isEmpty { Text(view == .volume ? "No sets in the past 7 days." : "Every muscle is fresh.").foregroundStyle(Theme.textSecondary) }
                    ForEach(ranked, id: \.self) { muscle in
                        Button { picked = muscle } label: { row(muscle) }.buttonStyle(.plain)
                    }
                }
            }
            .padding(16)
        }
        .tabBarRoom()
        .background(ScreenBackground())
        .navigationTitle("Muscles")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $picked) { MuscleHistory(stats: stats, muscle: $0) }
    }

    /// Too many sets this week. The other two views are about something else.
    private var tooMuch: [Muscle] { view == .volume ? stats.overloads.map(\.muscle) : [] }

    private func row(_ muscle: Muscle) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 12) {
                name(muscle)
                Spacer(minLength: 8)
                Text(value(muscle)).font(.flexHeadline).foregroundStyle(Theme.text)
                chevron
            }
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    name(muscle)
                    Text(value(muscle)).font(.flexHeadline).foregroundStyle(Theme.text)
                }
                Spacer(minLength: 8)
                chevron
            }
        }
        .frame(minHeight: 32)
        .card()
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
        .accessibilityHint("Shows 12 weeks")
    }

    private var chevron: some View {
        Image(systemName: "chevron.right").font(.flexFootnote).foregroundStyle(Theme.textSecondary).accessibilityHidden(true)
    }

    private func name(_ muscle: Muscle) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(muscle.title).foregroundStyle(Theme.text)
            if view == .volume { Text(stats.setText(muscle)).font(.flexFootnote).foregroundStyle(Theme.textSecondary) }
            if tooMuch.contains(muscle) { Text("More than usual").font(.flexFootnote).foregroundStyle(Theme.strainOver) }
        }
    }

    private func value(_ muscle: Muscle) -> String {
        switch view {
        case .volume: stats.volume[muscle].map { unit.text(kilograms: $0) } ?? "Body weight"
        case .recovering: stats.tiredness(muscle)
        case .untrained: stats.lastTrainedText(muscle)
        }
    }
}

extension Muscle: @retroactive Identifiable {
    public var id: String { rawValue }
}

/// Only redrawn when another muscle lights up.
private struct MuscleMaps: View, Equatable {
    let muscles: [MuscleUse]
    let tooMuch: [Muscle]
    let onTap: (Muscle) -> Void

    nonisolated static func == (a: MuscleMaps, b: MuscleMaps) -> Bool { a.muscles == b.muscles && a.tooMuch == b.tooMuch }

    var body: some View {
        HStack(spacing: 24) {
            ForEach(BodySide.allCases, id: \.self) { MuscleMapView(side: $0, muscles: muscles, tooMuch: tooMuch, onTap: onTap) }
        }
        .frame(height: 320)
        .frame(maxWidth: .infinity)
        .accessibilityHidden(true) // the list below says the same
    }
}

/// One muscle over the past 12 weeks.
private struct MuscleHistory: View {
    private enum Metric: String, CaseIterable { case sets = "Sets", volume = "Volume", fatigue = "Fatigue" }

    @Environment(\.dismiss) private var dismiss
    @AppStorage("weightUnit") private var unit = WeightUnit.lb
    @State private var metric = Metric.sets
    @State private var points: [ProgressPoint] = []
    @State private var selected: Date?
    let stats: MuscleStats
    let muscle: Muscle

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Picker("Measure", selection: $metric) {
                        ForEach(Metric.allCases, id: \.self) { Text($0.rawValue) }
                    }
                    .pickerStyle(.segmented)
                    if points.allSatisfy({ $0.value < 0.01 }) {
                        Text("Nothing in the past 12 weeks.").foregroundStyle(Theme.textSecondary)
                    } else {
                        if let point = selected.flatMap(points.nearest) ?? points.last {
                            ChartReading(value: text(point.value), detail: detail(point))
                        }
                        TimeChart(points: points, style: metric == .fatigue ? .line : .bars, selected: $selected)
                            .accessibilityLabel("\(muscle.title), \(metric.rawValue)")
                    }
                    LabeledContent("Last trained", value: stats.lastTrainedText(muscle)).card()
                    LabeledContent("Now", value: stats.tiredness(muscle)).card()
                    Text(metric == .fatigue ? "An estimate from your sets and effort. Not medical advice." : "Helping muscles get half of a set, and lightly used ones a quarter.")
                        .font(.flexFootnote).foregroundStyle(Theme.textSecondary)
                }
                .foregroundStyle(Theme.text)
                .padding(16)
            }
            .background(ScreenBackground())
            .navigationTitle(muscle.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        .onChange(of: metric, initial: true) {
            selected = nil
            points = switch metric {
            case .sets: weekly(stats.weeklySets[muscle] ?? [])
            case .volume: weekly((stats.weeklyVolume[muscle] ?? []).map(unit.value(ofKilograms:)))
            case .fatigue: (stats.dailyFatigue[muscle] ?? []).enumerated().map { ProgressPoint(day: stats.today - (MuscleStats.weeks * 7 - 1 - $0.offset), value: $0.element) }
            }
        }
    }

    /// Each point sits on the last day of its 7 days.
    private func weekly(_ values: [Double]) -> [ProgressPoint] {
        values.enumerated().map { ProgressPoint(day: stats.today - (MuscleStats.weeks - 1 - $0.offset) * 7, value: $0.element) }
    }

    private func text(_ value: Double) -> String {
        switch metric {
        case .sets: "\(value.formatted(.number.precision(.fractionLength(0...1)))) sets"
        case .volume: "\(Int(value.rounded()).formatted()) \(unit.rawValue)"
        case .fatigue: value.formatted(.number.precision(.fractionLength(1)))
        }
    }

    private func detail(_ point: ProgressPoint) -> String {
        metric == .fatigue ? point.day.text(.short) : "7 days to \(point.day.text(.short))"
    }
}
