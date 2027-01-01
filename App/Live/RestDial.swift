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

/// The ruler with every limit, from 5 seconds to 15 minutes.
private struct DialRuler: View {
    @Binding var limit: Int
    let passed: Int
    private static let marks = (1...RestTimer.longest / RestTimer.step).map {
        MarkRuler.Mark(label: $0 % 6 == 0 ? clockText($0 * RestTimer.step) : nil) // every 30 seconds
    }

    var body: some View {
        MarkRuler(marks: Self.marks, place: Double(limit / RestTimer.step - 1), passed: passed - 1) { limit = ($0 + 1) * RestTimer.step }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Rest limit")
            .accessibilityValue(durationText(limit))
            .accessibilityAdjustableAction { direction in
                let step = direction == .increment ? RestTimer.step : -RestTimer.step
                limit = min(max(limit + step, RestTimer.step), RestTimer.longest)
            }
    }
}
