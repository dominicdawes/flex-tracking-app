import FlexCore
import SwiftUI

/// The running workout on three pages: buttons on the left, so a sleeve cannot
/// press them, the current set or timer in the middle, and every exercise on the right.
struct WatchLiveView: View {
    enum Page: Hashable { case controls, main, exercises }

    @Environment(WatchModel.self) private var model
    @Bindable var live: LiveModel
    @State private var page = Page.main

    var body: some View {
        NavigationStack {
            TabView(selection: $page) {
                ControlsPage(live: live) { page = .main }.modifier(SideRoom()).tag(Page.controls)
                MainPage(live: live, isShown: page == .main && !live.showsFinish).modifier(TallPage()).tag(Page.main)
                ExercisesPage(live: live) { page = .main }.modifier(SideRoom()).tag(Page.exercises)
            }
            .tabViewStyle(.page)
            .toolbar { ToolbarItem(placement: .topBarLeading) { PulseLabel() } }
        }
        .sheet(isPresented: $live.showsFinish) { WatchSheet(close: "Keep training") { WatchFinishView(live: live).modifier(SideRoom()) } }
        .sheet(isPresented: Binding(get: { live.askedForExtraReps != nil }, set: { if !$0 { live.askedForExtraReps = nil } })) {
            WatchSheet(close: "Close") {
                ExtraRepsView { reps in if let id = live.askedForExtraReps { live.addExtraReps(reps, to: id) } }
            }
        }
        .errorAlert($live.error)
        .quietQuestion(live)
        .shortQuestion(live)
        .emptyQuestion(live)
        .environment(\.turnPage, TurnPage(page: $page))
        .onChange(of: live.workout.state.rest?.setId) { if live.workout.state.rest != nil { page = .main } }
        .onChange(of: live.workout.state.effort?.setId) { if live.workout.state.effort != nil { page = .main } }
        .task {
            switch LaunchOptions.current.watchScreen {
            case .controls: page = .controls
            case .exercises: page = .exercises
            case .finish: live.showsFinish = true
            default: break
            }
        }
    }
}

/// Comes from the right and fades in. One that leaves goes out to the left before the next one
/// comes. A SwiftUI transition does nothing on a page of a `TabView` on the Watch.
private struct SlideIn: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Not for the first page, which is there when the workout opens.
    let isOn: Bool
    let leaves: Bool
    /// 1 is out on the right, 0 is here, -1 is gone to the left.
    @State private var place: Double

    init(isOn: Bool, leaves: Bool) {
        (self.isOn, self.leaves) = (isOn, leaves)
        _place = State(initialValue: isOn ? 1 : 0)
    }

    func body(content: Content) -> some View {
        GeometryReader { page in
            content
                .frame(width: page.size.width, height: page.size.height)
                .opacity(1 - abs(place))
                .offset(x: reduceMotion ? 0 : place * page.size.width * 0.6)
        }
        .task {
            guard isOn else { return }
            withAnimation(.easeOut(duration: SetTurn.seconds)) { place = 0 }
            guard leaves else { return }
            try? await Task.sleep(for: Recorded.time - .milliseconds(250))
            if !Task.isCancelled { withAnimation(.easeIn(duration: 0.25)) { place = -1 } }
        }
    }
}

/// Whatever comes next: a timer, a set, or the end.
private struct MainPage: View {
    let live: LiveModel
    let isShown: Bool
    @State private var settled: Key?

    /// A new one turns the page.
    private enum Key: Hashable {
        case recorded(UUID), run(UUID, Int), rest(UUID), set(UUID), end
    }

    private var key: Key {
        let state = live.workout.state
        if let recorded = live.recorded { return .recorded(recorded.id) }
        if let run = state.run { return .run(run.blockId, run.index) }
        if let effort = state.effort { return .set(effort.setId) } // the same page as before its Start
        if let rest = state.rest { return .rest(rest.setId) }
        return state.currentSetId.map(Key.set) ?? .end
    }

