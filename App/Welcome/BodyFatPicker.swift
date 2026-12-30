import FlexCore
import SwiftUI

/// Rough pictures, or a typed number (S19).
struct BodyFatPicker: View {
    @Binding var text: String
    @State private var scale: BodyFatScale
    @ScaledMetric private var pictureWidth = 100.0

    init(text: Binding<String>, sex: Sex?) {
        _text = text
        _scale = State(initialValue: BodyFatScale(sex))
    }

    var body: some View {
        let picked = BodyFat.percent(typed: text).flatMap(scale.range)
        VStack(alignment: .leading, spacing: 16) {
            Picker("Show ranges for", selection: $scale) {
                ForEach(BodyFatScale.allCases, id: \.self) { Text($0.title) }
            }
            .pickerStyle(.segmented)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: pictureWidth), spacing: 8)], spacing: 8) {
                ForEach(scale.ranges) { range in
                    picture(of: range, isPicked: range == picked)
                }
            }
            HStack {
                TextField("Or type a number", text: $text)
                    .keyboardType(.decimalPad)
                    .accessibilityLabel("Body fat percentage")
                Text("%").foregroundStyle(Theme.textSecondary).accessibilityHidden(true)
            }
            .padding(16)
            .frame(minHeight: 56)
            .background(Theme.surfaceRaised, in: .rect(cornerRadius: 16))
        }
    }

    private func picture(of range: BodyFatRange, isPicked: Bool) -> some View {
        Button { text = BodyFat.text(range.estimate) } label: {
            VStack(spacing: 8) {
                TorsoPicture(level: range.level)
                    .aspectRatio(1, contentMode: .fit)
                    .clipShape(.rect(cornerRadius: 8))
                Text(range.text).font(.flexSubheadlineMedium).foregroundStyle(Theme.text)
            }
            .padding(8)
            .background(Theme.surface, in: .rect(cornerRadius: 16))
            .overlay {
                RoundedRectangle(cornerRadius: 16)
                    .strokeBorder(isPicked ? Theme.accentText : Theme.border, lineWidth: isPicked ? 3 : 1)
            }
            .overlay(alignment: .topTrailing) {
                if isPicked {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.title3)
                        .foregroundStyle(Theme.accentText)
                        .padding(10)
                }
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(range.spoken)
        .accessibilityAddTraits(isPicked ? .isSelected : [])
    }
}

/// FLEX's own drawing of a torso, from lean (0) to heavy (5). Not a measurement.
private struct TorsoPicture: View {
    let level: Int

    var body: some View {
        Canvas { context, size in
            let unit = size.width
            let share = Double(level) / 5
            let neck = 0.085 + 0.02 * share, shoulder = 0.31 + 0.03 * share, chest = 0.235 + 0.06 * share
            let waist = 0.165 + 0.155 * share, hip = 0.19 + 0.13 * share
            /// Half-body coordinates: x from the middle, y from the top.
            func point(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: (0.5 + x) * unit, y: y * unit) }
            func curve(_ path: inout Path, _ a: (Double, Double), _ b: (Double, Double), _ end: (Double, Double)) {
                path.addCurve(to: point(end.0, end.1), control1: point(a.0, a.1), control2: point(b.0, b.1))
            }
            func bothSides(_ path: Path) -> Path {
                var pair = path
                pair.addPath(path, transform: CGAffineTransform(a: -1, b: 0, c: 0, d: 1, tx: unit, ty: 0))
                return pair
            }

            var arm = Path()
            arm.move(to: point(shoulder - 0.03, 0.27))
            arm.addLine(to: point(shoulder + 0.05, 0.55))
            arm.addLine(to: point(shoulder + 0.10, 1.05))
            context.stroke(
                bothSides(arm), with: .color(Theme.surfaceSelected),
                style: StrokeStyle(lineWidth: (0.115 + 0.045 * share) * unit, lineCap: .round, lineJoin: .round)
            )

            var half = Path()
            half.move(to: point(0, 0))
            half.addLine(to: point(neck, 0))
            half.addLine(to: point(neck, 0.09))
            curve(&half, (neck + 0.04, 0.15), (shoulder - 0.04, 0.13), (shoulder, 0.22))
            curve(&half, (shoulder + 0.01, 0.30), (chest + 0.03, 0.33), (chest, 0.42))
            curve(&half, (chest - 0.01, 0.55), (waist, 0.60), (waist, 0.74))
            curve(&half, (waist, 0.85), (hip, 0.88), (hip, 1))
            half.addLine(to: point(0, 1))
            let torso = bothSides(half)
            context.stroke(torso, with: .color(Theme.surface), lineWidth: 0.03 * unit)
            context.fill(torso, with: .color(Theme.surfaceSelected))
            // Covers the seam between the two halves.
            context.fill(Path(CGRect(x: 0.49 * unit, y: 0, width: 0.02 * unit, height: unit)), with: .color(Theme.surfaceSelected))

            var lines = Path()
            let drop = 0.02 * share
            lines.move(to: point(0.03, 0.40 + drop))
            curve(&lines, (0.10, 0.44 + drop), (chest - 0.05, 0.43 + drop), (chest - 0.03, 0.33))
            if level <= 2 {
                lines.move(to: point(0.05, 0.17))
                lines.addLine(to: point(0.16, 0.165))
                lines.move(to: point(0, 0.30))
                lines.addLine(to: point(0, level < 2 ? 0.70 : 0.55))
            }
            for row in 0..<max(0, 3 - level) where level < 2 {
                let y = 0.50 + 0.075 * Double(row)
                lines.move(to: point(0.02, y))
                curve(&lines, (0.05, y + 0.015), (0.08, y + 0.015), (0.10, y - 0.01))
            }
            if level <= 1 {
                lines.move(to: point(waist - 0.02, 0.80))
                curve(&lines, (0.12, 0.88), (0.09, 0.92), (0.07, 0.98))
            } else if level == 3 {
                lines.move(to: point(waist - 0.02, 0.70))
                curve(&lines, (waist - 0.05, 0.78), (waist - 0.06, 0.82), (waist - 0.05, 0.88))
            } else if level >= 4 {
                let fold = 0.90 + 0.02 * Double(level - 4)
                lines.move(to: point(0, fold))
                curve(&lines, (0.12, fold + 0.01), (waist - 0.06, 0.88), (waist - 0.02, 0.78))
            }
            context.stroke(
                bothSides(lines), with: .color(Theme.textSecondary), style: StrokeStyle(lineWidth: 0.012 * unit, lineCap: .round)
            )
            let navel = CGRect(x: 0.488 * unit, y: 0.78 * unit, width: 0.024 * unit, height: 0.024 * unit)
            context.fill(Path(ellipseIn: navel), with: .color(Theme.textSecondary))
        }
    }
}
