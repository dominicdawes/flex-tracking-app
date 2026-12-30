import FlexCore
import SwiftUI

// The screens for sprints, machines and stretches. Lifting is dark with number
// cells. These fill the screen with a color and one clock, so a glance is enough
// to see which activity it is. Words, icons and layout change along with the color.

// MARK: Shared parts

/// The one large button of a page. Double tap (finger and thumb) presses it too.
struct MainButton: View {
    let title: String
    var symbol: String?
    var spoken: String?
    /// The page is in front. A page to the side must not take the double tap.
    let isShown: Bool
    var fill = Theme.accent
    var ink = Theme.onAccent
    let action: () -> Void

    /// A double tap must not also press the main button of the page that follows.
    private static var lastTap: ContinuousClock.Instant?

    var body: some View {
        Button {
            if let last = Self.lastTap, last.duration(to: .now) < .milliseconds(400) { return }
            Self.lastTap = .now
            action()
        } label: {
            HStack(spacing: 6) {
                if let symbol { Image(systemName: symbol).accessibilityHidden(true) }
                Text(title)
            }
        }
        .buttonStyle(WatchPillStyle(fill: fill, ink: ink))
        .handGestureShortcut(.primaryAction, isEnabled: isShown)
        .accessibilityLabel(spoken ?? title)
    }
}

struct WatchPillStyle: ButtonStyle {
    var fill = Theme.accent
    var ink = Theme.onAccent

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.flexHeadline)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .foregroundStyle(ink)
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(fill, in: .capsule)
            .contentShape(.capsule)
            .opacity(configuration.isPressed ? 0.8 : 1)
    }
}

/// Pauses the whole workout, beside the main button.
private struct PauseButton: View {
    let live: LiveModel

    var body: some View {
        Button { live.togglePause() } label: {
            Image(systemName: live.isPaused ? "play.fill" : "pause.fill")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(Theme.text)
                .frame(width: 44, height: 44)
                .background(Theme.surfaceRaised, in: .circle)
                .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(live.isPaused ? "Resume" : "Pause")
    }
}

/// A color behind the whole page below the title bar, where watchOS writes the
/// time in white. With the wrist down it goes dark, to save the screen and battery.
private struct Panel: View {
    let color: Color
    /// Room above the title, inside the round corners.
    var rise: CGFloat = 8

    var body: some View {
        UnevenRoundedRectangle(topLeadingRadius: 26, topTrailingRadius: 26)
            .fill(color)
            .padding(.top, -rise)
            .ignoresSafeArea(edges: [.horizontal, .bottom])
            .accessibilityHidden(true)
    }
}

/// One bar for each round.
private struct RoundBars: View {
    let done: Int
    let total: Int

    var body: some View {
        if total > 1 {
            if total <= 12 {
                HStack(spacing: 3) {
                    ForEach(0..<total, id: \.self) { index in
                        Capsule().fill(index < done ? Theme.accent : Theme.text.opacity(0.25)).frame(height: 4)
                    }
                }
                .frame(maxWidth: 140)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Rounds")
                .accessibilityValue("\(done) of \(total) done")
            } else {
                Text("\(done) of \(total) done").font(.flexFootnote).foregroundStyle(Theme.text)
            }
        }
    }
}

/// A clock that only redraws itself. `text` gets the time, because everything is worked out from dates.
struct LiveClock: View {
    @Environment(\.isLuminanceReduced) private var isDimmed
    let start: Date
    var isPrecise = false
    var size: CGFloat
    /// For VoiceOver, before the time.
    let spoken: String
    let color: (Date) -> Color
    let text: (Date, _ isDimmed: Bool) -> String

    var body: some View {
        TimelineView(.periodic(from: start, by: isPrecise && !isDimmed ? 0.1 : 1)) { context in
            let shown = text(context.date, isDimmed)
            SteadyNumber(text: shown, font: .custom("InstrumentSerif-Regular", fixedSize: size), color: color(context.date))
                .fixedSize()
                .frame(height: size * 0.92)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(spoken)
                .accessibilityValue(shown)
        }
    }
}

/// Drains with the time, on its own, so the words above it do not redraw.
private struct ClockFill: View {
    let start: Date
    let color: Color
    /// From 1 to 0.
    let part: (Date) -> Double