    var body: some View {
        let key = key, isStill = settled == nil || settled == key
        ZStack {
            page(isShown: isShown && isStill)
                .modifier(SlideIn(isOn: settled != nil, leaves: live.recorded != nil))
                .id(key)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        // The second half of a double tap must not press a button that slides in.
        .allowsHitTesting(isStill)
        .task(id: key) {
            if settled != nil { try? await Task.sleep(for: .seconds(SetTurn.seconds)) }
            if !Task.isCancelled { settled = key }
        }
    }

    @ViewBuilder
    private func page(isShown: Bool) -> some View {
        let state = live.workout.state
        if let recorded = live.recorded {
            RecordedPage(recorded: recorded)
        } else if let run = state.run {
            IntervalPage(live: live, run: run, isShown: isShown)
        } else if let effort = state.effort {
            EffortPage(live: live, effort: effort, isShown: isShown)
        } else if let rest = state.rest {
            RestPages(live: live, rest: rest, isShown: isShown).id(rest.setId)
        } else if let id = state.currentSetId, let exercise = live.workout.exercise(ofSet: id) {
            if let block = live.workout.block(of: exercise.id), block.type.isInterval {
                BlockStart(live: live, block: block, isShown: isShown)
            } else if live.face(ofSet: id) != .lifting {
                ReadyPage(live: live, exercise: exercise, setId: id, isShown: isShown)
            } else {
                SetPage(live: live, exercise: exercise, setId: id, isShown: isShown)
            }
        } else {
            VStack(spacing: 12) {
                Text("Every set is done").font(.flexTitle).foregroundStyle(Theme.text).multilineTextAlignment(.center)
                MainButton(title: "Finish", isShown: isShown) { live.askToFinish() }
            }
            .padding(.horizontal, 8)
        }
    }
}

/// The tick after Done, before the rest or the next exercise.
private struct RecordedPage: View {
    let recorded: Recorded

    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: "checkmark.circle.fill").font(.system(size: 44, weight: .semibold)).foregroundStyle(Theme.accentText)
            Text(recorded.title).font(.flexTitle).foregroundStyle(Theme.text).minimumScaleFactor(0.7)
            VStack(spacing: 2) {
                Text(recorded.exercise)
                Text(recorded.detail)
            }
            .font(.flexFootnote).foregroundStyle(Theme.textSecondary)
        }
        .lineLimit(1)
        .padding(.horizontal, 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityElement(children: .combine)
        .onAppear { AccessibilityNotification.Announcement(recorded.title).post() }
    }
}

/// One set: tap a number, turn the Crown, then Done.
private struct SetPage: View {
    @Environment(WatchModel.self) private var model
    @AppStorage("effortScale") private var scale = EffortScale.rpe
    let live: LiveModel
    let exercise: SessionExercise
    let setId: UUID
    let isShown: Bool
    @State private var picked: SetField?

    var body: some View {
        if let item = LiveSet.all(of: exercise, in: live).first(where: { $0.id == setId }) {
            let fields = SetField.fields(of: item.entry, measure: item.measure, kind: item.setup.kind, scale: scale)
            let field = picked.flatMap { fields.contains($0) ? $0 : nil } ?? fields[0]
            VStack(spacing: 4) {
                VStack(spacing: 0) {
                    SlidingTitle(exercise.name).font(.flexHeadline).foregroundStyle(Theme.text)
                        .accessibilityAddTraits(.isHeader)
                    Text(title(item)).font(.flexFootnote).foregroundStyle(Theme.textSecondary)
                }
                .multilineTextAlignment(.center)
                .frame(maxHeight: .infinity)
                HStack(spacing: 4) {
                    ForEach(fields, id: \.self) { each in
                        NumberCell(field: each, item: item, scale: scale, isPicked: each == field && !model.isLocked) {
                            picked = each
                        } onStep: { live.turn(each, of: setId, by: $0) }
                    }
                }
                .disabled(model.isLocked)
                .crownSteps(isOn: isShown && !model.isLocked, isFast: field != .effort, swipes: false) { live.turn(field, of: setId, by: $0) }
                MainButton(title: "Done", spoken: "Mark \(item.name.lowercased()) done", isShown: isShown) { live.toggleDone(setId) }
            }
            .padding(.horizontal, 4)
            // A new set starts with its weight again.
            .onChange(of: setId) { picked = nil }
        }
    }

    /// "Set 2 of 4", or "Warm-up 1"
    private func title(_ item: LiveSet) -> String {
        let text = item.entry.type == .working ? "\(item.name) of \(exercise.targets.count { $0.type == .working })" : item.name
        return model.isLocked ? "\(text) · Crown locked" : text
    }
}

