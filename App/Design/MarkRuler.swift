import FlexCore
import SwiftUI

/// Marks that slide under a fixed needle, for the limit of a rest and the weight of a
/// set. It always stops on a mark, and only the user's own scrolling picks one. So a
/// value between two marks stays as it was typed.
struct MarkRuler: View {
    let marks: [Mark]
    /// Where the value stands, in marks.
    let place: Double
    /// Marks up to here are blue.
    var passed = -1
    /// Every mark that slides past the needle.
    let onPick: (Int) -> Void
    var onStop: () -> Void = {}
    @State private var position = ScrollPosition()
    @State private var isMoving = false

    /// A long mark has words above it.
    struct Mark: Equatable {
        var label: String?
    }

    static let gap: CGFloat = 14
    static let height: CGFloat = 72

    var body: some View {
        GeometryReader { space in
            ScrollView(.horizontal) {
                MarkDrawing(marks: marks, passed: passed).equatable()
                    // Padding, because iOS leaves content margins out when it places the first position.
                    .padding(.horizontal, max(0, (space.size.width - Self.gap) / 2))
            }
            .scrollIndicators(.hidden)
            .scrollPosition($position)
            .scrollTargetBehavior(StopOnMark(isOn: isMoving))
            .onScrollPhaseChange { _, phase in
                let wasMoving = isMoving
                isMoving = phase != .idle
                if wasMoving, !isMoving { onStop() }
            }
            .onScrollGeometryChange(for: Double.self) { scroll in
                // Standing on a mark differs from being near it, so that leaving a typed
                // value for the mark beside it counts too.
                let place = scroll.contentOffset.x / Self.gap, mark = place.rounded()
                return abs(place - mark) < 0.02 ? mark : mark + 0.25
            } action: { _, place in
                if isMoving { onPick(min(max(Int(place.rounded(.down)), 0), marks.count - 1)) }
            }
            .onChange(of: space.size.width, initial: true) { show() }
            .mask {
                LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.35), .init(color: .black, location: 0.65), .init(color: .clear, location: 1)],
                               startPoint: .leading, endPoint: .trailing)
            }
        }
        .frame(height: Self.height)
        .overlay(alignment: .bottom) {
            VStack(spacing: 6) {
                Capsule().fill(Theme.accentText).frame(width: 5, height: 34)
                Circle().fill(Theme.accentText).frame(width: 7, height: 7)
            }
            .offset(y: 13)
            .allowsHitTesting(false)
        }
        .padding(.bottom, 13)
        .dynamicTypeSize(...DynamicTypeSize.xLarge) // a large number above it shows the same
        .onChange(of: place) { if !isMoving { show() } }
        .onChange(of: marks) { show() }
    }

    private func show() { position.scrollTo(x: place * Self.gap) }
}

private struct StopOnMark: ScrollTargetBehavior {
    /// Off while the app places the ruler, because a typed value can be between two marks.
    let isOn: Bool

    func updateTarget(_ target: inout ScrollTarget, context: TargetContext) {
        guard isOn else { return }
        target.rect.origin.x = (target.rect.origin.x / MarkRuler.gap).rounded() * MarkRuler.gap
    }
}

/// One drawing for all marks, so that the clock and the number never redraw them one by one.
private struct MarkDrawing: View, Equatable {
    let marks: [MarkRuler.Mark]
    let passed: Int

    var body: some View {
        Canvas { context, size in
            for (index, mark) in marks.enumerated() {
                let x = (CGFloat(index) + 0.5) * MarkRuler.gap, height: CGFloat = mark.label == nil ? 26 : 42
                let line = Path(roundedRect: CGRect(x: x - 1, y: size.height - height, width: 2, height: height), cornerRadius: 1)
                context.fill(line, with: .color(index <= passed ? Theme.infoText : Theme.textSecondary.opacity(mark.label == nil ? 0.5 : 1)))
                if let label = mark.label {
                    context.draw(Text(label).font(.flexFootnote).foregroundStyle(Theme.textSecondary), at: CGPoint(x: x, y: 9))
                }
            }
        }
        .frame(width: CGFloat(marks.count) * MarkRuler.gap, height: MarkRuler.height)
    }
}
