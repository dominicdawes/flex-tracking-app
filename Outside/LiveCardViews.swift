import AppIntents
import FlexCore
import SwiftUI

/// The running workout on the Lock Screen. iOS runs the clocks, and draws this
/// once more with `isStale` when the timer has ended while FLEX was asleep.
struct LiveCardView: View {
    let card: LiveCard
    let isStale: Bool

    var body: some View {
        Group {
            if card.rests(isStale: isStale), let timer = card.timer {
                RestCard(card: card, timer: timer)
            } else if card.canLog, let next = card.next {
                SetCard(card: card, next: next, isStale: isStale)
            } else {
                status
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .dynamicTypeSize(...DynamicTypeSize.large) // iOS cuts the card off at 160 points
    }

    /// An interval, a pause, or the end: nothing to log.
    private var status: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                FlexLogo(size: 16)
                Text(card.isPaused ? "\(card.workout.title) · Paused" : card.workout.title).lineLimit(1)
                Spacer(minLength: 8)
                CardClock(clock: card.workout, width: 64).accessibilityLabel("Workout time")
            }
            .font(.flexCaption)
            .foregroundStyle(Theme.textSecondary)
            HStack(alignment: .center, spacing: 12) {
                LiveCardText(card: card, isStale: isStale)
                Spacer(minLength: 0)
                LiveCardTimer(card: card, isStale: isStale).font(.custom("InstrumentSerif-Regular", fixedSize: 38))
            }
            .frame(minHeight: 36)
            LiveCardProgress(card: card)
        }
    }
}

extension LiveCard {
    /// A rest that still runs or is paused, and not one that ended while FLEX slept.
    func rests(isStale: Bool) -> Bool { restSetId != nil && timer != nil && !(isStale && timer?.pausedAt == nil) }
}

/// A set to do, on the Lock Screen.
private struct SetCard: View {
    let card: LiveCard
    let next: LiveCard.NextSet
    let isStale: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                SetPlace(next: next)
                Spacer(minLength: 0)
                SetClock(card: card, isStale: isStale)
            }
            HStack(spacing: 8) {
                SetName(next: next)
                Spacer(minLength: 0)
                if card.canSkipExercise { NextExerciseButton(setId: next.id) }
            }
            .frame(height: 22)
            SetControls(next: next)
        }
    }
}

/// The logo and "SET 2 OF 3".
struct SetPlace: View {
    let next: LiveCard.NextSet

    var body: some View {
        HStack(spacing: 6) {
            FlexLogo(size: 16)
            Text(next.place.uppercased())
                .font(.custom("InstrumentSans-Medium", fixedSize: 13))
                .tracking(0.8)
                .foregroundStyle(Theme.accentText)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .accessibilityHidden(true) // the name says it
        }
    }
}

/// The workout's clock, and whether the rest just ended.
struct SetClock: View {
    let card: LiveCard
    let isStale: Bool

    var body: some View {
        HStack(spacing: 4) {
            if isStale, card.timer != nil {
                Text("Rest over").foregroundStyle(Theme.accentText).fixedSize().padding(.trailing, 4)
            }
            Image(systemName: "stopwatch").font(.system(size: 12, weight: .medium)).accessibilityHidden(true)
            CardClock(clock: card.workout, width: card.workout.start.timeIntervalSinceNow < -3_000 ? 52 : 36).accessibilityLabel("Workout time")
        }
        .font(.flexFootnote)
        .foregroundStyle(Theme.textSecondary)
    }
}

struct SetName: View {
    let next: LiveCard.NextSet

    var body: some View {
        Text(next.exercise)
            .font(.flexHeadline)
            .foregroundStyle(Theme.text)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .accessibilityLabel("\(next.exercise), \(next.place) · \([next.weight, next.amount].compactMap(\.self).joined(separator: " × "))")
    }
}

struct NextExerciseButton: View {
    let setId: UUID
    var height: CGFloat = 28