    var body: some View {
        TimelineView(.periodic(from: start, by: 1)) { DrainingFill(part: part($0.date), color: color) }
    }
}

/// Seconds as they are shown while counting down, with a little slack so none is shown twice.
func countdown(_ left: TimeInterval) -> String { clockText(Int((left - 0.05).rounded(.up))) }

/// "7.3", then "1:05". Whole seconds with the wrist down.
private func stopwatch(_ elapsed: TimeInterval, isDimmed: Bool) -> String {
    let tenths = Int(elapsed * 10 + 0.01)
    if tenths >= 600 { return clockText(tenths / 10) }
    return isDimmed ? "\(tenths / 10)" : "\(tenths / 10).\(tenths % 10)"
}

private extension LiveModel {
    /// Working sets of an exercise that are done, and all of them.
    func rounds(of exercise: SessionExercise) -> (done: Int, total: Int) {
        (exercise.sets.count, exercise.targets.count)
    }
}

// MARK: Activity change

/// The rest before another activity. The rest runs on in the upper half, and what
/// comes next fills the lower half.
struct HandoverPage: View {
    @AppStorage("effortScale") private var scale = EffortScale.rpe
    @Environment(WatchModel.self) private var model
    @Environment(\.isLuminanceReduced) private var isDimmed
    let live: LiveModel
    let rest: RestTimer
    let isShown: Bool
    let onRate: () -> Void

    var body: some View {
        if let id = live.workout.state.currentSetId, let next = live.workout.exercise(ofSet: id) {
            let face = live.face(ofSet: id), look = look(face)
            GeometryReader { page in
                let isSmall = page.size.height < 175
                VStack(spacing: isSmall ? 4 : 8) {
                    VStack(spacing: 0) {
                        Text(rest.isPaused ? "Rest, paused" : "Rest").font(.flexSubheadlineMedium).foregroundStyle(Theme.infoText)
                        LiveClock(start: rest.start, size: isSmall ? 40 : 50, spoken: "Rest time") { date in
                            rest.remaining(at: date).map { $0 <= 3 } ?? false ? Theme.warningText : Theme.text
                        } text: { date, _ in
                            rest.remaining(at: date).map(countdown) ?? clockText(Int(rest.elapsed(at: date) + 0.05))
                        }
                        if scale != .hidden {
                            RateHint(scale: scale, rpe: live.workout.log(rest.setId)?.rpe, onOpen: onRate)
                        }
                    }
                    Button { live.skipRest() } label: {
                        VStack(spacing: 0) {
                            HStack(spacing: 6) {
                                Image(systemName: ActivityWords.symbol(next.name, face: face)).font(.system(size: isSmall ? 18 : 22, weight: .semibold))
                                    .foregroundStyle(look.icon)
                                SlidingTitle(next.name).font(.flexHeadline)
                            }
                            Text(live.workout.goalText(of: next))
                                .font(.custom("InstrumentSerif-Regular", fixedSize: isSmall ? 24 : 30)).lineLimit(1).minimumScaleFactor(0.6)
                            Text("Tap when you are \(face == .effort ? "there" : "ready")").font(.flexFootnote).opacity(0.8).lineLimit(1).minimumScaleFactor(0.7)
                        }
                        .foregroundStyle(look.ink)
                        .padding(.horizontal, 14)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background { Panel(color: look.fill, rise: 0) }
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .handGestureShortcut(.primaryAction, isEnabled: isShown)
                    .accessibilityLabel("Next: \(next.name), \(live.workout.goalText(of: next)). End the rest.")
                }
            }
            .crownSteps(isOn: isShown && !model.isLocked && scale != .hidden, isFast: false) { _ in onRate() }
            .background { ClockFill(start: rest.start, color: Theme.infoText) { rest.remaining(at: $0).map { $0 / Double(max(rest.seconds ?? 1, 1)) } ?? 0 } }
        }
    }

    private func look(_ face: SetFace) -> (fill: Color, ink: Color, icon: Color) {
        if isDimmed || face != .effort { return (Theme.surfaceRaised, Theme.text, face == .hold ? Theme.text : Theme.accentText) }
        return (Theme.accent, Theme.onAccent, Theme.onAccent)
    }
}

// MARK: Ready

/// Waits for the user. The Crown changes the goal for this round and the ones after it.
struct ReadyPage: View {
    @Environment(WatchModel.self) private var model
    let live: LiveModel
    let exercise: SessionExercise
    let setId: UUID
    let isShown: Bool
    @State private var picksWeight = false

