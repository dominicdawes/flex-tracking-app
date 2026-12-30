import SwiftUI

/// A title on one line. One that is too long fades out on the right, slides past
/// slowly twice, and then rests. It never starts again by itself. With Reduce
/// Motion it uses two lines instead.
struct SlidingTitle: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let text: String
    /// How many lines it may take with Reduce Motion, where it cannot slide.
    let stillLines: Int
    @State private var room: CGFloat = 0
    @State private var width: CGFloat = 0
    @State private var offset: CGFloat = 0
    @State private var isMoving = false

    private static let gap: CGFloat = 32
    private static let passes = 2
    /// Points a second.
    private static let speed: CGFloat = 32

    init(_ text: String, stillLines: Int = 2) { (self.text, self.stillLines) = (text, stillLines) }

    private var isTooLong: Bool { width > room + 1 && room > 0 }

    var body: some View {
        if reduceMotion {
            Text(text).lineLimit(stillLines).minimumScaleFactor(0.8)
        } else {
            // The hidden text gives the size: its own, or all the room there is.
            Text(text).lineLimit(1).hidden()
                .frame(maxWidth: isTooLong ? .infinity : nil)
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { room = $0 }
                .overlay(alignment: .leading) {
                    HStack(spacing: Self.gap) {
                        Text(text).fixedSize().onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
                        // Follows the first one in, so that it ends where it began.
                        if isTooLong { Text(text).fixedSize() }
                    }
                    .offset(x: offset)
                }
                .mask {
                    HStack(spacing: 0) {
                        LinearGradient(colors: [isMoving ? .clear : .black, .black], startPoint: .leading, endPoint: .trailing).frame(width: 12)
                        Color.black
                        LinearGradient(colors: [.black, isTooLong ? .clear : .black], startPoint: .leading, endPoint: .trailing).frame(width: 24)
                    }
                    .padding(.vertical, -8) // tall letters may reach out of the line
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(text)
                .accessibilityAddTraits(.isStaticText)
                .task(id: isTooLong ? text : nil) { await slide() }
        }
    }

    private func slide() async {
        rest()
        guard isTooLong else { return }
        for _ in 0..<Self.passes {
            do {
                try await Task.sleep(for: .seconds(1.5))
                let way = width + Self.gap, seconds = way / Self.speed
                isMoving = true
                withAnimation(.linear(duration: seconds)) { offset = -way }
                try await Task.sleep(for: .seconds(seconds))
            } catch { return } // another title, or the page closed
            rest()
        }
    }

    private func rest() {
        var still = Transaction()
        still.disablesAnimations = true
        withTransaction(still) { (offset, isMoving) = (0, false) }
    }
}
