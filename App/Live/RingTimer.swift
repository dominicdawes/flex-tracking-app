import FlexCore
import SwiftUI

/// Runs one interval block: a ring that empties, the station, and what is next (S48).
struct RingTimer: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let live: LiveModel
    let run: IntervalRun

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                if let phase = run.current {
                    ZStack(alignment: .topTrailing) {
                        VStack(spacing: 4) {
                            Text(run.type.title).foregroundStyle(Theme.textSecondary)
                            if let progress { Text(progress).font(.flexTitle).monospacedDigit().foregroundStyle(Theme.text) }
                        }
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 48)
                        .frame(maxWidth: .infinity)
                        Button { live.isMuted.toggle() } label: {
                            Image(systemName: live.isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill")
                                .foregroundStyle(Theme.text)
                                .frame(width: 44, height: 44)
                                .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(live.isMuted ? "Turn sound on" : "Mute")
                    }
                    clock(phase)
                    ZStack { station(phase).frame(maxWidth: .infinity).id(run.index).transition(SetTurn.transition(reduceMotion)) }
                        .animation(SetTurn.animation(reduceMotion), value: run.index)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(16)
        }
        .screenBackground { buttons }
    }

    private var progress: String? {
        if run.type == .amrap { return "\(roundsDone) \(roundsDone == 1 ? "round" : "rounds") done" }
        return run.round.map { "Round \($0) of \(run.rounds)" }
    }

    private var block: SessionBlock? { live.session.blocks.first { $0.id == run.blockId } }

    private var roundsDone: Int { block?.exercises.map(\.sets.count).min() ?? 0 }

    private func clock(_ phase: RunPhase) -> some View {
        RunningRing(run: run, phase: phase)
    }

    @ViewBuilder
    private func station(_ phase: RunPhase) -> some View {
        VStack(spacing: 12) {
            if phase.kind == .work {
                if run.type == .amrap {
                    ForEach(block?.exercises ?? []) { exercise in
                        let reps = exercise.targets.first.map { live.entry($0.id).reps ?? 0 } ?? 0
                        Text("\(reps) × \(exercise.name)").font(.flexHeadline).foregroundStyle(Theme.text)
                    }
                } else {
                    ForEach(phase.targetIds, id: \.self) { stationRow($0) }
                }
            }
            if let next = run.nextWork {
                Text("\(phase.kind == .work ? "Then" : "Next"): \(names(next))").foregroundStyle(Theme.textSecondary)
            }
        }
        .multilineTextAlignment(.center)
    }

    private func names(_ phase: RunPhase) -> String {
        phase.targetIds.compactMap { live.workout.exercise(ofSet: $0)?.name }.formatted(.list(type: .and))
    }

    @ViewBuilder
    private func stationRow(_ id: UUID) -> some View {
        if let exercise = live.workout.exercise(ofSet: id) {
            let entry = live.entry(id)
            VStack(spacing: 4) {
                Text(exercise.name).font(.flexTitle).foregroundStyle(Theme.text).accessibilityAddTraits(.isHeader)
                if !exercise.goal.isEmpty { Text(exercise.goal).foregroundStyle(Theme.textSecondary) }
                if let watts = live.workout.target(id)?.watts {
                    Text("Hold \(watts) W").foregroundStyle(Theme.accentText)
                }
                if let load = entry.load?.selected { Text("\(load.text) \(load.unit.rawValue)").foregroundStyle(Theme.textSecondary) }
                if let reps = entry.reps {
                    NumberField(name: "\(exercise.name) reps", value: "\(reps)", unit: "reps", font: .flexReps) { change in
                        live.edit(id) { $0.reps = max(0, reps + change) }
                    } onType: { text in
                        if let typed = Int(text), typed <= 10_000 { live.edit(id) { $0.reps = typed } }
                    }
                    .frame(maxWidth: 260)
                } else if let meters = entry.meters {
                    NumberField(name: "\(exercise.name) meters", value: "\(Int(meters))", unit: "meters", font: .flexReps) { change in
                        live.edit(id) { $0.meters = max(0, meters + Double(change) * 10) }
                    } onType: { text in
                        if let typed = Int(text), typed <= 100_000 { live.edit(id) { $0.meters = Double(typed) } }
                    }
                    .frame(maxWidth: 260)
                    Text("meters").font(.flexFootnote).foregroundStyle(Theme.textSecondary).accessibilityHidden(true)
                } else if let calories = entry.calories {
                    NumberField(name: "\(exercise.name) calories", value: "\(calories)", unit: "calories", font: .flexReps) { change in
                        live.edit(id) { $0.calories = max(0, calories + change) }
                    } onType: { text in
                        if let typed = Int(text), typed <= 10_000 { live.edit(id) { $0.calories = typed } }
                    }
                    .frame(maxWidth: 260)
                    Text("calories").font(.flexFootnote).foregroundStyle(Theme.textSecondary).accessibilityHidden(true)
                }
            }
        }
    }

    private var buttons: some View {
        VStack(spacing: 12) {
            if run.type == .amrap, run.current?.kind == .work {
                Button("Round done") { live.addRound() }.buttonStyle(PrimaryButtonStyle())
            } else {
                Button("Done") { live.finishPhase(isDone: true) }.buttonStyle(PrimaryButtonStyle())
            }
            HStack(spacing: 12) {
                Button(live.isPaused ? "Resume" : "Pause") { live.togglePause() }.buttonStyle(SecondaryButtonStyle())
                Button("Skip") { live.finishPhase(isDone: false) }.buttonStyle(SecondaryButtonStyle())
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .padding(16)
    }
}

/// The ring alone, for a timer that is not part of a workout.
struct RunningRing: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let run: IntervalRun
    let phase: RunPhase

    var body: some View {
        // UI tests wait for the screen to be still, so demo data moves once a second too.
        let isStepped = reduceMotion || LaunchOptions.current.usesDemoData
        TimelineView(.animation(minimumInterval: isStepped ? 1 : 0.05, paused: run.isPaused)) { context in
            RingClock(run: run, phase: phase, isPaused: run.isPaused, now: context.date, isStepped: isStepped)
        }
        .containerRelativeFrame(.horizontal) { width, _ in min(width * 0.68, 340) }
        .aspectRatio(1, contentMode: .fit)
    }
}

