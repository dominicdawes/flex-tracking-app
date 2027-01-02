import SwiftUI

/// Opens and closes like an accordion. Its height follows the animation on every frame,
/// so a list moves the rows below along with it. A plain `if` in a list row makes them jump.
/// What is inside exists only while some of it shows.
struct Fold<Content: View>: View {
    static var time: Double { 0.3 }

    let isOpen: Bool
    @ViewBuilder let content: Content
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var progress: Double
    @State private var isMounted: Bool

    init(isOpen: Bool, @ViewBuilder content: () -> Content) {
        self.isOpen = isOpen
        self.content = content()
        _progress = State(initialValue: isOpen ? 1 : 0)
        _isMounted = State(initialValue: isOpen)
    }

    var body: some View {
        Group {
            if isOpen || isMounted {
                FoldLayout(progress: progress) { content }
                    .opacity(progress)
                    .clipped()
                    .allowsHitTesting(isOpen)
                    .accessibilityHidden(!isOpen)
            }
        }
        .onChange(of: isOpen) { _, opens in
            isMounted = true
            withAnimation(reduceMotion ? nil : .easeIn(duration: Self.time)) {
                progress = opens ? 1 : 0
            } completion: {
                if progress == 0 { isMounted = false } // not when it was opened again meanwhile
            }
        }
    }
}

/// Lays its content out at full size, and takes up only part of that height.
private struct FoldLayout: Layout {
    var progress: Double
    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let full = subviews.first?.sizeThatFits(ProposedViewSize(width: proposal.width, height: nil)) ?? .zero
        return CGSize(width: full.width, height: full.height * max(0, progress))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: bounds.origin, proposal: ProposedViewSize(width: bounds.width, height: nil))
    }
}