    var body: some View {
        if let item = LiveSet.all(of: exercise, in: live).first(where: { $0.id == setId }), let target = live.workout.target(setId) {
            let face = live.face(ofSet: setId), rounds = live.rounds(of: exercise), word = ActivityWords.round(exercise.name, face: face)
            let field = picksWeight && item.weight != nil ? .weight : goalField(item.measure)
            StartPanel(
                symbol: ActivityWords.symbol(exercise.name, face: face), title: exercise.name, round: "\(word) \(rounds.done + 1) of \(rounds.total)",
                goal: item.amount, details: details(target), isCalm: face == .hold, isShown: isShown
            ) {
                live.startEffort()
            } extra: {
                if let weight = item.weight {
                    Button(weight) { picksWeight.toggle() }.buttonStyle(.plain).underline(picksWeight).accessibilityLabel("Weight, \(weight)")
                }
            }
            .crownSteps(isOn: isShown && !model.isLocked) { live.turn(field, of: setId, by: $0) }
            .onChange(of: setId) { picksWeight = false }
        }
    }

    private func goalField(_ measure: Measure) -> SetField {
        switch measure {
        case .reps: .reps
        case .time: .seconds
        case .distance: .meters
        case .calories: .calories
        }
    }

    private func details(_ target: SetTarget) -> String? {
        if let best = live.workout.best(for: setId) { return "Best \(BestEffort.text(best))" }
        if let watts = target.watts { return "Hold \(watts) W" }
        return target.sides == 2 ? "Each side" : nil
    }
}

/// Before a circuit or interval block. It runs by itself after Start.
struct BlockStart: View {
    let live: LiveModel
    let block: SessionBlock
    let isShown: Bool

    var body: some View {
        let first = block.exercises.first, one = block.exercises.count == 1 ? first : nil
        StartPanel(
            symbol: ActivityWords.symbol(one?.name ?? "", face: .effort), title: block.exercises.map(\.name).formatted(.list(type: .and)), round: block.type.title,
            goal: one.map { live.workout.goalText(of: $0) } ?? (block.type == .amrap ? durationText(block.workSeconds ?? 600) : "\(block.rounds) rounds"),
            details: one?.targets.first.flatMap(details), isCalm: false, isShown: isShown, spokenStart: "Start \(block.type.title)"
        ) {
            live.startRun(block)
        } extra: {}
    }

    private func details(_ target: SetTarget) -> String? {
        guard let hard = target.watts else { return nil }
        return target.easyWatts.map { "\(hard) W hard, \($0) W easy" } ?? "Hold \(hard) W"
    }
}

/// The whole page in lime: go. Stretches stay grey and calm.
private struct StartPanel<Extra: View>: View {
    @Environment(\.isLuminanceReduced) private var isDimmed
    let symbol: String
    let title: String
    let round: String
    let goal: String
    let details: String?
    let isCalm: Bool
    let isShown: Bool
    var spokenStart: String?
    let onStart: () -> Void
    @ViewBuilder let extra: Extra

