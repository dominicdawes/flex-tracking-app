import AppIntents
import FlexCore
import SwiftUI

/// The running workout on the Lock Screen. iOS runs the clocks, and draws this
/// once more with `isStale` when the timer has ended while FLEX was asleep.
struct LiveCardView: View {
    let card: LiveCard
    let isStale: Bool

    var body: some View {
        let turns = card.turns(isStale: isStale)
        VStack(alignment: .leading, spacing: turns ? 12 : 6) {
            // The ruler needs this row's height, so the logo shares a line with the set and the clock.
            if !turns { HStack(spacing: 6) {
                FlexLogo(size: 16)
                Text(card.isPaused ? "\(card.workout.title) · Paused" : card.workout.title).lineLimit(1)
                Spacer(minLength: 8)
                CardClock(clock: card.workout, width: 64).accessibilityLabel("Workout time")
            }
            .font(.flexCaption)
            .foregroundStyle(Theme.textSecondary) }
            HStack(alignment: .center, spacing: 12) {
                LiveCardText(card: card, isStale: isStale, top: turns ? .set : .none)
                Spacer(minLength: 0)
                LiveCardSide(card: card, isStale: isStale)
            }
            .frame(minHeight: 36)
            LiveCardControls(card: card, isStale: isStale, spacing: turns ? 10 : 6)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .dynamicTypeSize(...DynamicTypeSize.large) // iOS cuts the card off at 160 points
    }
}

extension LiveCard {
    /// A rest that still runs or is paused, and not one that ended while FLEX slept.
    func rests(isStale: Bool) -> Bool { restSetId != nil && timer != nil && !(isStale && timer?.pausedAt == nil) }

    /// The weight ruler is on the card, so the line under the name need not repeat the weight and reps.
    func turns(isStale: Bool) -> Bool { !rests(isStale: isStale) && canLog && next?.dial != nil }
}

/// On the right of the name: what matters most now.
struct LiveCardSide: View {
    let card: LiveCard
    let isStale: Bool

    var body: some View {
        if card.rests(isStale: isStale), card.canLog, let next = card.next {
            // Some people start the next set early.
            Button(intent: LogSetIntent(next.id)) {
                Image(systemName: "checkmark")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(Theme.onAccent)
                    .frame(width: 48, height: 36)
                    .background(Theme.accent, in: .capsule)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Log set")
        } else if card.round == nil, !isStale, card.timer == nil, let dial = card.next?.dial {
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(dial.weight)
                    .font(.custom("InstrumentSerif-Regular", fixedSize: 38))
                    .foregroundStyle(Theme.text)
                    .contentTransition(.numericText())
                Text(dial.unit.rawValue).font(.flexFootnote).foregroundStyle(Theme.textSecondary)
            }
            .fixedSize()
            .frame(height: 36) // a serif's tall line would push the buttons out of the Dynamic Island
            .accessibilityHidden(true) // the line under the name says it
        } else {
            LiveCardTimer(card: card, isStale: isStale).font(.custom("InstrumentSerif-Regular", fixedSize: 38))
        }
    }
}

/// The rest, or the weight, the reps and the buttons of the next set. At most two rows, in the card and in the Dynamic Island.
struct LiveCardControls: View {
    let card: LiveCard
    let isStale: Bool
    var spacing: CGFloat = 6

    var body: some View {
        VStack(spacing: spacing) {
            if card.rests(isStale: isStale), let timer = card.timer, let id = card.restSetId {
                HStack(spacing: 6) {
                    RestFill(timer: timer)
                    if timer.end != nil {
                        Button(intent: AddRestIntent(id, seconds: -15)) { label("−15").frame(width: 48) }.accessibilityLabel("15 seconds less")
                        Button(intent: AddRestIntent(id, seconds: 15)) { label("+15").frame(width: 48) }.accessibilityLabel("15 seconds more")
                    }
                    Button(intent: SkipRestIntent(id)) { label("Skip").frame(width: 58) }.accessibilityLabel("Skip rest")
                }
                .buttonStyle(.plain)
            } else {
                if card.canLog, let next = card.next, let dial = next.dial { CardRuler(dial: dial, setId: next.id) }
                LiveCardButtons(card: card)
            }
        }
    }