    var body: some View {
        Button(intent: NextExerciseIntent(setId)) {
            Image(systemName: "forward.end.fill")
                .font(.system(size: 13))
                .foregroundStyle(Theme.textSecondary)
                .frame(width: 44, height: height, alignment: .trailing)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Next exercise")
    }
}

/// The weight over its ruler, the reps over − and +, Log set, and a bar for each set.
struct SetControls: View {
    let next: LiveCard.NextSet
    /// The Dynamic Island is lower, because its round corners cut into the last row. It leaves out the bars.
    var isIsland = false
    private var numbers: CGFloat { isIsland ? 29 : 34 }
    private var buttons: CGFloat { isIsland ? 36 : 40 }

    var body: some View {
        let amount = LiveCard.parts(next.amount)
        VStack(spacing: 7) {
            HStack(spacing: 8) {
                if let weight = next.weight.map(LiveCard.parts) {
                    VStack(alignment: .leading, spacing: 3) {
                        number(weight.number, weight.unit)
                        if let dial = next.dial {
                            CardRuler(dial: dial, setId: next.id, height: buttons)
                        } else {
                            Text("Change plates in FLEX").font(.flexFootnote).foregroundStyle(Theme.textSecondary).frame(maxWidth: .infinity, minHeight: buttons, maxHeight: buttons, alignment: .topLeading)
                        }
                    }
                }
                VStack(alignment: .leading, spacing: 3) {
                    HStack(alignment: .firstTextBaseline, spacing: 5) {
                        if next.weight != nil { Text("×").font(.flexHeadline).foregroundStyle(Theme.textSecondary) }
                        number(amount.number, amount.unit)
                    }
                    .frame(height: numbers)
                    HStack(spacing: 0) {
                        step("minus", -1).accessibilityLabel("Less: \(next.amount)")
                        Capsule().fill(Theme.textSecondary.opacity(0.4)).frame(width: 1, height: 16)
                        step("plus", 1).accessibilityLabel("More: \(next.amount)")
                    }
                    .frame(maxWidth: .infinity, minHeight: buttons, maxHeight: buttons)
                    .background(Theme.surfaceSelected, in: .rect(cornerRadius: 12))
                }
                .frame(maxWidth: next.weight == nil ? .infinity : 90)
                Button(intent: LogSetIntent(next.id)) {
                    VStack(spacing: 5) {
                        Image(systemName: "checkmark").font(.system(size: 17, weight: .semibold))
                        Text("Log set").font(.flexSubheadlineMedium)
                    }
                    .foregroundStyle(Theme.onAccent)
                    .frame(width: 74)
                    .frame(maxHeight: .infinity)
                    .background(Theme.accent, in: .rect(cornerRadius: 16))
                }
                .accessibilityLabel("Log set")
            }
            .buttonStyle(.plain)
            .frame(height: numbers + 3 + buttons)
            if !isIsland, let steps = next.steps, steps.count > 1 {
                HStack(spacing: 4) {
                    ForEach(steps.indices, id: \.self) { place in
                        Capsule().fill(place == next.step ? Theme.accentText : steps[place] ? Theme.accentText.opacity(0.5) : Theme.surfaceSelected)
                    }
                }
                .frame(height: 3)
                .accessibilityHidden(true)
            }
        }
    }

    private func number(_ text: String, _ unit: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 3) {
            Text(text)
                .font(.custom("InstrumentSerif-Regular", fixedSize: isIsland ? 38 : 42))
                .foregroundStyle(Theme.text)
                .contentTransition(.numericText())
                .fixedSize(horizontal: false, vertical: true)
            Text(unit).font(.flexFootnote).foregroundStyle(Theme.textSecondary)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.6)
        .frame(height: numbers) // a serif's tall line would make the card higher
        .accessibilityHidden(true) // the name says it
    }

    private func step(_ symbol: String, _ steps: Int) -> some View {
        Button(intent: AddRepsIntent(next.id, by: steps)) {
            Image(systemName: symbol)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(Theme.text)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(.rect)
        }
    }
}