private struct RingClock: View {
    let run: IntervalRun
    let phase: RunPhase
    let isPaused: Bool
    let now: Date
    let isStepped: Bool

    var body: some View {
        let remaining = run.remaining(at: now)
        let seconds = remaining.map { Int($0.rounded(.up)) } ?? Int(run.elapsed(at: now))
        let part = remaining.flatMap { left in phase.seconds.map { (isStepped ? left.rounded(.up) : left) / Double(max($0, 1)) } } ?? 1
        let isEnding = remaining.map { $0 <= 3 } ?? false
        let color = isEnding ? Theme.warningText : Self.color(phase.kind)
        ZStack {
            Circle().stroke(Theme.surfaceRaised, lineWidth: 14)
            Circle()
                .trim(from: 0, to: min(max(part, 0), 1))
                .stroke(color, style: StrokeStyle(lineWidth: 14, lineCap: .round))
                .rotationEffect(.degrees(-90))
            VStack(spacing: 4) {
                Text(isPaused ? "Paused" : phase.kind.title).font(.flexTitle).foregroundStyle(color)
                SteadyNumber(text: clockText(seconds)).minimumScaleFactor(0.5)
            }
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            .padding(24)
        }
        .padding(7)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(isPaused ? "Paused, \(phase.kind.title)" : phase.kind.title)
        .accessibilityValue(clockText(seconds))
    }

    /// The phase colors in docs/DESIGN.md.
    static func color(_ kind: TimelinePhase.Kind) -> Color {
        switch kind {
        case .work: Theme.accentText
        case .rest, .roundRest: Theme.infoText
        case .startDelay, .warmUp, .coolDown: Theme.textSecondary
        }
    }
}

/// AMRAP: how far the user got into the last round.
struct ExtraRepsSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var reps = 0
    let onSave: (Int) -> Void

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                Text("Reps in the round you did not finish").foregroundStyle(Theme.textSecondary).multilineTextAlignment(.center)
                NumberField(name: "Extra reps", value: "\(reps)", unit: "reps") { reps = max(0, reps + $0) } onType: { text in
                    if let typed = Int(text), typed <= 10_000 { reps = typed }
                }
                Button("Save") {
                    onSave(reps)
                    dismiss()
                }
                .buttonStyle(PrimaryButtonStyle())
            }
            .padding(16)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(ScreenBackground())
            .navigationTitle("Time is up")
            .navigationBarTitleDisplayMode(.inline)
        }
        .flexStyle()
        .presentationDetents([.medium, .large])
    }
}
