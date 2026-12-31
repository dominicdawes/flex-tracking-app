import FlexCore
import SwiftUI

/// FLEX's dot flame. `lit` is how much of it burns, from the bottom.
struct FlameView: View {
    let lit: Double
    let color: Color
    /// Seconds, to make it flicker. Nil stands still.
    var time: Double?

    var body: some View {
        Canvas { context, size in
            let pitch = size.height / Double(DotFlame.rows)
            var burning = Path(), core = Path(), out = Path()
            for dot in DotFlame.dots {
                let isLit = Double(DotFlame.rows - dot.row) <= lit * Double(DotFlame.rows)
                var radius = pitch * (isLit ? dot.isCore ? 0.3 : 0.44 : 0.2), sway = 0.0
                if let time, isLit {
                    // The tips move and go out, the bottom hardly does.
                    let height = 1 - Double(dot.row) / Double(DotFlame.rows), column = Double(dot.column)
                    sway = pitch * pow(max(0, height - 0.5) * 2, 1.5) * sin(time * 5 + height * 5)
                    let gust = (sin(time * 9 + column * 1.7) + sin(time * 5.3 - column * 2.9)) / 2
                    radius *= 1 - 0.75 * max(0, gust) * (dot.isCore ? 0.4 : pow(height, 1.5))
                }
                let place = CGRect(x: (Double(dot.column) + 0.5) * pitch + sway - radius, y: (Double(dot.row) + 0.5) * pitch - radius, width: radius * 2, height: radius * 2)
                if !isLit { out.addEllipse(in: place) } else if dot.isCore { core.addEllipse(in: place) } else { burning.addEllipse(in: place) }
            }
            context.fill(out, with: .color(Theme.dotOff))
            context.fill(burning, with: .color(color))
            context.fill(core, with: .color(Theme.text))
        }
        .aspectRatio(CGFloat(DotFlame.columns) / CGFloat(DotFlame.rows), contentMode: .fit)
        .accessibilityHidden(true) // the words beside it say the same
    }
}

extension Streak {
    /// `streak` is already on `day`.
    func color(on day: LocalDay) -> Color { mood(on: day) == .danger ? Theme.warningText : Theme.accentText }
}

/// The small widget: the flame goes out and turns amber when every day that is
/// left is needed (S16).
struct StreakWidgetView: View {
    let streak: Streak
    let today: LocalDay

    var body: some View {
        let isInDanger = streak.mood(on: today) == .danger
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top, spacing: 8) {
                VStack(alignment: .leading, spacing: 0) {
                    Text("\(streak.weeks)").font(.custom("InstrumentSerif-Regular", fixedSize: 52)).foregroundStyle(Theme.text).minimumScaleFactor(0.6)
                    Text(streak.weeks == 1 ? "week" : "weeks").font(.custom("InstrumentSans-Regular", fixedSize: 13)).foregroundStyle(Theme.textSecondary)
                }
                Spacer(minLength: 0)
                FlameView(lit: DotFlame.lit(streak, on: today), color: streak.color(on: today)).frame(height: 62)
            }
            Spacer(minLength: 4)
            HStack(spacing: 4) {
                if isInDanger { Image(systemName: streak.freezes > 0 ? "snowflake" : "exclamationmark.triangle.fill").font(.system(size: 11)) }
                Text(streak.title(on: today)).font(.custom("InstrumentSans-Medium", fixedSize: 13))
            }
            .foregroundStyle(isInDanger ? streak.freezes > 0 ? Theme.infoText : Theme.warningText : Theme.text)
            Text(streak.detail(on: today)).font(.custom("InstrumentSans-Regular", fixedSize: 12)).foregroundStyle(Theme.textSecondary)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Streak, \(streak.weeks) \(streak.weeks == 1 ? "week" : "weeks")")
        .accessibilityValue("\(streak.title(on: today)). \(streak.detail(on: today))")
    }
}
