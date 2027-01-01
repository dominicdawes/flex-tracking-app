import SwiftUI

/// Hangs below a header. What scrolls under it blurs and melts into the background,
/// instead of being cut off in a line. Only once something has scrolled, so that the
/// first row stays sharp. The system's own soft edge does not blur here on iOS 27.
struct SoftEdge: View {
    @Environment(\.accessibilityReduceTransparency) private var isSolid
    let isOn: Bool
    /// Where the cards of the list begin. Outside them there is nothing to blur, and the
    /// material would show as a gray band.
    static let margin: CGFloat = 16
    private static let height: CGFloat = 52

    var body: some View {
        ZStack {
            if !isSolid {
                Rectangle().fill(.ultraThinMaterial).mask { fade(.black, from: 0.55) }.padding(.horizontal, Self.margin)
            }
            fade(Theme.background, from: 0.25)
        }
        .frame(height: Self.height)
        .opacity(isOn ? 1 : 0)
        .animation(.easeOut(duration: 0.2), value: isOn)
        .offset(y: Self.height)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// Full until `start`. Eased at both ends, because a straight gradient shows where it
    /// starts and stops.
    private func fade(_ color: Color, from start: Double) -> some View {
        LinearGradient(
            stops: (0...8).map { step in
                let way = Double(step) / 8, eased = way * way * (3 - 2 * way)
                return .init(color: color.opacity(1 - eased), location: start + way * (1 - start))
            },
            startPoint: .top, endPoint: .bottom
        )
    }
}
