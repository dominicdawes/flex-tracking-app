import FlexCore
import SwiftUI

/// Two small buttons on the Start tab.
struct QuickTimerButtons: View {
    @Environment(\.dynamicTypeSize) private var textSize
    let running: QuickTimer.Tool?
    let onOpen: (QuickTimer.Tool) -> Void

    var body: some View {
        let layout = textSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 12)) : AnyLayout(HStackLayout(spacing: 12))
        layout {
            ForEach(QuickTimer.Tool.allCases) { tool in
                Button { onOpen(tool) } label: {
                    HStack(spacing: 8) {
                        Image(systemName: tool.symbol).foregroundStyle(Theme.accentText).accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 0) {
                            Text(tool.title).font(.flexSubheadlineMedium).foregroundStyle(Theme.text).lineLimit(1).minimumScaleFactor(0.8)
                            if running == tool { Text("Running").font(.flexFootnote).foregroundStyle(Theme.accentText) }
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 14)
                    .frame(minHeight: 52)
                    .background(Theme.surface, in: .rect(cornerRadius: 16))
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(running == tool ? "\(tool.title), running" : tool.title)
                .accessibilityHint("Only a timer. Nothing is logged.")
            }
        }
    }
}

struct QuickTimerView: View {
    @Environment(\.dismiss) private var dismiss
    let timer: QuickTimer
    let tool: QuickTimer.Tool

    var body: some View {
        NavigationStack {
            Group {
                switch tool {
                case .intervals: IntervalTool(timer: timer)
                case .sprints: SprintTool(timer: timer)
                }
            }
            .navigationTitle(tool.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } }
                ToolbarItem(placement: .primaryAction) {
                    Button(timer.isMuted ? "Turn sound on" : "Mute", systemImage: timer.isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill") {
                        timer.isMuted.toggle()
                    }
                }
            }
        }
        .flexStyle()
        // However this closes, no clock goes on behind it.
        .onDisappear { timer.stop() }
    }
}

// MARK: Intervals

private struct IntervalTool: View {
    @AppStorage("quickWork") private var work = 30
    @AppStorage("quickRest") private var rest = 30
    @AppStorage("quickRounds") private var rounds = 8
    let timer: QuickTimer

    private var plan: QuickIntervals { QuickIntervals(work: work, rest: rest, rounds: rounds) }

    var body: some View {
        if let run = timer.run, let phase = run.current { running(run, phase) } else { setup }
    }

