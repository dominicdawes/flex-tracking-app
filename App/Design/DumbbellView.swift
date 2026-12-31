import FlexCore
import SwiftUI

/// Two dot-art dumbbells that turn slowly while they are on screen (S55). They
/// stand still with Reduce Motion on.
struct DumbbellView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isVisible = true
    @State private var start = Date()

    /// UI tests wait for the screen to be still, so demo data moves once a second.
    private var step: Double { LaunchOptions.current.usesDemoData ? 1 : 1 / 30 }

    var body: some View {
        TimelineView(.animation(minimumInterval: step, paused: reduceMotion || !isVisible)) { context in
            DumbbellDots(turn: DotDumbbell.rest + (reduceMotion ? 0 : context.date.timeIntervalSince(start) * 0.3))
        }
        .aspectRatio(DotDumbbell.width / DotDumbbell.height, contentMode: .fit)
        .onScrollVisibilityChange(threshold: 0.05) { isVisible = $0 }
        .accessibilityHidden(true)
    }
}

private struct DumbbellDots: View {
    let turn: Double

    var body: some View {
        Canvas { context, size in
            let scale = size.width / DotDumbbell.width
            // Eight shades, so 2,600 dots take eight fills.
            var shades = [Path](repeating: Path(), count: 8)
            for dot in DotDumbbell.dots(turn: turn) {
                let radius = DotDumbbell.spacing * (0.24 + 0.2 * dot.light) * scale
                shades[min(7, Int(dot.light * 8))].addEllipse(in: CGRect(
                    x: size.width / 2 + dot.x * scale - radius, y: size.height / 2 + dot.y * scale - radius, width: radius * 2, height: radius * 2
                ))
            }
            for (index, path) in shades.enumerated() {
                context.fill(path, with: .color(Theme.dotOff.mix(with: Theme.text, by: Double(index) / 7)))
            }
        }
    }
}
