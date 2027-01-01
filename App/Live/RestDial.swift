import FlexCore
import SwiftUI

/// Sets or changes the limit of the running rest on a ruler, to 5 seconds (M12). A
/// rest that counts up gets one here on the fly.
struct RestDial: View {
    @Environment(\.dismiss) private var dismiss
    let rest: RestTimer
    /// "Set 2 of 4", "185 lb", "8 reps"
    let next: LiveCard.NextSet?
    let onSave: (Int?) -> Void
    @State private var limit: Int

    init(rest: RestTimer, next: LiveCard.NextSet?, onSave: @escaping (Int?) -> Void) {
        self.rest = rest
        self.next = next
        self.onSave = onSave
        _limit = State(initialValue: rest.suggestedLimit(at: .now))
    }

    var body: some View {
        ViewThatFits(in: .vertical) {
            content
            ScrollView { content }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(ScreenBackground())
        .sensoryFeedback(.selection, trigger: limit)
        .flexStyle()
        .presentationDetents([.height(480), .large])
        .presentationDragIndicator(.visible)
    }

    private var content: some View {
        VStack(spacing: 0) {
            ZStack {
                Text("Rest limit").font(.flexSubheadlineMedium).foregroundStyle(Theme.textSecondary).accessibilityAddTraits(.isHeader)
                Button("Cancel") { dismiss() }.buttonStyle(TextButtonStyle()).frame(maxWidth: .infinity, alignment: .leading).padding(.leading, 20)
            }
            .dynamicTypeSize(...DynamicTypeSize.xxLarge) // side by side, like a navigation bar
            SteadyNumber(text: clockText(limit)).accessibilityHidden(true) // the ruler says it
            // The clock redraws these alone, never the ruler's ticks one by one.
            TimelineView(.periodic(from: rest.start, by: 1)) { context in
                let rested = Int(rest.elapsed(at: context.date) + 0.05), isPast = limit <= rested
                VStack(spacing: 0) {
                    Text("\(clockText(rested)) so far").font(.flexSubheadline).monospacedDigit().foregroundStyle(Theme.infoText)
                    DialRuler(limit: $limit, passed: rested / RestTimer.step).padding(.vertical, 20)
                    Button(isPast ? "End rest" : "Set limit") { save(limit) }.buttonStyle(PrimaryButtonStyle())
                }
            }
            .padding(.horizontal, 20)
            Text(rest.isBreak == true ? "For this break today." : "For every set of this block today.")
                .font(.flexFootnote).foregroundStyle(Theme.textSecondary).padding(.top, 10)
            if rest.seconds != nil {
                Button("No limit, count up") { save(nil) }.buttonStyle(TextButtonStyle())
            }
            if let next { upNext(next).padding(.top, 14) }
        }
        .multilineTextAlignment(.center)
        .padding(.top, 16)
        .padding(.bottom, 16)
        .frame(maxWidth: .infinity)
    }

    private func upNext(_ next: LiveCard.NextSet) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Up next").font(.flexFootnote).foregroundStyle(Theme.textSecondary)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) {
                    Text(next.exercise).lineLimit(1)
                    Spacer(minLength: 0)
                    amount(next)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(next.exercise)
                    amount(next)
                }
            }
            .font(.flexHeadline)
        }
        .multilineTextAlignment(.leading)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(Theme.surface, in: .rect(cornerRadius: 20))
        .padding(.horizontal, 20)
        .accessibilityElement(children: .combine)
    }

    private func amount(_ next: LiveCard.NextSet) -> some View {
        Text([next.weight, next.amount].compactMap(\.self).joined(separator: ", ")).foregroundStyle(Theme.textSecondary)
    }

    private func save(_ seconds: Int?) {
        onSave(seconds)
        dismiss()
    }
}

/// Ticks that slide under a fixed needle. Those already rested are blue.
private struct DialRuler: View {
    @Binding var limit: Int
    let passed: Int
    @State private var position = ScrollPosition(edge: .leading)
    /// False until the ruler stands at the limit it opened with.
    @State private var isSet = false
    fileprivate static let gap: CGFloat = 14
    private static let count = RestTimer.longest / RestTimer.step

    var body: some View {
        GeometryReader { place in
            ScrollView(.horizontal) {
                // The first tick and the last one reach the needle too.
                DialTicks(count: Self.count, passed: passed).padding(.horizontal, max(0, (place.size.width - Self.gap) / 2))
            }
            .scrollIndicators(.hidden)
            .scrollPosition($position)
            .scrollTargetBehavior(TickBehavior())
            .onScrollGeometryChange(for: Int.self) { Int(($0.contentOffset.x / Self.gap).rounded()) + 1 } action: { _, tick in
                if isSet { limit = min(max(tick, 1), Self.count) * RestTimer.step }
            }
            .onChange(of: place.size.width, initial: true) { _, width in
                guard width > 0 else { return }
                isSet = false
                stand(at: limit)
                Task { isSet = true }
            }
            .mask {
                LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.35), .init(color: .black, location: 0.65), .init(color: .clear, location: 1)],
                               startPoint: .leading, endPoint: .trailing)
            }
        }
        .frame(height: 72)
        .overlay(alignment: .bottom) {
            VStack(spacing: 6) {
                Capsule().fill(Theme.accentText).frame(width: 5, height: 34)
                Circle().fill(Theme.accentText).frame(width: 7, height: 7)
            }
            .offset(y: 13)
            .allowsHitTesting(false)
        }
        .padding(.bottom, 13)
        .dynamicTypeSize(...DynamicTypeSize.xLarge) // the large number above shows the same
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Rest limit")
        .accessibilityValue(durationText(limit))
        .accessibilityAdjustableAction { direction in
            let step = direction == .increment ? RestTimer.step : -RestTimer.step
            limit = min(max(limit + step, RestTimer.step), RestTimer.longest)
            stand(at: limit)
        }
    }

    private func stand(at limit: Int) {
        position.scrollTo(x: CGFloat(limit / RestTimer.step - 1) * Self.gap)
    }
}

/// Always stops on a tick.
private struct TickBehavior: ScrollTargetBehavior {
    func updateTarget(_ target: inout ScrollTarget, context: TargetContext) {
        target.rect.origin.x = (target.rect.origin.x / DialRuler.gap).rounded() * DialRuler.gap
    }
}

/// One drawing for all ticks, drawn again only every 5 seconds.
private struct DialTicks: View, Equatable {
    let count: Int
    let passed: Int

    var body: some View {
        Canvas { context, size in
            for tick in 1...count {
                let isLong = tick % 6 == 0 // every 30 seconds
                let x = (CGFloat(tick) - 0.5) * DialRuler.gap, height: CGFloat = isLong ? 42 : 26
                let isPast = tick <= passed
                let line = Path(roundedRect: CGRect(x: x - 1, y: size.height - height, width: 2, height: height), cornerRadius: 1)
                context.fill(line, with: .color(isPast ? Theme.infoText : Theme.textSecondary.opacity(isLong ? 1 : 0.5)))
                if isLong {
                    context.draw(Text(clockText(tick * RestTimer.step)).font(.flexFootnote).foregroundStyle(Theme.textSecondary), at: CGPoint(x: x, y: 9))
                }
            }
        }
        .frame(width: CGFloat(count) * DialRuler.gap, height: 72)
    }
}
