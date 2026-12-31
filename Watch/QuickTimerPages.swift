import FlexCore
import SwiftUI
import WatchKit

/// The interval and sprint timers, as on the iPhone (C14). Nothing is logged.
struct QuickTimerPage: View {
    @Environment(\.dismiss) private var dismiss
    let timer: QuickTimer
    let tool: QuickTimer.Tool

    var body: some View {
        Group {
            switch tool {
            case .intervals: IntervalTool(timer: timer)
            case .sprints: SprintTool(timer: timer)
            }
        }
        // While it runs, a cross says better than an arrow that leaving ends it.
        .navigationBarBackButtonHidden(timer.running != nil)
        .toolbar {
            if timer.running != nil {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Stop the timer", systemImage: "xmark") { timer.stop() }
                        .labelStyle(.iconOnly).foregroundStyle(Theme.text).tint(Theme.surfaceRaised)
                }
            } else if tool == .sprints, !timer.sprints.times.isEmpty {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Clear times", systemImage: "trash") { timer.clearTimes() }
                        .labelStyle(.iconOnly).foregroundStyle(Theme.text).tint(Theme.surfaceRaised)
                }
            }
        }
        // However this closes, no clock goes on behind it.
        .onDisappear { timer.stop() }
    }
}

// MARK: Intervals

private struct IntervalTool: View {
    private enum Field: String, CaseIterable { case work = "Work", rest = "Rest", rounds = "Rounds" }

    @AppStorage("quickWork") private var work = 30
    @AppStorage("quickRest") private var rest = 30
    @AppStorage("quickRounds") private var rounds = 8
    @State private var picked = Field.work
    let timer: QuickTimer

    private let isSmall = WKInterfaceDevice.current().screenBounds.width < 180

    private var plan: QuickIntervals { QuickIntervals(work: work, rest: rest, rounds: rounds) }

    var body: some View {
        if let run = timer.run, let phase = run.current { running(run, phase) } else { setup }
    }

    private func running(_ run: IntervalRun, _ phase: RunPhase) -> some View {
        PhasePage(
            togglePause: timer.togglePause, title: phase.kind.title, color: phase.kind.color, start: run.phaseStart, isPaused: run.isPaused, seconds: phase.seconds,
            note: "Round \(run.round ?? 1) of \(run.rounds)", done: max(0, (run.round ?? 1) - 1), total: run.rounds,
            button: ("Skip", { timer.skip() }), isMain: false, isShown: true, left: { run.remaining(at: $0) }, elapsed: { run.elapsed(at: $0) }
        )
        .modifier(TallTimer())
    }

    /// Three numbers to tap and turn, and three timers that everybody knows.
    private var setup: some View {
        VStack(spacing: 0) {
            HStack(spacing: 4) { ForEach(Field.allCases, id: \.self) { cell($0) } }
            Spacer(minLength: 4)
            HStack(spacing: 4) { ForEach(QuickIntervals.presets, id: \.name) { preset($0.name, $0.timer) } }
            Spacer(minLength: 4)
            if !isSmall {
                Text(timer.isDone ? "All rounds done" : "\(clockText(plan.seconds)) in total").font(.flexFootnote)
                    .foregroundStyle(timer.isDone ? Theme.accentText : Theme.textSecondary).lineLimit(1)
                Spacer(minLength: 4)
            }
            MainButton(title: "Start", spoken: "Start the timer", isShown: true) { timer.start(plan) }
        }
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .crownSteps(isOn: true) { change(picked, by: $0) }
        .padding(.top, isSmall ? 4 : 0) // clear of the back button
        .modifier(TallTimer())
    }

    private func change(_ field: Field, by steps: Int) {
        let next = switch field {
        case .work: QuickIntervals(work: work + steps * 5, rest: rest, rounds: rounds)
        case .rest: QuickIntervals(work: work, rest: rest + steps * 5, rounds: rounds)
        case .rounds: QuickIntervals(work: work, rest: rest, rounds: rounds + steps)
        }
        set(next)
    }

    private func set(_ plan: QuickIntervals) { (work, rest, rounds) = (plan.work, plan.rest, plan.rounds) }

    private func value(_ field: Field) -> String {
        func time(_ seconds: Int) -> String { seconds < 60 ? "\(seconds)" : clockText(seconds) }
        return switch field {
        case .work: time(plan.work)
        case .rest: time(plan.rest)
        case .rounds: "\(plan.rounds)"
        }
    }

