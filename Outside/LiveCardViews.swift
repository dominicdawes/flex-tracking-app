import AppIntents
import FlexCore
import SwiftUI

/// The running workout on the Lock Screen. iOS runs the clocks, and draws this
/// once more with `isStale` when the timer has ended while FLEX was asleep.
struct LiveCardView: View {
    let card: LiveCard
    let isStale: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(card.isPaused ? "\(card.workout.title) · Paused" : card.workout.title).lineLimit(1)
                Spacer(minLength: 8)
                CardClock(clock: card.workout, width: 64).accessibilityLabel("Workout time")
            }
            .font(.flexFootnote)
            .foregroundStyle(Theme.textSecondary)
            HStack(alignment: .center, spacing: 12) {
                LiveCardText(card: card, isStale: isStale)
                Spacer(minLength: 0)
                LiveCardTimer(card: card, isStale: isStale).font(.custom("InstrumentSerif-Regular", fixedSize: 40))
            }
            LiveCardButtons(card: card, isStale: isStale)
        }
        .padding(14)
        .dynamicTypeSize(...DynamicTypeSize.large) // iOS cuts the card off at 160 points
    }
}

/// The exercise and its set, or the station of an interval.
struct LiveCardText: View {
    let card: LiveCard
    let isStale: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.flexHeadline).foregroundStyle(Theme.text)
            Text(detail).font(.flexSubheadline).foregroundStyle(Theme.textSecondary)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.8)
        .accessibilityElement(children: .combine)
    }

    private var title: String {
        if card.round != nil, let timer = card.timer { return isStale ? card.after ?? timer.title : timer.title }
        return card.next?.exercise ?? "All sets done"
    }

    private var detail: String {
        if let round = card.round { return isStale ? round : [round, card.after.map { "then \($0)" }].compactMap(\.self).joined(separator: " · ") }
        guard let next = card.next else { return "Open FLEX to finish" }
        return "\(next.place) · \([next.weight, next.amount].compactMap(\.self).joined(separator: " × "))"
    }
}

/// The countdown, in the color of its phase.
struct LiveCardTimer: View {
    let card: LiveCard
    let isStale: Bool
    var width: CGFloat = 104

    var body: some View {
        if let timer = card.timer {
            if isStale, timer.pausedAt == nil {
                Text(card.round == nil ? "Go" : "0:00")
                    .foregroundStyle(Theme.accentText)
                    .accessibilityLabel(card.round == nil ? "Rest is over" : "This interval is over")
            } else {
                CardClock(clock: timer, width: width)
                    .foregroundStyle(timer.isWork ? Theme.accentText : Theme.infoText)
                    .accessibilityLabel(timer.title)
            }
        }
    }
}

/// A clock that runs without FLEX. Its text takes all the room it can get, so it has a width.
struct CardClock: View {
    let clock: LiveCard.Clock
    let width: CGFloat

    var body: some View {
        Group {
            if let seconds = clock.pausedSeconds {
                Text(clockText(seconds))
            } else if let end = clock.end {
                Text(timerInterval: clock.start...max(clock.start, end), countsDown: true)
            } else {
                Text(timerInterval: clock.start...clock.stops, countsDown: false)
            }
        }
        .monospacedDigit()
        .multilineTextAlignment(.trailing)
        .lineLimit(1)
        .minimumScaleFactor(0.6)
        .frame(width: width, alignment: .trailing)
    }
}

struct LiveCardButtons: View {
    let card: LiveCard
    let isStale: Bool

    var body: some View {
        if card.canLog, let next = card.next {
            HStack(spacing: 8) {
                Button(intent: LogSetIntent(next.id)) { label("Log set", Theme.onAccent, Theme.accent) }
                if let rested = card.restSetId, !isStale {
                    Button(intent: SkipRestIntent(rested)) { label("Skip rest", Theme.text, Theme.surfaceSelected) }
                }
                if card.canSkipExercise {
                    Button(intent: NextExerciseIntent(next.id)) {
                        Image(systemName: "forward.end.fill")
                            .foregroundStyle(Theme.text)
                            .frame(width: 52, height: 40)
                            .background(Theme.surfaceSelected, in: .capsule)
                    }
                    .accessibilityLabel("Next exercise")
                }
            }
            .buttonStyle(.plain)
        } else {
            ProgressView(value: Double(card.done), total: Double(max(card.planned, 1)))
                .tint(Theme.accent)
                .accessibilityLabel("Sets done")
                .accessibilityValue("\(card.done) of \(card.planned)")
        }
    }

    private func label(_ text: String, _ color: Color, _ fill: Color) -> some View {
        Text(text)
            .font(.flexSubheadlineMedium)
            .foregroundStyle(color)
            .lineLimit(1)
            .frame(maxWidth: .infinity, minHeight: 40)
            .background(fill, in: .capsule)
    }
}
