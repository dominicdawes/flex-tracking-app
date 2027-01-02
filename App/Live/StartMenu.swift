import FlexCore
import SwiftUI

/// What START offers: the next workout, another one, a progress picture and the
/// timers that belong to no workout (S63). It lies over the whole screen. Its buttons start as a
/// pile on START and fan out upwards, and go back into it.
struct StartMenu: View {
    enum Choice: Hashable { case resume, next(UUID), choose, create, picture, tool(QuickTimer.Tool) }

    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var isCalm
    @State private var isOpen = false
    let onPick: (Choice) -> Void
    let onClose: () -> Void

    private struct Item: Identifiable {
        let id: Choice
        let title: String
        var detail: String?
        let symbol: String
        var isMain = false
    }

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            Theme.background.opacity(isOpen ? 0.95 : 0).ignoresSafeArea()
                .contentShape(.rect)
                .onTapGesture(perform: close)
                .accessibilityHidden(true)
            VStack(alignment: .trailing, spacing: 14) {
                let isPiled = !isOpen && !isCalm
                ForEach(items) { item in
                    row(item)
                        .opacity(isOpen ? 1 : 0)
                        .visualEffect { row, place in
                            // From its own place down to the middle of the close button, which lies on START.
                            row.offset(y: isPiled ? (place.bounds(of: .named("menu"))?.maxY ?? 0) - 32 - place.size.height / 2 : 0)
                        }
                }
                Button(action: close) {
                    Image(systemName: "xmark").font(.system(size: 24, weight: .medium)).foregroundStyle(Theme.text)
                        .scaleEffect(isPiled ? 0.3 : 1)
                        .frame(width: 64, height: 64)
                        .background(Theme.surfaceRaised, in: .circle)
                        .overlay { Circle().strokeBorder(Theme.border) }
                        .contentShape(.circle)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Close menu")
                .opacity(isOpen ? 1 : 0)
                .padding(.top, 6)
            }
            .coordinateSpace(.named("menu"))
            .dynamicTypeSize(...DynamicTypeSize.accessibility2)
            .padding(.horizontal, 16)
            .padding(.bottom, 4) // where START is
        }
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape, close)
        .allowsHitTesting(isOpen)
        .onAppear { withAnimation(move) { isOpen = true } }
    }

    private var move: Animation { isCalm ? .easeOut(duration: 0.15) : .smooth(duration: 0.4) }

    private func close() {
        withAnimation(isCalm ? move : .smooth(duration: 0.28)) { isOpen = false } completion: { onClose() }
    }

    private func row(_ item: Item) -> some View {
        Button { onPick(item.id) } label: {
            HStack(spacing: 14) {
                VStack(alignment: .trailing, spacing: 0) {
                    if let detail = item.detail { Text(detail).font(.flexFootnote).foregroundStyle(Theme.textSecondary) }
                    Text(item.title).font(.flexHeadline).foregroundStyle(Theme.text)
                }
                .multilineTextAlignment(.trailing)
                FlexIcon(symbol: item.symbol, size: 32, mark: item.isMain ? nil : Theme.accentText)
                    .foregroundStyle(item.isMain ? Theme.onAccent : Theme.text)
                    .frame(width: 56, height: 56)
                    .background(item.isMain ? Theme.accent : Theme.surfaceRaised, in: .circle)
                    .overlay { if !item.isMain { Circle().strokeBorder(Theme.border) } }
                    .padding(.trailing, 4) // its middle over the middle of START
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(item.title)
        .accessibilityHint(item.detail ?? "")
    }

    /// The main one is nearest to the thumb.
    private var items: [Item] {
        var items: [Item] = []
        if let live = model.running {
            items = [Item(id: .resume, title: "Continue \(live.session.name)", detail: "In progress", symbol: "play.fill", isMain: true)]
        } else {
            let next = model.routineToday.flatMap { model.next(of: $0) }.flatMap { model.workout($0) }
            if let next { items.append(Item(id: .next(next.id), title: "Start \(next.name)", detail: "Next workout", symbol: "play.fill", isMain: true)) }
            if model.workouts.isEmpty {
                items.append(Item(id: .create, title: "New workout", symbol: "plus", isMain: true))
            } else {
                items.append(Item(id: .choose, title: next == nil ? "Choose a workout" : "Choose another workout", symbol: "dumbbell.fill", isMain: next == nil))
            }
        }
        items.append(Item(id: .picture, title: "Progress picture", symbol: "camera.fill"))
        // One clock at a time.
        if model.running == nil { items += QuickTimer.Tool.allCases.map { Item(id: .tool($0), title: $0.title, symbol: $0.symbol) } }
        return items.reversed()
    }
}
