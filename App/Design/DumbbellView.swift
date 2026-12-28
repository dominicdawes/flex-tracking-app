import FlexCore
import SwiftUI

/// A dot-art dumbbell that turns slowly while it is on screen (S55). It stands
/// still with Reduce Motion on.
struct DumbbellView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isVisible = true
    @State private var start = Date()

    /// UI tests wait for the screen to be still, so demo data moves once a second.
    private var step: Double { LaunchOptions.current.usesDemoData ? 1 : 1 / 30 }

    var body: some View {
        TimelineView(.animation(minimumInterval: step, paused: reduceMotion || !isVisible)) { context in
            DumbbellDots(turn: reduceMotion ? 0.6 : 0.6 + context.date.timeIntervalSince(start) * 0.45)
        }
        .aspectRatio(1.2, contentMode: .fit)
        .onScrollVisibilityChange(threshold: 0.05) { isVisible = $0 }
        .accessibilityHidden(true)
    }
}

private struct DumbbellDots: View {
    let turn: Double

    var body: some View {
        Canvas { context, size in
            let scale = size.width / 1.2
            // Five shades, so 600 dots take five fills.
            var shades = [Path](repeating: Path(), count: 5)
            for dot in DotDumbbell.dots(turn: turn) {
                let radius = (0.0035 + 0.0065 * dot.light) * scale
                shades[min(4, Int(dot.light * 5))].addEllipse(in: CGRect(
                    x: size.width / 2 + dot.x * scale - radius, y: size.height / 2 + dot.y * scale - radius, width: radius * 2, height: radius * 2
                ))
            }
            for (index, path) in shades.enumerated() {
                context.fill(path, with: .color(Theme.muscleUnused.mix(with: Theme.text, by: Double(index) / 4)))
            }
        }
    }
}