private struct NumberCell: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let field: SetField
    let item: LiveSet
    let scale: EffortScale
    let isPicked: Bool
    let onPick: () -> Void
    let onStep: (Int) -> Void

    var body: some View {
        Button(action: onPick) {
            VStack(spacing: 0) {
                Text(value)
                    .font(.custom("InstrumentSerif-Regular", size: field == .effort ? 30 : 42, relativeTo: .title))
                    .foregroundStyle(isPicked ? Theme.accentText : Theme.text)
                    .contentTransition(reduceMotion ? .identity : .numericText())
                    .animation(reduceMotion ? nil : .snappy(duration: 0.2), value: value)
                    .minimumScaleFactor(0.5)
                    .fixedSize(horizontal: false, vertical: true) // shrinks for the width only
                    .frame(height: 38)
                    .offset(y: 2)
                Text(unit).font(.flexCaption).foregroundStyle(Theme.textSecondary).minimumScaleFactor(0.8).frame(height: 16)
            }
            .lineLimit(1)
            .dynamicTypeSize(...DynamicTypeSize.xLarge)
            .padding(.horizontal, 4)
            .padding(.vertical, 2)
            .frame(maxWidth: .infinity)
            .background(Theme.surface, in: .rect(cornerRadius: 12))
            .overlay { RoundedRectangle(cornerRadius: 12).strokeBorder(Theme.accent, lineWidth: isPicked ? 2 : 0) }
        }
        .buttonStyle(.plain)
        .swipeSteps(isOn: isPicked, isFast: field != .effort, onStep: onStep)
        .accessibilityLabel("\(item.name) \(name)")
        .accessibilityValue(field == .effort && item.entry.rpe == nil ? "Not rated" : "\(value) \(unit)")
        .accessibilityAddTraits(isPicked ? .isSelected : [])
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: onStep(1)
            case .decrement: onStep(-1)
            @unknown default: break
            }
        }
    }

    private var name: String { field == .effort ? "effort" : field.rawValue }

    private var value: String {
        switch field {
        case .weight: item.entry.load?.selected.text ?? "0"
        case .reps: item.entry.rightReps.map { "\(item.entry.reps ?? 0)+\($0)" } ?? "\(item.entry.reps ?? 0)"
        case .seconds: "\(item.entry.seconds ?? 0)"
        case .meters: "\(Int(item.entry.meters ?? 0))"
        case .calories: "\(item.entry.calories ?? 0)"
        case .watts: "\(item.entry.watts ?? 0)"
        case .effort: item.entry.rpe.map(scale.short) ?? "–"
        }
    }

    private var unit: String {
        switch field {
        case .weight: item.setup.kind == .dumbbell && item.setup.hands > 1 ? "\(item.setup.unit.rawValue) each" : item.setup.unit.rawValue
        case .reps: "reps"
        case .seconds: "sec"
        case .meters: "m"
        case .calories: "cal"
        case .watts: "watts"
        case .effort: scale == .rir ? "RIR" : "RPE"
        }
    }
}

/// A little slack, so the clock does not repeat or miss a number.
private func wholeSeconds(left: TimeInterval?, elapsed: TimeInterval) -> Int {
    left.map { Int(($0 - 0.05).rounded(.up)) } ?? Int(elapsed + 0.05)
}

/// A circuit or interval block. Hard and easy parts of a bike show the watts to hold.
private struct IntervalPage: View {
    let live: LiveModel
    let run: IntervalRun
    let isShown: Bool

    var body: some View {
        if let phase = run.current {
            let isRest = phase.kind == .rest || phase.kind == .roundRest
            if isRest, let id = run.lastWork?.targetIds.first, run.lastWork?.targetIds.count == 1, live.asksForResult(id) {
                ResultPage(
                    live: live, setId: id, title: title(phase), isShown: isShown, start: run.phaseStart,
                    clock: { clockText(wholeSeconds(left: run.remaining(at: $0), elapsed: run.elapsed(at: $0))) },
                    part: { date in run.remaining(at: date).map { 1 - $0 / Double(max(phase.seconds ?? 1, 1)) } ?? 0 }
                ) {}
                .id(id)
            } else {
                PhasePage(
                    togglePause: live.togglePause, title: title(phase), color: phase.kind.color, start: run.phaseStart, isPaused: run.isPaused, seconds: phase.seconds,
                    watts: watts(phase), note: note(phase), done: done, total: run.type == .amrap ? 1 : run.rounds,
                    button: button, isMain: isMain, isShown: isShown,
                    left: { run.remaining(at: $0) }, elapsed: { run.elapsed(at: $0) }
                )
            }
        }
    }