/// A rest on the Lock Screen: the time left, its bar, and what comes next.
private struct RestCard: View {
    let card: LiveCard
    let timer: LiveCard.Clock

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                RestName(card: card)
                Spacer(minLength: 0)
                RestLogged(card: card)
            }
            HStack(spacing: 10) {
                RestClock(timer: timer, size: 56)
                VStack(alignment: .leading, spacing: 1) {
                    HStack(spacing: 5) {
                        Circle().frame(width: 6, height: 6)
                        Text(timer.pausedAt == nil ? "RESTING" : "PAUSED").font(.custom("InstrumentSans-Medium", fixedSize: 12)).tracking(0.8)
                    }
                    .foregroundStyle(Theme.infoText)
                    Text(timer.end == nil ? "so far" : "remaining").font(.flexFootnote).foregroundStyle(Theme.textSecondary)
                }
                .fixedSize()
                .accessibilityHidden(true) // the clock says it
                Spacer(minLength: 0)
                RestSteps(card: card, timer: timer)
            }
            .frame(height: 45)
            RestBottom(card: card, timer: timer)
        }
    }
}

/// The logo and the workout.
struct RestName: View {
    let card: LiveCard

    var body: some View {
        HStack(spacing: 6) {
            FlexLogo(size: 16)
            Text(card.workout.title).font(.flexFootnote).foregroundStyle(Theme.textSecondary).lineLimit(1).minimumScaleFactor(0.8)
        }
    }
}

/// "Set 2 logged" and a check.
struct RestLogged: View {
    let card: LiveCard

    var body: some View {
        if let logged = card.logged {
            HStack(spacing: 5) {
                Text("\(logged) logged").font(.flexFootnote).foregroundStyle(Theme.textSecondary).lineLimit(1).minimumScaleFactor(0.8)
                Image(systemName: "checkmark").font(.system(size: 11, weight: .semibold)).foregroundStyle(Theme.accentText).accessibilityHidden(true)
            }
        }
    }
}

struct RestClock: View {
    let timer: LiveCard.Clock
    let size: CGFloat

    var body: some View {
        // iOS gives a running clock all the room it can get, so the width goes by its longest text.
        let isShort = timer.end.map { $0.timeIntervalSince(timer.start) < 600 } ?? false
        CardClock(clock: timer, width: size * (isShort ? 1.5 : 2), alignment: .leading)
            .font(.custom("InstrumentSerif-Regular", fixedSize: size))
            .foregroundStyle(Theme.text)
            .fixedSize(horizontal: false, vertical: true) // or the height below shrinks it
            .frame(height: size * 0.8) // a serif's tall line would make the card higher
            .accessibilityLabel(timer.pausedAt == nil ? "Rest" : "Rest, paused")
    }
}

/// −15 and +15 seconds. A rest without a limit has neither.
struct RestSteps: View {
    let card: LiveCard
    let timer: LiveCard.Clock

    var body: some View {
        if timer.end != nil, let id = card.restSetId {
            HStack(spacing: 6) {
                step("−15s", id, -15).accessibilityLabel("15 seconds less")
                step("+15s", id, 15).accessibilityLabel("15 seconds more")
            }
            .buttonStyle(.plain)
        }
    }

    private func step(_ text: String, _ id: UUID, _ seconds: Int) -> some View {
        Button(intent: AddRestIntent(id, seconds: seconds)) {
            Text(text)
                .font(.flexSubheadlineMedium)
                .monospacedDigit()
                .foregroundStyle(Theme.text)
                .frame(width: 52, height: 38)
                .background(Theme.surfaceSelected, in: .rect(cornerRadius: 12))
        }
    }
}

/// The bar of the time left, then the next set and the button that ends the rest.
struct RestBottom: View {
    let card: LiveCard
    let timer: LiveCard.Clock