    var body: some View {
        let isDark = isCalm || isDimmed, ink = isDark ? Theme.text : Theme.onAccent
        GeometryReader { page in
            VStack(spacing: 0) {
                Spacer(minLength: 2)
                HStack(spacing: 6) {
                    Image(systemName: symbol).font(.system(size: 16, weight: .semibold)).accessibilityHidden(true)
                    SlidingTitle(title).font(.flexHeadline).accessibilityAddTraits(.isHeader)
                }
                Text(round).font(.flexFootnote).opacity(0.8)
                Text(goal)
                    .font(.custom("InstrumentSerif-Regular", fixedSize: min(60, page.size.height * 0.29))).lineLimit(1).minimumScaleFactor(0.5)
                    .frame(height: min(56, page.size.height * 0.27))
                    .accessibilityLabel("Goal, \(goal)")
                HStack(spacing: 8) {
                    if let details { Text(details) }
                    extra
                }
                .font(.flexSubheadlineMedium).lineLimit(1).minimumScaleFactor(0.7)
                Spacer(minLength: 2)
                MainButton(
                    title: "Start", symbol: "play.fill", spoken: spokenStart ?? "Start \(title)", isShown: isShown,
                    fill: isDark ? Theme.text : Theme.onAccent, ink: isDark ? Theme.onAccent : Theme.accent, action: onStart
                )
            }
            .foregroundStyle(ink)
            .padding(.horizontal, 8)
            .frame(width: page.size.width, height: page.size.height)
        }
        .background { Panel(color: isDimmed ? .black : isCalm ? Theme.surfaceRaised : Theme.accent) }
    }
}

// MARK: Running

/// One sprint, machine effort or stretch on the clock.
struct EffortPage: View {
    let live: LiveModel
    let effort: EffortTimer
    let isShown: Bool

    var body: some View {
        if let exercise = live.workout.exercise(ofSet: effort.setId), let target = live.workout.target(effort.setId) {
            let face = live.face(ofSet: effort.setId)
            // The first date is long ago, or the page would be given the start before it comes.
            TimelineView(.explicit(effort.isPaused ? [.distantPast] : [.distantPast, effort.start])) { context in
                // Also right when the screen wakes up between two dates.
                if effort.untilStart(at: max(context.date, .now)) != nil {
                    CountInPage(live: live, effort: effort, isCalm: face == .hold)
                } else if face == .hold {
                    HoldPage(live: live, effort: effort, exercise: exercise, target: target)
                } else if effort.seconds != nil {
                    timed(exercise, target)
                } else {
                    open(exercise, target)
                }
            }
        }
    }

    private func timed(_ exercise: SessionExercise, _ target: SetTarget) -> some View {
        let rounds = live.rounds(of: exercise)
        return PhasePage(
            live: live, title: ActivityWords.round(exercise.name, face: .effort) == "Sprint" ? "Sprint" : exercise.name, color: Theme.accentText,
            start: effort.start, isPaused: effort.isPaused, seconds: effort.seconds, watts: target.watts, note: nil, done: rounds.done, total: rounds.total,
            button: ("Stop", { live.finishEffort() }), isMain: false, isShown: isShown, left: { effort.remaining(at: $0) }, elapsed: { effort.elapsed(at: $0) }
        )
    }