    private var setup: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                DisplayTitle(lead: timer.isDone ? "All rounds" : "Set your", accent: timer.isDone ? "done" : "intervals")
                HStack(spacing: 8) {
                    ForEach(QuickIntervals.presets, id: \.name) { preset in
                        let isOn = preset.timer == plan
                        Button {
                            (work, rest, rounds) = (preset.timer.work, preset.timer.rest, preset.timer.rounds)
                        } label: {
                            Text(preset.name)
                                .font(.flexSubheadlineMedium)
                                .foregroundStyle(isOn ? Theme.background : Theme.text)
                                .padding(.horizontal, 14)
                                .frame(minHeight: 44)
                                .background(isOn ? Theme.text : Theme.surfaceRaised, in: .capsule)
                                .contentShape(.capsule)
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(isOn ? .isSelected : [])
                    }
                }
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                VStack(spacing: 16) {
                    ValueStepper(title: "Work", value: durationText(work), range: QuickIntervals.workRange, step: 5, amount: $work)
                    ValueStepper(title: "Rest", value: rest == 0 ? "None" : durationText(rest), range: QuickIntervals.restRange, step: 5, amount: $rest)
                    ValueStepper(title: "Rounds", value: "\(rounds)", range: QuickIntervals.roundRange, step: 1, amount: $rounds)
                }
                .card()
                Text("\(durationText(plan.seconds)) in total. Only a timer: nothing is logged.")
                    .font(.flexFootnote)
                    .foregroundStyle(Theme.textSecondary)
            }
            .padding(16)
        }
        .screenBackground {
            Button("Start") { timer.start(plan) }.buttonStyle(PrimaryButtonStyle()).padding(16).accessibilityIdentifier("startTimer")
        }
    }

    private func running(_ run: IntervalRun, _ phase: RunPhase) -> some View {
        ScrollView {
            VStack(spacing: 24) {
                Text(run.round.map { "Round \($0) of \(run.rounds)" } ?? "").font(.flexTitle).monospacedDigit().foregroundStyle(Theme.text)
                RunningRing(run: run, phase: phase)
                if let next = run.nextWork?.seconds, phase.kind != .work {
                    Text("Next: \(durationText(next)) of work").foregroundStyle(Theme.textSecondary)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(16)
        }
        .screenBackground {
            VStack(spacing: 12) {
                Button(run.isPaused ? "Resume" : "Pause") { timer.togglePause() }.buttonStyle(PrimaryButtonStyle())
                HStack(spacing: 12) {
                    Button("Skip") { timer.skip() }.buttonStyle(SecondaryButtonStyle())
                    Button("Stop") { timer.stop() }.buttonStyle(SecondaryButtonStyle())
                }
            }
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            .padding(16)
        }
    }
}

// MARK: Sprints

private struct SprintTool: View {
    let timer: QuickTimer

    var body: some View {
        let sprints = timer.sprints
        VStack(spacing: 16) {
            SprintClock(clock: sprints.clock, last: sprints.times.last)
                .frame(maxWidth: .infinity)
                .padding(.top, 24)
            if sprints.clock == nil, let end = sprints.lastEnd {
                HStack(spacing: 4) {
                    Text("Rest").foregroundStyle(Theme.infoText)
                    Text(timerInterval: end...end.addingTimeInterval(Double(RestTimer.longestCount)), countsDown: false)
                        .monospacedDigit().foregroundStyle(Theme.textSecondary)
                }
                .accessibilityElement(children: .combine)
            }
            if sprints.clock == nil { times(sprints) } else { Spacer(minLength: 0) }
        }
        .screenBackground { button(sprints.clock) }
    }

    private func times(_ sprints: QuickSprints) -> some View {
        ScrollView {
            VStack(spacing: 0) {
                if sprints.times.isEmpty {
                    Text("Tap Start, wait for 3, 2, 1, then run. A friend taps Stop at the line, or you do. Times go when you clear them, and are not logged.")
                        .foregroundStyle(Theme.textSecondary).multilineTextAlignment(.center).padding(.horizontal, 16)
                } else {
                    ForEach(Array(sprints.times.enumerated().reversed()), id: \.offset) { index, tenths in
                        HStack {
                            Text("Sprint \(index + 1)").foregroundStyle(Theme.textSecondary)
                            Spacer(minLength: 8)
                            if tenths == sprints.best, sprints.times.count > 1 {
                                Label("Best", systemImage: "trophy.fill").font(.flexFootnote).foregroundStyle(Theme.accentText)
                            }
                            Text(BestEffort.text(tenths)).font(.flexHeadline).monospacedDigit().foregroundStyle(Theme.text)
                        }
                        .frame(minHeight: 48)
                        .accessibilityElement(children: .combine)
                        Divider()
                    }
                    Button("Clear times") { timer.clearTimes() }.foregroundStyle(Theme.accentText).frame(minHeight: 48)
                }
            }
            .padding(.horizontal, 16)
        }
    }

    /// While the clock runs, the button is as large as it can be. Nobody aims at full speed.
    private func button(_ clock: EffortTimer?) -> some View {
        Button {
            if clock == nil { timer.startSprint() } else { timer.stopSprint(at: .now) }
        } label: {
            Text(clock == nil ? "Start" : "Stop")
                .font(.flexTitle)
                .foregroundStyle(clock == nil ? Theme.onAccent : Theme.background)
                .frame(maxWidth: .infinity, minHeight: clock == nil ? 64 : 260)
                .background(clock == nil ? Theme.accent : Theme.text, in: .rect(cornerRadius: 32))
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        // The tab behind this screen is called Start too.
        .accessibilityIdentifier(clock == nil ? "startTimer" : "stopTimer")
        .padding(16)
    }
}

/// Only this part is drawn again as time passes.
private struct SprintClock: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let clock: EffortTimer?
    let last: Int?

    private var isStepped: Bool { reduceMotion || LaunchOptions.current.usesDemoData }

    var body: some View {
        TimelineView(.animation(minimumInterval: isStepped ? 1 : 0.05, paused: clock == nil)) { context in
            let wait = clock?.untilStart(at: context.date)
            VStack(spacing: 4) {
                Text(clock == nil ? (last == nil ? "Ready" : "Last sprint") : wait == nil ? "Go" : "Get ready")
                    .font(.flexTitle)
                    .foregroundStyle(clock != nil && wait == nil ? Theme.accentText : Theme.textSecondary)
                SteadyNumber(text: text(wait, at: context.date)).minimumScaleFactor(0.5)
            }
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Sprint clock")
            .accessibilityValue(text(wait, at: context.date))
        }
    }

    private func text(_ wait: TimeInterval?, at now: Date) -> String {
        if let wait { return "\(Int(wait.rounded(.up)))" }
        let tenths = clock.map { Int($0.elapsed(at: now) * 10) } ?? last ?? 0
        return tenths < 600 ? "\(tenths / 10).\(tenths % 10)" : "\(clockText(tenths / 10)).\(tenths % 10)"
    }
}