    private func label(_ text: String) -> some View {
        Text(text)
            .font(.flexSubheadlineMedium)
            .monospacedDigit()
            .foregroundStyle(Theme.text)
            .frame(maxWidth: .infinity, minHeight: 38)
            .background(Theme.surfaceSelected, in: .rect(cornerRadius: 12))
    }
}

/// The time left over the whole rest. iOS empties it, also while FLEX sleeps.
private struct RestFill: View {
    let timer: LiveCard.Clock

    var body: some View {
        ZStack(alignment: .trailing) {
            Theme.surfaceSelected
            if let end = timer.end {
                Group {
                    if let left = timer.pausedSeconds {
                        ProgressView(value: min(1, Double(left) / max(1, end.timeIntervalSince(timer.start))))
                    } else {
                        ProgressView(timerInterval: timer.start...max(timer.start, end), countsDown: true) { EmptyView() } currentValueLabel: { EmptyView() }
                    }
                }
                .progressViewStyle(.linear)
                .tint(Theme.infoText.opacity(0.45))
                .scaleEffect(x: 1, y: 16) // the system's bar is the only one that iOS keeps moving
                .accessibilityHidden(true)
            }
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                CardClock(clock: timer, width: 42).font(.flexHeadline).foregroundStyle(Theme.text)
                if let end = timer.end {
                    Text("/ \(clockText(Int(end.timeIntervalSince(timer.start).rounded())))").font(.flexCaption).monospacedDigit().foregroundStyle(Theme.text.opacity(0.8))
                } else {
                    Text("rest").font(.flexCaption).foregroundStyle(Theme.textSecondary)
                }
            }
            .padding(.trailing, 10)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 38)
        .clipShape(.rect(cornerRadius: 12))
        .accessibilityElement(children: .combine)
        .accessibilityLabel(timer.pausedAt == nil ? "Rest" : "Rest, paused")
    }
}

/// The weight ruler of the app. A tap left or right of the needle moves it there,
/// because iOS allows no dragging in a Live Activity. − and + move it by one mark.
private struct CardRuler: View {
    let dial: WeightWindow
    let setId: UUID
    private static let gap: CGFloat = 11
    /// Each part that takes a tap is as wide as 4 marks: 44 points.
    private static let zones = [-8, -4, 4, 8]

    var body: some View {
        HStack(spacing: 6) {
            step("minus", -1)
            ZStack {
                ForEach(dial.marks) { mark in
                    VStack(spacing: 2) {
                        if let label = mark.label { Text(label).font(.custom("InstrumentSans-Regular", fixedSize: 10)).fixedSize() }
                        Capsule().frame(width: 2, height: mark.label == nil ? 13 : 20).opacity(mark.label == nil ? 0.5 : 1)
                    }
                    .foregroundStyle(Theme.textSecondary)
                    .frame(width: 2, height: 36, alignment: .bottom)
                    .offset(x: (Double(mark.id) - dial.place) * Self.gap)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 36, maxHeight: 36)
            .mask {
                LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.25), .init(color: .black, location: 0.75), .init(color: .clear, location: 1)],
                               startPoint: .leading, endPoint: .trailing)
            }
            .overlay(alignment: .bottom) { Capsule().fill(Theme.accentText).frame(width: 4, height: 24) }
            .overlay {
                HStack(spacing: 0) {
                    zone(Self.zones[0])
                    zone(Self.zones[1])
                    Color.clear.frame(width: 4 * Self.gap)
                    zone(Self.zones[2])
                    zone(Self.zones[3])
                }
            }
            step("plus", 1)
        }
        .buttonStyle(.plain)
    }

    private func zone(_ steps: Int) -> some View {
        Button(intent: TurnWeightIntent(setId, by: steps)) { Color.white.opacity(0.001).frame(width: 4 * Self.gap, height: 36) }
            .accessibilityLabel("Weight \(abs(steps)) steps \(steps < 0 ? "down" : "up")")
    }

    private func step(_ symbol: String, _ steps: Int) -> some View {
        Button(intent: TurnWeightIntent(setId, by: steps)) {
            Image(systemName: symbol)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(Theme.text)
                .frame(width: 44, height: 36)
                .background(Theme.surfaceSelected, in: .capsule)
        }
        .accessibilityLabel(steps < 0 ? "Less weight" : "More weight")
    }
}

/// FLEX's own dumbbell, small enough for a Live Activity. iOS leaves out pictures that are larger than their place.
struct FlexLogo: View {
    let size: CGFloat