    /// Counts up until the user is over the line.
    private func open(_ exercise: SessionExercise, _ target: SetTarget) -> some View {
        let best = live.workout.best(for: effort.setId).map { "best \(BestEffort.text($0))" }
        return GeometryReader { page in
            VStack(spacing: 0) {
                HStack(spacing: 5) {
                    Image(systemName: ActivityWords.symbol(exercise.name, face: .effort)).accessibilityHidden(true)
                    SlidingTitle(effort.isPaused ? "Paused" : ActivityWords.round(exercise.name, face: .effort) == "Sprint" ? "Sprint" : exercise.name)
                }
                .font(.flexHeadline).foregroundStyle(Theme.accentText)
                Spacer(minLength: 0)
                LiveClock(start: effort.start, isPrecise: !effort.isPaused, size: min(page.size.width * 0.52, page.size.height * 0.5), spoken: "Time") { _ in
                    Theme.accentText
                } text: { date, isDimmed in
                    stopwatch(effort.elapsed(at: date), isDimmed: isDimmed)
                }
                .minimumScaleFactor(0.5)
                Text([target.watts.map { "\($0) W" }, target.goalText, best].compactMap(\.self).joined(separator: " · "))
                    .font(.flexSubheadlineMedium).foregroundStyle(Theme.text).lineLimit(1).minimumScaleFactor(0.7)
                Spacer(minLength: 4)
                HStack(spacing: 6) {
                    PauseButton(live: live)
                    MainButton(title: "Done", spoken: "Finish \(exercise.name)", isShown: isShown) { live.finishEffort() }
                }
            }
            .padding(.horizontal, 8)
            .frame(width: page.size.width, height: page.size.height)
        }
        .background { Edge() }
    }
}

/// A lime line around the screen while a sprint counts up.
private struct Edge: View {
    var body: some View {
        ConcentricRectangle().stroke(Theme.accent, lineWidth: 10) // half of it is off the screen
           .ignoresSafeArea().accessibilityHidden(true)
    }
}

/// 3, 2, 1.
private struct CountInPage: View {
    @Environment(\.isLuminanceReduced) private var isDimmed
    let live: LiveModel
    let effort: EffortTimer
    let isCalm: Bool

    var body: some View {
        let isDark = isCalm || isDimmed
        GeometryReader { page in
            VStack(spacing: 0) {
                Text(effort.isPaused ? "Paused" : "Get ready").font(.flexHeadline)
                Spacer(minLength: 0)
                LiveClock(start: effort.start, size: page.size.height * 0.62, spoken: "Starts in") { _ in
                    isDark ? Theme.text : Theme.onAccent
                } text: { date, _ in
                    "\(max(1, Int(((effort.untilStart(at: date) ?? 0) - 0.05).rounded(.up))))"
                }
                Spacer(minLength: 0)
                Button(effort.isPaused ? "Resume" : "Cancel") { if effort.isPaused { live.togglePause() } else { live.cancelEffort() } }
                    .buttonStyle(WatchPillStyle(fill: isDark ? Theme.surfaceSelected : Theme.onAccent.opacity(0.14), ink: isDark ? Theme.text : Theme.onAccent))
            }
            .foregroundStyle(isDark ? Theme.text : Theme.onAccent)
            .padding(.horizontal, 8)
            .frame(width: page.size.width, height: page.size.height)
        }
        .background { Panel(color: isDimmed ? .black : isCalm ? Theme.surfaceRaised : Theme.accent) }
    }
}

/// A clock with the time that is left, and the watts to hold right under it. For
/// timed efforts, and the hard and easy parts of an interval.
struct PhasePage: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let live: LiveModel
    let title: String
    let color: Color
    let start: Date
    let isPaused: Bool
    let seconds: Int?
    var watts: Int?
    var note: String?
    let done: Int
    let total: Int
    let button: (title: String, action: () -> Void)?
    /// Whether the button is the thing to do now, or only a way out.
    var isMain = true
    let isShown: Bool
    let left: (Date) -> TimeInterval?
    let elapsed: (Date) -> TimeInterval