    /// Only phases that wait for the user have a main button. Timed ones move on by themselves.
    private var isMain: Bool { run.current?.seconds == nil || (run.type == .amrap && run.current?.kind == .work) }

    private var button: (title: String, action: () -> Void) {
        if run.type == .amrap, run.current?.kind == .work { return ("Round done", { live.addRound() }) }
        return isMain ? ("Done", { live.finishPhase(isDone: true) }) : ("Skip", { live.finishPhase(isDone: false) })
    }

    private func target(_ phase: RunPhase?) -> SetTarget? { phase?.targetIds.first.flatMap(live.workout.target) }

    /// "Hard" and "Easy" when the plan says how hard, or "Work" and "Rest".
    private func title(_ phase: RunPhase) -> String {
        switch phase.kind {
        case .work where target(phase)?.watts != nil: "Hard"
        case .rest where target(run.lastWork)?.easyWatts != nil: "Easy"
        default: phase.kind.title
        }
    }

    private func watts(_ phase: RunPhase) -> Int? {
        switch phase.kind {
        case .work: target(phase)?.watts
        case .rest: target(run.lastWork)?.easyWatts
        default: nil
        }
    }

    /// "Then easy, 120 W", "Fan Bike" or "Next: Plank"
    private func note(_ phase: RunPhase) -> String? {
        if run.type == .amrap, phase.kind == .work {
            let done = live.session.blocks.first { $0.id == run.blockId }?.exercises.map(\.sets.count).min() ?? 0
            return "\(done) \(done == 1 ? "round" : "rounds") done"
        }
        if phase.kind == .work, let easy = target(phase)?.easyWatts { return "Then easy, \(easy) W" }
        if phase.kind == .rest, target(run.lastWork)?.easyWatts != nil, let hard = target(run.nextWork)?.watts { return "Then hard, \(hard) W" }
        let isWork = phase.kind == .work, ids = (isWork ? phase : run.nextWork)?.targetIds ?? []
        let names = ids.compactMap { live.workout.exercise(ofSet: $0)?.name }.formatted(.list(type: .and))
        return names.isEmpty ? nil : isWork ? names : "Next: \(names)"
    }

    private var done: Int {
        guard let round = run.round else { return 0 }
        return run.current?.kind == .coolDown ? run.rounds : round - 1
    }
}

/// Pause, Skip, Lock and Finish.
private struct ControlsPage: View {
    @Environment(WatchModel.self) private var model
    @AppStorage(AlertSetting.autoStart) private var autoStarts = false
    let live: LiveModel
    let onClose: () -> Void

    /// The color says what a button does before the word is read. Symbols and words say it too.
    private enum Look {
        /// Ends the workout well, or goes on.
        case go
        /// Stands still.
        case hold
        /// The rest and the clock.
        case time
        /// Throws something away.
        case stop
        case plain

        var fill: Color {
            switch self {
            case .plain: Theme.surfaceSelected
            default: ink.opacity(0.22)
            }
        }

        var ink: Color {
            switch self {
            case .go: Theme.accentText
            case .hold: Theme.warningText
            case .time: Theme.infoText
            case .stop: Theme.errorText
            case .plain: Theme.text
            }
        }
    }