    var body: some View {
        Image("icon-flex-small").resizable().interpolation(.high)
            .frame(width: size, height: size)
            .foregroundStyle(Theme.text)
            .accessibilityHidden(true)
    }
}

/// The exercise and its set, or the station of an interval.
struct LiveCardText: View {
    /// The line with the logo above the name.
    enum Top {
        case none
        /// The set and the workout's clock. There is no line below the name then.
        case set
        /// For the Dynamic Island, which has less room beside the camera.
        case island
    }

    let card: LiveCard
    let isStale: Bool
    var top = Top.none

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            let turns = card.turns(isStale: isStale)
            if top != .none { HStack(spacing: 5) {
                FlexLogo(size: 16)
                Text(place ?? card.workout.title)
                if top == .set {
                    Image(systemName: card.isPaused ? "pause.fill" : "stopwatch").font(.system(size: 11, weight: .medium)).padding(.leading, 5)
                    CardClock(clock: card.workout, width: 64, alignment: .leading)
                }
            }
            .font(.flexSubheadline)
            .foregroundStyle(Theme.textSecondary) }
            Text(title).font(.flexHeadline).foregroundStyle(Theme.text)
            if !turns { Text(top == .island && place != nil ? amount : detail).font(.flexSubheadline).foregroundStyle(Theme.textSecondary) }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.8)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(title), \(detail)\(top == .set && card.isPaused ? ", workout paused" : "")")
        .accessibilityAddTraits(.isStaticText)
    }

    private var title: String {
        if card.round != nil, let timer = card.timer { return isStale ? card.after ?? timer.title : timer.title }
        return card.next?.exercise ?? "All sets done"
    }

    private var detail: String {
        if let round = card.round { return isStale ? round : [round, card.after.map { "then \($0)" }].compactMap(\.self).joined(separator: " · ") }
        guard let next = card.next else { return "Open FLEX to finish" }
        return "\(next.place) · \(amount)"
    }

    /// "Set 2 of 3", or nothing in an interval.
    private var place: String? { card.round == nil ? card.next?.place : nil }

    private var amount: String { [card.next?.weight, card.next?.amount].compactMap(\.self).joined(separator: " × ") }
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
    var alignment: Alignment = .trailing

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
        .multilineTextAlignment(alignment == .leading ? .leading : .trailing)
        .lineLimit(1)
        .minimumScaleFactor(0.6)
        .frame(width: width, alignment: alignment)
    }
}

struct LiveCardButtons: View {
    let card: LiveCard

    var body: some View {
        if card.canLog, let next = card.next {
            HStack(spacing: 8) {
                reps(next)
                Button(intent: LogSetIntent(next.id)) { label("Log set", Theme.onAccent, Theme.accent) }
                if card.canSkipExercise {
                    Button(intent: NextExerciseIntent(next.id)) {
                        Image(systemName: "forward.end.fill")
                            .foregroundStyle(Theme.text)
                            .frame(width: 46, height: 38)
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

    /// "− 8 reps +" in one capsule.
    private func reps(_ next: LiveCard.NextSet) -> some View {
        HStack(spacing: 0) {
            Button(intent: AddRepsIntent(next.id, by: -1)) { symbol("minus") }.accessibilityLabel("Less: \(next.amount)")
            Text(next.amount)
                .font(.flexSubheadlineMedium)
                .monospacedDigit()
                .foregroundStyle(Theme.text)
                .contentTransition(.numericText())
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .frame(maxWidth: .infinity)
            Button(intent: AddRepsIntent(next.id, by: 1)) { symbol("plus") }.accessibilityLabel("More: \(next.amount)")
        }
        .frame(width: 142, height: 38)
        .background(Theme.surfaceSelected, in: .capsule)
    }

    private func symbol(_ name: String) -> some View {
        Image(systemName: name)
            .font(.system(size: 15, weight: .medium))
            .foregroundStyle(Theme.text)
            .frame(width: 42, height: 38)
            .contentShape(.rect)
    }

    private func label(_ text: String, _ color: Color, _ fill: Color) -> some View {
        Text(text)
            .font(.flexSubheadlineMedium)
            .foregroundStyle(color)
            .lineLimit(1)
            .frame(maxWidth: .infinity, minHeight: 38)
            .background(fill, in: .capsule)
    }
}