    var body: some View {
        GeometryReader { page in
            let isSmall = page.size.height < 175, clock = min(page.size.height * (watts == nil ? 0.42 : 0.33), page.size.width * 0.42)
            VStack(spacing: 0) {
                SlidingTitle(isPaused ? "Paused" : title).font(.flexHeadline).foregroundStyle(color).accessibilityHidden(true) // the clock says it
                Spacer(minLength: 0)
                LiveClock(start: start, size: clock, spoken: isPaused ? "Paused, \(title)" : title) { date in
                    left(date).map { $0 <= 3 } ?? false ? Theme.warningText : color
                } text: { date, _ in
                    left(date).map(countdown) ?? clockText(Int(elapsed(date) + 0.05))
                }
                if let watts {
                    Text("\(watts) W").font(.custom("InstrumentSerif-Regular", fixedSize: isSmall ? 28 : 36)).foregroundStyle(Theme.text)
                        .frame(height: isSmall ? 28 : 36)
                        .accessibilityLabel("Hold \(watts) watts")
                }
                if let note { SlidingTitle(note).font(.flexFootnote).foregroundStyle(Theme.text) }
                Spacer(minLength: 2)
                RoundBars(done: done, total: total)
                HStack(spacing: 6) {
                    PauseButton(live: live)
                    if let button {
                        MainButton(
                            title: button.title, isShown: isShown && isMain, fill: isMain ? Theme.accent : Theme.surfaceRaised,
                            ink: isMain ? Theme.onAccent : Theme.text, action: button.action
                        )
                    }
                }
                .padding(.top, 6)
            }
            .padding(.horizontal, 8)
            .frame(width: page.size.width, height: page.size.height)
        }
        .background {
            if reduceMotion {
                DrainingFill(part: 1, color: color)
            } else {
                ClockFill(start: start, color: color) { date in left(date).map { $0 / Double(max(seconds ?? 1, 1)) } ?? 1 }
            }
        }
    }
}

/// Slow and grey, with a ring. It taps when it is time to change sides.
private struct HoldPage: View {
    let live: LiveModel
    let effort: EffortTimer
    let exercise: SessionExercise
    let target: SetTarget

    var body: some View {
        GeometryReader { page in
            let ring = min(page.size.height - 44, page.size.width * 0.68)
            VStack(spacing: 4) {
                Button { live.togglePause() } label: {
                    TimelineView(.periodic(from: effort.start, by: 1)) { context in
                        let left = effort.remaining(at: context.date) ?? 0
                        ZStack {
                            Circle().stroke(Theme.surfaceRaised, lineWidth: 9)
                            Circle().trim(from: 0, to: left / Double(max(effort.seconds ?? 1, 1)))
                                .stroke(Theme.text, style: .init(lineWidth: 9, lineCap: .round)).rotationEffect(.degrees(-90))
                            VStack(spacing: 0) {
                                Text(effort.isPaused ? "Paused" : side(at: context.date) ?? "Hold").font(.flexSubheadlineMedium).foregroundStyle(Theme.textSecondary)
                                SteadyNumber(text: countdown(left), font: .custom("InstrumentSerif-Regular", fixedSize: ring * 0.32)).fixedSize()
                            }
                        }
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("\(side(at: context.date) ?? "Hold"), \(countdown(left))")
                    }
                    .padding(5)
                    .frame(width: ring, height: ring)
                    .contentShape(.circle)
                }
                .buttonStyle(.plain)
                .accessibilityHint(effort.isPaused ? "Resumes" : "Pauses")
                SlidingTitle(exercise.name).font(.flexHeadline).foregroundStyle(Theme.text)
                TimelineView(.periodic(from: effort.start, by: 1)) { context in
                    Text(next(at: context.date)).font(.flexFootnote).foregroundStyle(Theme.textSecondary).lineLimit(1).minimumScaleFactor(0.7)
                }
            }
            .padding(.horizontal, 8)
            .frame(width: page.size.width, height: page.size.height)
        }
    }

    private func side(at date: Date) -> String? { effort.sides == 2 ? (effort.side(at: date) == 0 ? "Left" : "Right") : nil }

    private func next(at date: Date) -> String {
        if effort.sides == 2, effort.side(at: date) == 0 { return "Then right, \(durationText(effort.seconds ?? 0))" }
        return "Set \(exercise.sets.count + 1) of \(exercise.targets.count)"
    }
}

// MARK: After an effort

/// The rest between two rounds of the same thing, with the result just made.
struct RecoverPage: View {
    @Environment(WatchModel.self) private var model
    @AppStorage("effortScale") private var scale = EffortScale.rpe
    let live: LiveModel
    let rest: RestTimer
    let exercise: SessionExercise
    let isShown: Bool
    let onRate: () -> Void
    @State private var corrects = false

