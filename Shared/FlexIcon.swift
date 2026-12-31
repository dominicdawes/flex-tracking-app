import SwiftUI

/// FLEX's own icon for a kind of training, or Apple's symbol where FLEX has none.
/// The color is the current foreground style. `mark` colors the dot, or the
/// handle of the dumbbell. Leave it out where lime already means something else.
struct FlexIcon: View {
    let symbol: String
    let size: CGFloat
    var mark: Color?
    /// Grows with the text size.
    var scales = false
    @ScaledMetric(relativeTo: .body) private var scale: CGFloat = 1

    /// Apple's symbols that FLEX draws itself, with `scripts/icons/icons.py`.
    private static let drawn = [
        "dumbbell.fill": "weights", "figure.mixed.cardio": "hybrid", "sportscourt.fill": "sport", "figure.flexibility": "stretch",
        "figure.pilates": "pilates", "figure.mind.and.body": "recovery", "figure.yoga": "recovery", "bolt.fill": "hiit", "figure.run": "run",
        "arrow.triangle.2.circlepath": "circuit", "figure.rower": "row", "figure.indoor.cycle": "bike",
    ]

    var body: some View {
        let side = size * (scales ? min(scale, 2) : 1)
        Group {
            if let name = Self.drawn[symbol] {
                ZStack {
                    Image("icon-\(name)").resizable().interpolation(.high)
                    if let mark { part(name).foregroundStyle(mark) } else { part(name) }
                }
            } else {
                Image(systemName: symbol).font(.system(size: side * 0.72, weight: .semibold))
            }
        }
        .frame(width: side, height: side)
        .accessibilityHidden(true)
    }

    private func part(_ name: String) -> some View { Image("icon-\(name)-mark").resizable().interpolation(.high) }
}
