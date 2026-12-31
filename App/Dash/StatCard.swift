import Charts
import FlexCore
import SwiftUI

/// One card on Dash: a label, one large number with a small unit, a line of
/// text, then a small chart or picture. See "Stat cards" in docs/DESIGN.md.
struct StatCard<Picture: View>: View {
    let title: String
    var value: String?
    var unit = ""
    let detail: String
    @ViewBuilder var picture: Picture

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text(title).font(.flexSubheadlineMedium).foregroundStyle(Theme.text)
                Spacer(minLength: 4)
                Image(systemName: "chevron.right").font(.flexFootnote).foregroundStyle(Theme.textSecondary).accessibilityHidden(true)
            }
            picture
            Spacer(minLength: 0)
            if let value {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(value).font(.flexReps).foregroundStyle(Theme.text).minimumScaleFactor(0.5)
                    if !unit.isEmpty { Text(unit).font(.flexFootnote).foregroundStyle(Theme.textSecondary) }
                }
                .lineLimit(1)
                .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            }
            Text(detail).font(.flexFootnote).foregroundStyle(Theme.textSecondary).multilineTextAlignment(.leading)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .card()
        .contentShape(.rect)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue([value.map { "\($0) \(unit)" }, detail].compactMap(\.self).joined(separator: ". "))
    }
}

/// A line without axes and a soft light below it, for a card. Only drawing, so it is skipped unless its points change.
struct Sparkline: View {
    let values: [Double]

    var body: some View {
        Canvas { context, size in
            guard values.count > 1, let low = values.min(), let high = values.max() else { return }
            let span = max(high - low, 0.001), step = (size.width - 6) / Double(values.count - 1)
            var line = Path(), dots = Path(), last = CGPoint.zero
            for (index, value) in values.enumerated() {
                let point = CGPoint(x: 3 + Double(index) * step, y: 3 + (1 - (value - low) / span) * (size.height - 6))
                last = point
                if index == 0 { line.move(to: point) } else { line.addLine(to: point) }
                if index == values.count - 1 { dots.addEllipse(in: CGRect(x: point.x - 3, y: point.y - 3, width: 6, height: 6)) }
            }
            var area = line
            area.addLine(to: CGPoint(x: last.x, y: size.height))
            area.addLine(to: CGPoint(x: 3, y: size.height))
            area.closeSubpath()
            context.fill(area, with: .linearGradient(
                Gradient(colors: [Theme.text.opacity(0.28), Theme.text.opacity(0)]), startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)
            ))
            context.stroke(line, with: .color(Theme.textSecondary), lineWidth: 2)
            context.fill(dots, with: .color(Theme.accentText))
        }
        .frame(height: 40)
        .accessibilityHidden(true)
    }
}

/// Small bars without axes. The last `bright` ones stand out.
struct MiniBars: View {
    let values: [Double]
    let bright: Int

    var body: some View {
        Canvas { context, size in
            let most = max(values.max() ?? 0, 0.001), pitch = size.width / Double(max(values.count, 1))
            var old = Path(), new = Path()
            for (index, value) in values.enumerated() {
                let height = max(2, value / most * size.height)
                let bar = Path(roundedRect: CGRect(x: Double(index) * pitch, y: size.height - height, width: max(1, pitch - 2), height: height), cornerRadius: 1.5)
                if index >= values.count - bright { new.addPath(bar) } else { old.addPath(bar) }
            }
            context.fill(old, with: .color(Theme.dotOff))
            context.fill(new, with: .color(Theme.text))
        }
        .frame(height: 40)
        .accessibilityHidden(true)
    }
}

/// A chart over time. Touch it to read one point. A goal is a dashed line, and
/// its range a soft band.
struct TimeChart: View {
    enum Style: Equatable { case line, bars }

    let points: [ProgressPoint]
    var style = Style.line
    var goal: Double?
    var range: Double?
    /// A soft light below the line.
    var isFilled = false
    var height: CGFloat = 200
    @Binding var selected: Date?

    var body: some View {
        Chart {
            if let goal {
                if let range, range > 0 {
                    RectangleMark(yStart: .value("Lowest", goal - range), yEnd: .value("Highest", goal + range))
                        .foregroundStyle(Theme.accentText.opacity(0.12))
                }
                RuleMark(y: .value("Goal", goal))
                    .foregroundStyle(Theme.accentText)
                    .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
            }
            if isFilled, let lowest {
                ForEach(points) { point in
                    AreaMark(x: .value("Date", point.day.chartDate), yStart: .value("Lowest", lowest), yEnd: .value("Value", point.value))
                        .foregroundStyle(.linearGradient(colors: [Theme.text.opacity(0.28), Theme.text.opacity(0)], startPoint: .top, endPoint: .bottom))
                        .accessibilityHidden(true)
                }
            }
            ForEach(points) { point in
                if style == .bars {
                    BarMark(x: .value("Date", point.day.chartDate), y: .value("Value", point.value), width: .fixed(barWidth))
                        .foregroundStyle(Theme.text)
                        .cornerRadius(2)
                } else {
                    LineMark(x: .value("Date", point.day.chartDate), y: .value("Value", point.value))
                        .foregroundStyle(Theme.text)
                        .lineStyle(StrokeStyle(lineWidth: 2))
                    if points.count <= 40 {
                        PointMark(x: .value("Date", point.day.chartDate), y: .value("Value", point.value)).foregroundStyle(Theme.text).symbolSize(24)
                    }
                }
            }
            if let selected, let near = points.nearest(to: selected) {
                RuleMark(x: .value("Selected", near.day.chartDate)).foregroundStyle(Theme.textSecondary).lineStyle(StrokeStyle(lineWidth: 1))
            }
        }
        .chartYScale(domain: .automatic(includesZero: style == .bars))
        // Half of the first bar would otherwise lie on the numbers beside it.
        .chartXScale(range: .plotDimension(padding: style == .bars ? barWidth / 2 + 4 : 0))
        .chartXSelection(value: $selected)
        .chartXAxis {
            AxisMarks(values: .automatic(desiredCount: 4)) { _ in
                AxisGridLine().foregroundStyle(Theme.border)
                AxisValueLabel().foregroundStyle(Theme.textSecondary)
            }
        }
        .chartYAxis {
            AxisMarks(position: .leading, values: .automatic(desiredCount: 4)) { _ in
                AxisGridLine().foregroundStyle(Theme.border)
                AxisValueLabel().foregroundStyle(Theme.textSecondary)
            }
        }
        .font(.flexCaption)
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .frame(height: height)
    }

    /// Where the light ends: the lowest thing on the chart, so that it never stretches the axis.
    private var lowest: Double? { (points.map(\.value) + [goal.map { $0 - (range ?? 0) }].compactMap(\.self)).min() }

    private var barWidth: CGFloat { max(2, min(18, 260 / CGFloat(max(points.count, 1)))) }
}

extension [ProgressPoint] {
    func nearest(to date: Date) -> ProgressPoint? {
        self.min { abs($0.day.chartDate.timeIntervalSince(date)) < abs($1.day.chartDate.timeIntervalSince(date)) }
    }
}

/// A large number with its date, above a chart.
struct ChartReading: View {
    let value: String
    let detail: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value).font(.flexReps).foregroundStyle(Theme.text).lineLimit(1).minimumScaleFactor(0.6).dynamicTypeSize(...DynamicTypeSize.accessibility1)
            Text(detail).font(.flexFootnote).foregroundStyle(Theme.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}