    var body: some View {
        let rounds = live.rounds(of: exercise)
        if live.asksForResult(rest.setId) || corrects {
            ResultPage(
                live: live, setId: rest.setId, title: "Recover", isShown: isShown, start: rest.start,
                clock: { rest.remaining(at: $0).map(countdown) ?? clockText(Int(rest.elapsed(at: $0) + 0.05)) },
                part: { rest.remaining(at: $0).map { $0 / Double(max(rest.seconds ?? 1, 1)) } ?? 0 }
            ) { corrects = false }
        } else {
            GeometryReader { page in
                VStack(spacing: 0) {
                    Text(rest.isPaused ? "Recover, paused" : "Recover").font(.flexHeadline).foregroundStyle(Theme.infoText)
                    Spacer(minLength: 0)
                    LiveClock(start: rest.start, size: min(page.size.height * 0.36, 76), spoken: "Rest time") { date in
                        rest.remaining(at: date).map { $0 <= 3 } ?? false ? Theme.warningText : Theme.text
                    } text: { date, _ in
                        rest.remaining(at: date).map(countdown) ?? clockText(Int(rest.elapsed(at: date) + 0.05))
                    }
                    HStack(spacing: 10) {
                        Button { corrects = true } label: {
                            HStack(spacing: 4) {
                                Image(systemName: "checkmark").accessibilityHidden(true)
                                Text(result)
                            }
                            .font(.flexSubheadlineMedium).foregroundStyle(Theme.accentText).lineLimit(1).minimumScaleFactor(0.6)
                            .frame(minHeight: 28).contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                        .accessibilityHint("Corrects the result")
                        if scale != .hidden {
                            RateHint(scale: scale, rpe: live.workout.log(rest.setId)?.rpe, isShort: true, onOpen: onRate)
                        }
                    }
                    Spacer(minLength: 0)
                    RoundBars(done: rounds.done, total: rounds.total)
                    HStack(spacing: 6) {
                        PauseButton(live: live)
                        MainButton(title: "Go now", spoken: "End the rest and start", isShown: isShown, fill: Theme.surfaceRaised, ink: Theme.text) {
                            live.startEffort()
                        }
                    }
                    .padding(.top, 6)
                }
                .padding(.horizontal, 8)
                .frame(width: page.size.width, height: page.size.height)
            }
            .background { ClockFill(start: rest.start, color: Theme.infoText) { rest.remaining(at: $0).map { $0 / Double(max(rest.seconds ?? 1, 1)) } ?? 0 } }
        }
    }

    private var result: String {
        live.workout.resultText(rest.setId) ?? "Done"
    }
}

/// What the bike showed, or a better number than the clock's. The goal is filled
/// in, but nothing counts until the user saves it or turns the Crown.
struct ResultPage: View {
    private enum Field: String { case watts, calories = "cal", time = "sec", effort = "RPE" }

    @Environment(WatchModel.self) private var model
    @AppStorage("effortScale") private var scale = EffortScale.rpe
    let live: LiveModel
    let setId: UUID
    let title: String
    let isShown: Bool
    let start: Date
    let clock: (Date) -> String
    let part: (Date) -> Double
    let onClose: () -> Void
    @State private var picked: Field?
    @State private var watts: Int?
    @State private var calories: Int?
    /// In tenths of a second.
    @State private var time: Int?
    @State private var rpe: Double?
    @State private var isChanged = false
    @State private var isSaved = false