    var body: some View {
        VStack(spacing: 8) {
            if let end = timer.end {
                Group {
                    if let left = timer.pausedSeconds {
                        ProgressView(value: min(1, Double(left) / max(1, end.timeIntervalSince(timer.start))))
                    } else {
                        // iOS moves this bar, also while FLEX sleeps.
                        ProgressView(timerInterval: timer.start...max(timer.start, end), countsDown: true) { EmptyView() } currentValueLabel: { EmptyView() }
                    }
                }
                .progressViewStyle(.linear)
                .tint(Theme.infoText)
                .frame(height: 4)
                .accessibilityHidden(true)
            }
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(title).font(.flexSubheadlineMedium).foregroundStyle(Theme.text)
                    if let detail { Text(detail).font(.flexFootnote).foregroundStyle(Theme.textSecondary) }
                }
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .accessibilityElement(children: .combine)
                Spacer(minLength: 0)
                if let id = card.restSetId {
                    Button(intent: SkipRestIntent(id)) {
                        HStack(spacing: 6) {
                            Text("Start set").font(.flexSubheadlineMedium)
                            Image(systemName: "arrow.right").font(.system(size: 13, weight: .semibold))
                        }
                        .foregroundStyle(Theme.text)
                        .frame(width: 112, height: 38)
                        .background(Theme.infoText.opacity(0.28), in: .rect(cornerRadius: 12))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Start set")
                    .accessibilityHint("Ends the rest")
                }
            }
        }
    }

    private var title: String { card.next.map { "Next: \(card.nextExercise ?? $0.place)" } ?? "All sets done" }

    private var detail: String? {
        guard let next = card.next else { return nil }
        let amount = [next.weight, next.amount].compactMap(\.self).joined(separator: " × ")
        return card.nextExercise == nil ? amount : "\(next.place) · \(amount)"
    }
}

/// The weight ruler of the app, between − and +, which move it by one mark. A tap
/// on the marks moves it by 4, because iOS allows no dragging in a Live Activity.
private struct CardRuler: View {
    let dial: WeightWindow
    let setId: UUID
    let height: CGFloat
    private static let gap: CGFloat = 10

    var body: some View {
        HStack(spacing: 0) {
            step("minus", -1)
            ZStack {
                ForEach(dial.marks) { mark in
                    VStack(spacing: 2) {
                        if let label = mark.label { Text(label).font(.custom("InstrumentSans-Regular", fixedSize: 10)).fixedSize() }
                        Capsule().frame(width: 2, height: mark.label == nil ? 11 : 16).opacity(mark.label == nil ? 0.5 : 1)
                    }
                    .foregroundStyle(Theme.textSecondary)
                    .frame(width: 2, height: 32, alignment: .bottom)
                    .offset(x: (Double(mark.id) - dial.place) * Self.gap)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 32, maxHeight: 32)
            .mask {
                LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.2), .init(color: .black, location: 0.8), .init(color: .clear, location: 1)],
                               startPoint: .leading, endPoint: .trailing)
            }
            .overlay(alignment: .bottom) { Capsule().fill(Theme.accentText).frame(width: 4, height: 20) }
            .overlay {
                HStack(spacing: 0) {
                    zone(-4)
                    zone(4)
                }
            }
            step("plus", 1)
        }
        .frame(height: height)
        .background(Theme.surfaceSelected.opacity(0.5), in: .rect(cornerRadius: 12))
        .buttonStyle(.plain)
    }

    private func zone(_ steps: Int) -> some View {
        Button(intent: TurnWeightIntent(setId, by: steps)) { Color.white.opacity(0.001).frame(maxWidth: .infinity).frame(height: height) }
            .accessibilityLabel("Weight \(abs(steps)) steps \(steps < 0 ? "down" : "up")")
    }

    private func step(_ symbol: String, _ steps: Int) -> some View {
        Button(intent: TurnWeightIntent(setId, by: steps)) {
            Image(systemName: symbol)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(Theme.text)
                .frame(width: 36, height: height)
                .contentShape(.rect)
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

/// The station of an interval, or the set that waits during a pause.
struct LiveCardText: View {
    let card: LiveCard
    let isStale: Bool
    /// For the Dynamic Island, which has no line of its own for the workout.
    var showsWorkout = false

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            if showsWorkout { RestName(card: card) }
            Text(title).font(.flexHeadline).foregroundStyle(Theme.text)
            Text(detail).font(.flexSubheadline).foregroundStyle(Theme.textSecondary)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.8)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(title), \(detail)")
        .accessibilityAddTraits(.isStaticText)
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

/// The whole workout, while there is nothing to log.
struct LiveCardProgress: View {
    let card: LiveCard

    var body: some View {
        ProgressView(value: Double(card.done), total: Double(max(card.planned, 1)))
            .tint(Theme.accent)
            .accessibilityLabel("Sets done")
            .accessibilityValue("\(card.done) of \(card.planned)")
    }
}
