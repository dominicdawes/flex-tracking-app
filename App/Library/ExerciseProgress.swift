import FlexCore
import SwiftUI

/// An exercise's top set, estimated max, volume and reps over time (M3).
struct ExerciseProgress: View {
    @Environment(AppModel.self) private var model
    @AppStorage("weightUnit") private var unit = WeightUnit.lb
    @AppStorage("weekStart") private var weekStart = WeekStart.local
    @State private var sets: [ExerciseSet]?
    @State private var metrics: [ProgressMetric] = []
    @State private var metric = ProgressMetric.topSet
    @State private var period = ProgressPeriod.week
    @State private var points: [ProgressPoint] = []
    @State private var selected: Date?
    let exerciseId: UUID

    private struct Reload: Equatable { let version: Int, id: UUID }
    private struct Choice: Equatable { let metric: ProgressMetric, period: ProgressPeriod, unit: WeightUnit, start: WeekStart }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("Progress").font(.flexTitle).foregroundStyle(Theme.text).accessibilityAddTraits(.isHeader)
                Spacer(minLength: 8)
                if metrics.count > 1 {
                    Picker("Measure", selection: $metric) {
                        ForEach(metrics, id: \.self) { Text($0.title) }
                    }
                    .pickerStyle(.menu)
                    .tint(Theme.accentText)
                }
            }
            if metrics.isEmpty {
                Text(sets == nil ? " " : "Finish a workout with this exercise to see your progress.").foregroundStyle(Theme.textSecondary)
            } else {
                Picker("Period", selection: $period) {
                    ForEach(ProgressPeriod.allCases, id: \.self) { Text($0.title) }
                }
                .pickerStyle(.segmented)
                if let point = selected.flatMap(points.nearest) ?? points.last {
                    ChartReading(value: text(point.value), detail: detail(point.day))
                    TimeChart(points: points, style: metric == .volume ? .bars : .line, selected: $selected).accessibilityLabel(metric.title)
                } else {
                    Text("Nothing in this period.").foregroundStyle(Theme.textSecondary)
                }
            }
        }
        .card()
        .task(id: Reload(version: model.historyVersion, id: exerciseId)) {
            let loaded = await model.exerciseSets(exerciseId)
            guard !Task.isCancelled, loaded != sets else { return }
            sets = loaded
            metrics = ProgressMetric.useful(for: loaded)
            if !metrics.contains(metric), let first = metrics.first { metric = first }
            fill()
        }
        .onChange(of: Choice(metric: metric, period: period, unit: unit, start: weekStart)) { fill() }
    }

    private func fill() {
        selected = nil
        points = Training.progress(sets ?? [], metric, by: period, start: weekStart, today: LocalDay(.now, in: .current)).map {
            ProgressPoint(day: $0.day, value: metric.isWeight ? unit.value(ofKilograms: $0.value) : $0.value)
        }
    }

    private func text(_ value: Double) -> String {
        switch metric {
        case .topSet, .oneRepMax: "\(value.formatted(.number.precision(.fractionLength(0...1)))) \(unit.rawValue)"
        case .volume: "\(Int(value.rounded()).formatted()) \(unit.rawValue)"
        case .reps: "\(Int(value)) \(value == 1 ? "rep" : "reps")"
        case .time: Duration.seconds(value).formatted(.time(pattern: .minuteSecond))
        }
    }

    private func detail(_ day: LocalDay) -> String {
        switch period {
        case .day: day.text(.short)
        case .week: "Week of \(day.text(.short))"
        case .month: day.chartDate.formatted(.dateTime.month(.wide).year())
        case .year: day.chartDate.formatted(.dateTime.year())
        }
    }
}