    var body: some View {
        let exercise = live.workout.exercise(ofSet: setId), isPower = ActivityWords.showsPower(exercise?.name ?? "") || live.workout.target(setId)?.watts != nil
        let fields: [Field] = isPower ? [.watts, .calories] : scale == .hidden ? [.time] : [.time, .effort], field = picked ?? fields[0]
        GeometryReader { page in
            let isSmall = page.size.height < 175
            VStack(spacing: isSmall ? 2 : 4) {
                TimelineView(.periodic(from: start, by: 1)) { context in
                    Text("\(title) · \(clock(context.date))").font(.flexHeadline).monospacedDigit().foregroundStyle(Theme.infoText)
                }
                if let place = exercise?.targets.firstIndex(where: { $0.id == setId }) {
                    Text("\(ActivityWords.round(exercise?.name ?? "", face: .effort)) \(place + 1)").font(.flexFootnote).foregroundStyle(Theme.text)
                }
                Spacer(minLength: 0)
                HStack(spacing: 4) {
                    ForEach(fields, id: \.self) { cell($0, isPicked: $0 == field && !model.isLocked, size: isSmall ? 32 : 40) }
                }
                .crownSteps(isOn: isShown && !model.isLocked, isFast: field != .effort, swipes: false) { turn(field, by: $0) }
                Spacer(minLength: 0)
                MainButton(title: "Save", spoken: "Save result", isShown: isShown) { save() }
            }
            .padding(.horizontal, 8)
            .frame(width: page.size.width, height: page.size.height)
        }
        .background { ClockFill(start: start, color: Theme.infoText, part: part) }
        .onAppear(perform: fill)
        // The next round starts by itself. A number the user already turned to is kept.
        .onDisappear { if isChanged, !isSaved { save() } }
    }

    private func cell(_ field: Field, isPicked: Bool, size: CGFloat) -> some View {
        Button { picked = field } label: {
            VStack(spacing: 0) {
                Text(value(field)).font(.custom("InstrumentSerif-Regular", fixedSize: size)).foregroundStyle(isPicked ? Theme.accentText : Theme.text)
                    .minimumScaleFactor(0.5).frame(height: size * 0.95)
                Text(field == .effort && scale == .rir ? "RIR" : field.rawValue).font(.flexFootnote).foregroundStyle(Theme.textSecondary)
            }
            .lineLimit(1)
            .padding(size < 40 ? 2 : 4)
            .frame(maxWidth: .infinity)
            .background(Theme.surface, in: .rect(cornerRadius: 12))
            .overlay { RoundedRectangle(cornerRadius: 12).strokeBorder(Theme.accent, lineWidth: isPicked ? 2 : 0) }
        }
        .buttonStyle(.plain)
        .swipeSteps(isOn: isPicked, isFast: field != .effort) { turn(field, by: $0) }
        .accessibilityLabel(field == .calories ? "calories" : field == .time ? "seconds" : field == .effort ? "effort" : "watts")
        .accessibilityValue(value(field))
        .accessibilityAddTraits(isPicked ? .isSelected : [])
        .accessibilityAdjustableAction { turn(field, by: $0 == .increment ? 1 : -1) }
    }

    private func value(_ field: Field) -> String {
        switch field {
        case .watts: watts.map(String.init) ?? "–"
        case .calories: calories.map(String.init) ?? "–"
        case .time: time.map { "\($0 / 10).\($0 % 10)" } ?? "–"
        case .effort: rpe.map(scale.short) ?? "–"
        }
    }

    /// The goal, or what the last round showed, so most rounds need no turning.
    private func fill() {
        guard let log = live.workout.log(setId) else { return }
        let before = live.workout.exercise(ofSet: setId)?.sets.last { $0.id != setId }
        watts = log.watts ?? live.workout.target(setId)?.watts ?? before?.watts
        calories = log.calories ?? before?.calories
        time = log.seconds.map { $0 * 10 + (log.tenths ?? 0) }
        rpe = log.rpe
    }

    private func turn(_ field: Field, by steps: Int) {
        isChanged = true
        switch field {
        case .watts: watts = max(0, (watts ?? 200) + steps * 5)
        case .calories: calories = max(0, (calories ?? 0) + steps)
        case .time: time = max(1, (time ?? 0) + steps)
        case .effort: rpe = Effort.turning(rpe, by: steps)
        }
    }

    private func save() {
        isSaved = true
        live.saveResult(setId, watts: watts, calories: calories, tenths: time, rpe: rpe)
        onClose()
    }
}