    private struct Control: Identifiable {
        let id: String
        let symbol: String
        var look = Look.plain
        let action: () -> Void
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 8) {
                TimelineView(.periodic(from: live.session.start, by: 1)) { context in
                    let time = clockText(Int(live.workout.elapsed(at: context.date)))
                    Text(live.isPaused ? "\(time) · Paused" : time).font(.flexHeadline).monospacedDigit().foregroundStyle(Theme.text)
                        .accessibilityLabel(live.isPaused ? "Workout time, paused" : "Workout time")
                        .accessibilityValue(time)
                }
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                    ForEach(controls) { control in
                        Button(action: control.action) {
                            VStack(spacing: 2) {
                                Image(systemName: control.symbol).font(.system(size: 21, weight: .bold)).foregroundStyle(control.look.ink)
                                    .frame(maxWidth: .infinity, minHeight: 44)
                                    .background(control.look.fill, in: .capsule)
                                Text(control.id).font(.flexFootnote).foregroundStyle(Theme.text).lineLimit(1).minimumScaleFactor(0.7)
                            }
                            .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(control.id)
                    }
                }
            }
            .padding(.horizontal, 4)
        }
    }

    private var controls: [Control] {
        var all = [Control(id: live.isPaused ? "Resume" : "Pause", symbol: live.isPaused ? "play.fill" : "pause.fill", look: .hold) {
            live.togglePause()
            if !live.isPaused { onClose() }
        }, Control(id: "Finish", symbol: "checkmark", look: .go) { live.askToFinish() }]
        if live.workout.state.run != nil {
            all.append(Control(id: "Skip", symbol: "forward.end.fill", look: .time) {
                live.finishPhase(isDone: false)
                onClose()
            })
        } else if live.workout.state.effort != nil {
            all.append(Control(id: "Stop, no log", symbol: "xmark", look: .stop) {
                live.cancelEffort()
                onClose()
            })
        } else if live.workout.state.rest != nil {
            all.append(Control(id: "Skip rest", symbol: "forward.end.fill", look: .time) {
                live.skipRest()
                onClose()
            })
        }
        all.append(Control(id: model.isLocked ? "Unlock" : "Lock", symbol: model.isLocked ? "lock.open.fill" : "lock.fill") {
            model.isLocked.toggle()
            onClose()
        })
        if live.workout.state.run != nil {
            all.append(Control(id: "Done early", symbol: "checkmark.circle", look: .go) {
                live.finishPhase(isDone: true)
                onClose()
            })
            all.append(Control(id: "Stop block", symbol: "stop.fill", look: .stop) {
                live.stopRun()
                onClose()
            })
        } else if live.workout.state.rest?.seconds != nil {
            all.append(Control(id: "−15 s", symbol: "gobackward.15", look: .time) { live.addRest(-15) })
            all.append(Control(id: "+15 s", symbol: "goforward.15", look: .time) { live.addRest(15) })
        }
        if live.workout.state.run == nil, live.workout.state.effort == nil { all += roundControls }
        return all
    }

    /// One round more or fewer, the last sprint again, and rounds that start by themselves.
    private var roundControls: [Control] {
        guard let id = live.workout.state.currentSetId, let exercise = live.workout.exercise(ofSet: id),
              let block = live.workout.block(of: exercise.id), !block.type.isInterval else { return [] }
        let isLifting = live.face(ofSet: id) == .lifting, word = isLifting ? "set" : "round"
        var all: [Control] = []
        if !isLifting, let last = live.workout.lastDone, live.face(ofSet: last.id) != .lifting, exercise.targets.contains(where: { $0.id == last.id }) {
            all.append(Control(id: "Redo last", symbol: "arrow.counterclockwise") {
                live.redo(last.id)
                onClose()
            })
        }
        all.append(Control(id: "Add \(word)", symbol: "plus") { live.addSet(to: exercise.id) })
        if exercise.targets.count - exercise.sets.count > 1 {
            all.append(Control(id: "Drop \(word)", symbol: "minus") { live.dropSet(of: exercise.id) })
        }
        if !isLifting {
            all.append(Control(id: autoStarts ? "Auto start on" : "Auto start off", symbol: "repeat", look: autoStarts ? .go : .plain) {
                autoStarts.toggle()
            })
        }
        return all
    }
}

/// Every exercise and how far it is. A tap goes to its next open set.
private struct ExercisesPage: View {
    let live: LiveModel
    let onPick: () -> Void

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 4) {
                if let last = live.workout.lastDone, live.workout.state.run == nil, live.workout.state.effort == nil {
                    Button("Undo last set", systemImage: "arrow.uturn.backward") {
                        live.toggleDone(last.id)
                        onPick()
                    }
                    .buttonStyle(WatchSecondaryStyle())
                }
                ForEach(live.workout.exercises) { exercise in
                    let isDone = exercise.sets.count >= exercise.targets.count
                    Button {
                        live.focus(exercise.id)
                        if live.workout.state.rest != nil { live.skipRest() }
                        onPick()
                    } label: {
                        HStack(spacing: 8) {
                            VStack(alignment: .leading, spacing: 0) {
                                Text(exercise.name).font(.flexSubheadlineMedium).foregroundStyle(isDone ? Theme.textSecondary : Theme.text).lineLimit(2)
                                Text("\(exercise.sets.count) of \(exercise.targets.count) sets").font(.flexFootnote).foregroundStyle(Theme.textSecondary)
                                if let reason = exercise.reason { Text(reason).font(.flexCaption).foregroundStyle(Theme.accentText) }
                            }
                            Spacer(minLength: 0)
                            if isDone { Image(systemName: "checkmark").foregroundStyle(Theme.accentText).accessibilityHidden(true) }
                        }
                        .watchCard()
                    }
                    .buttonStyle(.plain)
                    .disabled(isDone || live.workout.state.run != nil || live.workout.state.effort != nil)
                }
            }
            .padding(.horizontal, 4)
        }
    }
}