    private func cell(_ field: Field) -> some View {
        let isPicked = field == picked
        return Button { picked = field } label: {
            VStack(spacing: 0) {
                Text(value(field)).font(.custom("InstrumentSerif-Regular", fixedSize: isSmall ? 30 : 34)).foregroundStyle(isPicked ? Theme.accentText : Theme.text)
                    .minimumScaleFactor(0.5).frame(height: isSmall ? 28 : 34)
                Text(field.rawValue).font(.flexCaption).foregroundStyle(Theme.textSecondary)
            }
            .lineLimit(1)
            .padding(.vertical, isSmall ? 3 : 5)
            .padding(.horizontal, 2)
            .frame(maxWidth: .infinity)
            .background(Theme.surface, in: .rect(cornerRadius: 12))
            .overlay { RoundedRectangle(cornerRadius: 12).strokeBorder(Theme.accent, lineWidth: isPicked ? 2 : 0) }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(field.rawValue)
        .accessibilityValue(field == .rounds ? value(field) : durationText(field == .work ? plan.work : plan.rest))
        .accessibilityAddTraits(isPicked ? .isSelected : [])
        .accessibilityAdjustableAction { change(field, by: $0 == .increment ? 1 : -1) }
    }

    private func preset(_ name: String, _ timer: QuickIntervals) -> some View {
        let isOn = timer == plan
        return Button { set(timer) } label: {
            Text(name).font(.flexFootnote.weight(.medium)).lineLimit(1).minimumScaleFactor(0.7)
                .foregroundStyle(isOn ? Theme.background : Theme.text)
                .padding(.horizontal, 4)
                .frame(maxWidth: .infinity, minHeight: 32)
                .background(isOn ? Theme.text : Theme.surfaceRaised, in: .rect(cornerRadius: 10))
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

// MARK: Sprints

private struct SprintTool: View {
    let timer: QuickTimer

    var body: some View {
        if let clock = timer.sprints.clock {
            // The first date is long ago, or the page would be given the start before it comes.
            TimelineView(.explicit([.distantPast, clock.start])) { context in
                if clock.untilStart(at: max(context.date, .now)) != nil {
                    CountInPage(effort: clock, isCalm: false) { timer.stopSprint(at: .now) }
                } else {
                    page(title: "Sprint", isRunning: true) { size in
                        LiveClock(start: clock.start, isPrecise: true, size: size, spoken: "Time") { _ in Theme.accentText } text: { date, isDimmed in
                            stopwatch(clock.elapsed(at: date), isDimmed: isDimmed)
                        }
                    }
                    .background { Edge() }
                }
            }
            .modifier(TallTimer())
        } else {
            let last = timer.sprints.times.last
            page(title: last == nil ? "Ready" : "Sprint \(timer.sprints.times.count)", isRunning: false) { size in
                SteadyNumber(text: last.map(BestEffort.text) ?? "0.0", font: .custom("InstrumentSerif-Regular", fixedSize: size))
                    .fixedSize().frame(height: size * 0.92)
            }
            .modifier(TallTimer())
        }
    }

    private func page(title: String, isRunning: Bool, @ViewBuilder clock: @escaping (CGFloat) -> some View) -> some View {
        GeometryReader { page in
            VStack(spacing: 0) {
                HStack(spacing: 5) {
                    Image(systemName: "figure.run").accessibilityHidden(true)
                    Text(title)
                }
                .font(.flexHeadline).foregroundStyle(isRunning ? Theme.accentText : Theme.textSecondary)
                Spacer(minLength: 0)
                clock(min(page.size.width * 0.46, page.size.height * 0.42))
                Spacer(minLength: 2)
                note(isRunning)
                Spacer(minLength: 4)
                MainButton(title: isRunning ? "Stop" : "Start", spoken: isRunning ? "Stop the sprint" : "Start a sprint", isShown: true) {
                    if isRunning { timer.stopSprint(at: .now) } else { timer.startSprint() }
                }
            }
            .padding(.horizontal, 8)
            .frame(width: page.size.width, height: page.size.height)
        }
    }

    /// The best time and the rest since the last one, or how it works.
    @ViewBuilder
    private func note(_ isRunning: Bool) -> some View {
        let sprints = timer.sprints
        HStack(spacing: 8) {
            if let best = sprints.best, sprints.times.count > 1 || isRunning {
                Label(BestEffort.text(best), systemImage: "trophy.fill").foregroundStyle(Theme.accentText).accessibilityLabel("Best, \(BestEffort.text(best))")
            }
            if !isRunning, let end = sprints.lastEnd {
                HStack(spacing: 4) {
                    Text("Rest").foregroundStyle(Theme.infoText)
                    Text(timerInterval: end...end.addingTimeInterval(Double(RestTimer.longestCount)), countsDown: false).monospacedDigit().foregroundStyle(Theme.text)
                }
                .accessibilityElement(children: .combine)
            }
            if sprints.times.isEmpty, !isRunning { Text("3, 2, 1, then run").foregroundStyle(Theme.textSecondary) }
        }
        .font(.flexSubheadlineMedium)
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .frame(height: 20)
    }
}

/// These pages have no dots at the bottom, so they may use that room.
private struct TallTimer: ViewModifier {
    func body(content: Content) -> some View {
        let height = WKInterfaceDevice.current().screenBounds.height
        content.modifier(SideRoom()).padding(.bottom, height > 235 ? -26 : height > 205 ? -18 : -12)
    }
}
