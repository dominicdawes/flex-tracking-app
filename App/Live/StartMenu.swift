import FlexCore
import SwiftUI

/// What START offers: the next workout, another one, a progress picture and the
/// timers that belong to no workout (S63). It lies over the whole screen.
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
            Theme.background.opacity(0.95).ignoresSafeArea()
                .contentShape(.rect)
                .onTapGesture(perform: onClose)
                .accessibilityHidden(true)
            VStack(alignment: .trailing, spacing: 14) {
                let items = items
                ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                    row(item)
                        .opacity(isOpen ? 1 : 0)
                        .offset(y: isOpen || isCalm ? 0 : 28)
                        .animation(isCalm ? .easeOut(duration: 0.15) : .spring(duration: 0.32, bounce: 0.25).delay(0.03 * Double(items.count - 1 - index)), value: isOpen)
                }
                Button(action: onClose) {
                    Image(systemName: "xmark").font(.system(size: 24, weight: .medium)).foregroundStyle(Theme.text)
                        .frame(width: 64, height: 64)
                        .background(Theme.surfaceRaised, in: .circle)
                        .overlay { Circle().strokeBorder(Theme.border) }
                        .contentShape(.circle)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Close menu")
                .padding(.top, 6)
            }
            .dynamicTypeSize(...DynamicTypeSize.accessibility2)
            .padding(.horizontal, 16)
            .padding(.bottom, 4) // where START is
        }
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape, onClose)
        .onAppear { isOpen = true }
    }

    private func row(_ item: Item) -> some View {
        Button { onPick(item.id) } label: {
            HStack(spacing: 14) {
                VStack(alignment: .trailing, spacing: 0) {
                    if let detail = item.detail { Text(detail).font(.flexFootnote).foregroundStyle(Theme.textSecondary) }
                    Text(item.title).font(.flexHeadline).foregroundStyle(Theme.text)
                }
                .multilineTextAlignment(.trailing)
                Image(systemName: item.symbol)
                    .font(.system(size: 22, weight: .medium))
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