/// What was done, how hard it felt, then Save.
private struct WatchFinishView: View {
    @Environment(WatchModel.self) private var model
    @AppStorage("weightUnit") private var unit = WeightUnit.lb
    @AppStorage("effortScale") private var scale = EffortScale.rpe
    let live: LiveModel
    @State private var rpe: Double?
    @State private var asksToDiscard = false
    @State private var opened = Date()

    var body: some View {
        let done = live.workout.progress.done
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                Text("Workout \(Text(done == 0 ? "empty" : "done").font(.custom("InstrumentSerif-Italic", size: 28, relativeTo: .title2)))")
                    .font(.custom("InstrumentSerif-Regular", size: 28, relativeTo: .title2))
                    .foregroundStyle(Theme.text)
                    .accessibilityAddTraits(.isHeader)
                fact("Time", clockText(Int(live.workout.elapsed(at: live.endsAt ?? opened))))
                if live.endsAt != nil { Text("Up to your last set").font(.flexFootnote).foregroundStyle(Theme.textSecondary) }
                fact("Sets", "\(done)")
                fact("Volume", "\(Int(live.workout.volume(in: unit).rounded()).formatted()) \(unit.rawValue)")
                if let whole = model.heart?.whole { fact("Heart rate", "\(whole.average) bpm") }
                if done > 0, scale != .hidden {
                    HStack(spacing: 8) {
                        step("minus", "Easier", by: -1)
                        EffortChip(scale: .rpe, rpe: rpe, empty: "Effort").frame(maxWidth: .infinity)
                        step("plus", "Harder", by: 1)
                    }
                }
                Button("Save") { live.finish(rpe: rpe, notes: live.session.notes) }
                    .buttonStyle(WatchPrimaryStyle())
                    .disabled(done == 0)
                    .accessibilityLabel("Save workout")
                Button("Discard", role: .destructive) { asksToDiscard = true }
                    .buttonStyle(.plain)
                    .foregroundStyle(Theme.errorText)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .accessibilityLabel("Discard workout")
            }
            .padding(.horizontal, 4)
        }
        .flexStyle()
        .confirmationDialog("Discard this workout?", isPresented: $asksToDiscard, titleVisibility: .visible) {
            Button("Discard for good", role: .destructive) { live.discard() }
        } message: {
            Text(done == 0 ? "Nothing was logged." : "Its \(done) logged \(done == 1 ? "set is" : "sets are") deleted. This cannot be undone.")
        }
        .onAppear { opened = .now }
    }

    private func fact(_ name: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(name).foregroundStyle(Theme.textSecondary)
            Spacer(minLength: 4)
            Text(value).monospacedDigit().foregroundStyle(Theme.text)
        }
        .font(.flexSubheadlineMedium)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(name)
        .accessibilityValue(value)
    }

    private func step(_ symbol: String, _ label: String, by steps: Int) -> some View {
        Button { rpe = Effort.turning(rpe, by: steps) } label: {
            Image(systemName: symbol).foregroundStyle(Theme.text).frame(width: 40, height: 40).background(Theme.surfaceRaised, in: .circle)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

/// AMRAP: how far the user got into the last round.
private struct ExtraRepsView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var reps = 0
    let onSave: (Int) -> Void

    var body: some View {
        VStack(spacing: 8) {
            Text("Reps in the round you did not finish").font(.flexFootnote).foregroundStyle(Theme.textSecondary).multilineTextAlignment(.center)
            Text("\(reps)").font(.flexReps).foregroundStyle(Theme.accentText)
                .frame(maxWidth: .infinity)
                .crownSteps(isOn: true) { reps = max(0, reps + $0) }
                .accessibilityLabel("Extra reps")
                .accessibilityValue("\(reps)")
                .accessibilityAdjustableAction { reps = max(0, reps + ($0 == .increment ? 1 : -1)) }
            Button("Save") {
                onSave(reps)
                dismiss()
            }
            .buttonStyle(WatchPrimaryStyle())
        }
        .flexStyle()
    }
}
