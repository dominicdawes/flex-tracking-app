import FlexCore
import SwiftUI

/// The running workout (M5, M6, S32).
struct LiveView: View {
    @Environment(AppModel.self) private var app
    @Bindable var live: LiveModel
    @AppStorage("liveShowsList") private var keepsList = false
    @AppStorage("weightUnit") private var unit = WeightUnit.lb
    @AppStorage(AlertSetting.flash) private var flashes = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var undo: UndoMessage?
    @State private var writesNote = false
    @State private var showsMusic = LaunchOptions.current.detail == .liveMusic
    @State private var adds = false
    @State private var asksToStop = false
    @State private var page: LivePage?
    @State private var removing: SessionExercise?
    /// The exercise on the card. It follows `focusId` with a turn of the card.
    @State private var cardId: UUID?
    @State private var isScrolled = false
    /// -1 is gone to the left, 1 waits on the right.
    @State private var cardPlace = 0.0

    private var showsList: Bool { keepsList || LaunchOptions.current.detail == .liveList }

    var body: some View {
        NavigationStack {
            Group {
                if let run = live.workout.state.run {
                    RingTimer(live: live, run: run)
                } else {
                    sets
                }
            }
            .background(ScreenBackground())
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbar }
        }
        .flexStyle()
        .overlay { if flashes { RestFlash(count: live.restsEnded) } }
        .sheet(isPresented: $live.showsFinish) { FinishView(live: live) }
        .sheet(isPresented: $writesNote) {
            NoteSheet(title: "Workout note", text: live.session.notes) { live.setNotes($0) }
        }
        .sheet(isPresented: $showsMusic) { MusicSheet(music: app.music) }
        .sheet(isPresented: $adds) {
            ExercisePicker { exercise in live.add(exercise, block: Block(quickAdding: exercise.id, last: nil)) }
        }
        .sheet(isPresented: Binding(
            get: { live.askedForExtraReps != nil }, set: { if !$0 { live.askedForExtraReps = nil } }
        )) {
            if let block = live.askedForExtraReps { ExtraRepsSheet { live.addExtraReps($0, to: block) } }
        }
        .sheet(item: $page) { LivePageView(live: live, page: $0) }
        .confirmationDialog(
            "Remove \(removing?.name ?? "exercise")?", isPresented: Binding(get: { removing != nil }, set: { if !$0 { removing = nil } }),
            titleVisibility: .visible, presenting: removing
        ) { exercise in
            Button("Remove exercise", role: .destructive) { live.remove(exercise.id) }
        } message: { exercise in
            Text(exercise.sets.isEmpty ? "Your saved workout stays the same." : "The sets you did are removed too. Your saved workout stays the same.")
        }
        .confirmationDialog("Stop this block?", isPresented: $asksToStop, titleVisibility: .visible) {
            Button("Stop now", role: .destructive) { live.stopRun() }
        } message: {
            Text("What you finished stays.")
        }
        .errorAlert($live.error)
        .quietQuestion(live)
        .shortQuestion(live)
    }

    // MARK: Sets

    private var sets: some View {
        let shown = showsList ? live.workout.exercises : cards
        // One Start for each interval block, on the first exercise in view.
        let starts = Set(live.session.blocks.compactMap { block in shown.first { shown in block.exercises.contains { $0.id == shown.id } }?.id })
        return ScrollViewReader { scroll in
            List {
                CompleteSign(isShown: live.workout.isComplete)
                ForEach(shown) { exercise in
                    ExerciseSection(live: live, exercise: exercise, showsStart: starts.contains(exercise.id), undo: $undo) { opened in
                        if case .remove(let exercise) = opened { removing = exercise } else { page = opened }
                    }
                }
                if live.workout.exercises.isEmpty {
                    Text("No exercises left. Add one, or finish the workout.")
                        .foregroundStyle(Theme.textSecondary)
                        .listRowBackground(Theme.surface)
                }
                Section {
                    if !showsList, live.workout.exercises.count > 1 { previousAndNext }
                    Button("Add exercise") { adds = true }.buttonStyle(SecondaryButtonStyle())
                }
                .listRowInsets(EdgeInsets(top: 6, leading: 0, bottom: 6, trailing: 0))
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
            }
            .listStyle(.insetGrouped)
            .listSectionSpacing(16)
            .environment(\.defaultMinListRowHeight, 0) // for the sign, which waits without a height
            .scrollContentBackground(.hidden)
            .contentMargins(.horizontal, SoftEdge.margin, for: .scrollContent)
            .scrollDismissesKeyboard(.interactively)
            .onScrollGeometryChange(for: Bool.self) { $0.contentOffset.y + $0.contentInsets.top > 8 } action: { _, now in isScrolled = now }
            .opacity(1 - abs(cardPlace))
            .offset(x: reduceMotion ? 0 : cardPlace * 90)
            .task(id: live.focusId) { await turnCard() }
            .onChange(of: live.workout.isComplete) { _, isComplete in
                if isComplete { AccessibilityNotification.Announcement("Workout complete").post() }
            }
            .onChange(of: live.focusId) { _, id in
                if showsList, let id { withAnimation { scroll.scrollTo(id, anchor: .top) } }
            }
        }
        .safeAreaInset(edge: .top, spacing: 0) { header }
        .undoBanner($undo)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if let rest = live.workout.state.rest { RestBar(live: live, rest: rest) }
        }
    }

    private var cards: [SessionExercise] {
        let all = live.workout.exercises
        // The one on the card may have been removed.
        let id = all.contains { $0.id == cardId } ? cardId : live.focusId
        return all.filter { $0.id == id }
    }

    /// The old exercise leaves to the left, and the next one comes from the right. After a set,
    /// the card first stays long enough to see its tick.
    private func turnCard() async {
        let ids = live.workout.exercises.map(\.id)
        guard let next = live.focusId else { return }
        guard !showsList, let old = ids.firstIndex(where: { $0 == cardId }), let new = ids.firstIndex(of: next), old != new else {
            (cardId, cardPlace) = (next, 0)
            return
        }
        // A superset goes back to its first exercise, and that is still a step forward.
        let way = live.recorded != nil || new > old ? 1.0 : -1.0
        do {
            if live.recorded != nil { try await Task.sleep(for: .milliseconds(600)) }
            withAnimation(.easeIn(duration: 0.2)) { cardPlace = -way }
            try await Task.sleep(for: .milliseconds(200))
        } catch { return } // another exercise already, and its own turn goes on from here
        var still = Transaction()
        still.disablesAnimations = true
        withTransaction(still) { (cardId, cardPlace) = (next, way) }
        withAnimation(.easeOut(duration: 0.35)) { cardPlace = 0 }
    }

    private var header: some View {
        let progress = live.workout.progress
        return VStack(spacing: 8) {
            HStack(spacing: 12) {
                ProgressView(value: Double(progress.done), total: Double(max(progress.planned, 1)))
                    .tint(Theme.accent)
                    .accessibilityLabel("Sets done")
                    .accessibilityValue("\(progress.done) of \(progress.planned)")
                Text("\(Int(live.workout.volume(in: unit).rounded()).formatted()) \(unit.rawValue)")
                    .font(.flexFootnote)
                    .monospacedDigit()
                    .foregroundStyle(Theme.textSecondary)
                    .accessibilityLabel("Volume")
                    .accessibilityValue("\(Int(live.workout.volume(in: unit).rounded())) \(unit.rawValue)")
            }
            .opacity(live.recorded == nil ? 1 : 0)
            .frame(minHeight: 24)
            .overlay {
                if let recorded = live.recorded { RecordedLine(recorded: recorded).id(recorded.id).transition(SetTurn.transition(reduceMotion)) }
            }
            .animation(SetTurn.animation(reduceMotion), value: live.recorded)
            .padding(.horizontal, 16)
            ExerciseStrip(items: ExerciseStrip.items(live), focus: live.focusId) { live.focus($0) }
        }
        .padding(.bottom, 8)
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .background(Theme.background)
        .overlay(alignment: .bottom) { SoftEdge(isOn: isScrolled) }
    }

    private var previousAndNext: some View {
        let ids = live.workout.exercises.map(\.id)
        let place = ids.firstIndex { $0 == live.focusId } ?? 0
        return HStack(spacing: 12) {
            Button("Previous") { live.focus(ids[place - 1]) }
                .buttonStyle(SecondaryButtonStyle())
                .disabled(place == 0)
                .opacity(place == 0 ? 0.4 : 1)
            Button("Next") { live.focus(ids[place + 1]) }
                .buttonStyle(SecondaryButtonStyle())
                .disabled(place + 1 >= ids.count)
                .opacity(place + 1 >= ids.count ? 0.4 : 1)
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }

    // MARK: Top bar

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            Button("Minimize workout", systemImage: "chevron.down") { app.showsLive = false }
        }
        ToolbarItem(placement: .principal) {
            VStack(spacing: 0) {
                SlidingTitle(live.session.name).font(.flexSubheadlineMedium).foregroundStyle(Theme.text)
                HStack(spacing: 8) {
                    WorkoutClock(live: live)
                    Pulse(app: app)
                }
            }
            .dynamicTypeSize(...DynamicTypeSize.xLarge)
        }
        ToolbarItem(placement: .topBarTrailing) {
            LiveMenu(
                live: live, isPaused: live.isPaused, isRunning: live.workout.state.run != nil, showsList: showsList,
                keepsList: $keepsList, asksToStop: $asksToStop, writesNote: $writesNote, showsMusic: $showsMusic
            )
        }
        ToolbarItem(placement: .confirmationAction) {
            Button("Finish") { live.askToFinish() }
        }
        ToolbarItemGroup(placement: .keyboard) {
            Spacer()
            Button("Close keyboard", systemImage: "keyboard.chevron.compact.down") { closeKeyboard() }
        }
    }
}

/// Takes the place of the progress bar for a moment, so it covers nothing.
private struct RecordedLine: View {
    let recorded: Recorded

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "checkmark.circle.fill").foregroundStyle(Theme.accentText)
            Text(recorded.title).foregroundStyle(Theme.accentText).fixedSize()
            Text(recorded.exercise).foregroundStyle(Theme.text)
        }
        .font(.flexSubheadlineMedium)
        .lineLimit(1)
        .accessibilityElement(children: .combine)
        .onAppear { AccessibilityNotification.Announcement(recorded.title).post() }
    }
}

/// Only a sign: every planned set is done. Add set, Add exercise and Finish stay as they were.
/// Its row is always in the list, and only folds. A list that gets a new row keeps the old height
/// of a row that is closing, which left an empty space under the last set.
private struct CompleteSign: View {
    let isShown: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Section {
            FoldLayout(progress: isShown ? 1 : 0) {
                HStack(spacing: 10) {
                    Image(systemName: "flag.checkered").accessibilityHidden(true)
                    // VoiceOver still finds hidden text in a row of a list, so a closed sign has none.
                    Text(isShown ? "Workout complete" : " ").contentTransition(.opacity)
                }
                .font(.flexTitle)
                .foregroundStyle(Theme.accentText)
                .frame(maxWidth: .infinity, minHeight: 52)
                .padding(.bottom, 16)
                .accessibilityElement(children: isShown ? .combine : .ignore)
                .accessibilityHidden(!isShown)
            }
            .opacity(isShown ? 1 : 0)
            .clipped()
            .frame(minHeight: 1) // a list does not draw a row without a height
            .animation(reduceMotion ? nil : .easeIn(duration: Fold<EmptyView>.time), value: isShown)
        }
        .listSectionSpacing(0)
        .listRowBackground(Color.clear)
        .listRowSeparator(.hidden)
        .listRowInsets(EdgeInsets())
    }
}

/// On its own, so a new heart rate redraws nothing else (S45).
private struct Pulse: View {
    let app: AppModel

    var body: some View {
        if let pulse = app.pulse {
            Label("\(Int(pulse.bpm.rounded()))", systemImage: "heart.fill")
                .font(.flexCaption)
                .monospacedDigit()
                .foregroundStyle(Theme.textSecondary)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Heart rate")
                .accessibilityValue("\(Int(pulse.bpm.rounded())) beats per minute")
        }
    }
}

/// Gets plain values, so it is drawn again only when one of its items changes.
/// A menu that is rebuilt while it is open can lose a tap.
private struct LiveMenu: View {
    let live: LiveModel
    let isPaused: Bool
    let isRunning: Bool
    let showsList: Bool
    @Binding var keepsList: Bool
    @Binding var asksToStop: Bool
    @Binding var writesNote: Bool
    @Binding var showsMusic: Bool

    var body: some View {
        Menu("Workout options", systemImage: "ellipsis") {
            Button(isPaused ? "Resume workout" : "Pause workout", systemImage: isPaused ? "play" : "pause") { live.togglePause() }
            if isRunning {
                Button("Stop block", systemImage: "stop") { asksToStop = true }
            } else {
                Button(showsList ? "Show one exercise" : "Show all exercises", systemImage: showsList ? "rectangle" : "list.bullet") { keepsList.toggle() }
            }
            Button("Workout note", systemImage: "note.text") { writesNote = true }
            Button("Music", systemImage: "music.note") { showsMusic = true }
        }
    }
}

/// The time trained, without pauses. Only this view is drawn again each second.
struct WorkoutClock: View {
    let live: LiveModel

    var body: some View {
        TimelineView(.periodic(from: live.session.start, by: 1)) { context in
            let time = clockText(Int(live.workout.elapsed(at: context.date)))
            Text(live.isPaused ? "\(time) · Paused" : time)
                .font(.flexFootnote)
                .monospacedDigit()
                .foregroundStyle(Theme.textSecondary)
                .accessibilityLabel(live.isPaused ? "Workout time, paused" : "Workout time")
                .accessibilityValue(time)
        }
    }
}

/// Numbered circles that fill as sets are done, and jump to an exercise.
private struct ExerciseStrip: View {
    struct Item: Identifiable, Equatable {
        let id: UUID
        let number: Int
        let name: String
        let done: Int
        let planned: Int
    }

    let items: [Item]
    let focus: UUID?
    let onPick: (UUID) -> Void

    @MainActor
    static func items(_ live: LiveModel) -> [Item] {
        live.workout.exercises.enumerated().map { index, exercise in
            Item(id: exercise.id, number: index + 1, name: exercise.name, done: exercise.sets.count, planned: exercise.targets.count)
        }
    }

    var body: some View {
        ScrollViewReader { scroll in
            ScrollView(.horizontal) {
                HStack(spacing: 4) {
                    ForEach(items) { item in
                        Button { onPick(item.id) } label: { circle(item) }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Exercise \(item.number), \(item.name)")
                            .accessibilityValue("\(item.done) of \(item.planned) sets done")
                            .accessibilityAddTraits(item.id == focus ? .isSelected : [])
                    }
                }
                .padding(.horizontal, 12)
            }
            .scrollIndicators(.hidden)
            .onChange(of: focus) { _, id in withAnimation { scroll.scrollTo(id) } }
        }
    }

    private func circle(_ item: Item) -> some View {
        let isFull = item.planned > 0 && item.done >= item.planned
        return Text("\(item.number)")
            .font(.flexSubheadlineMedium)
            .monospacedDigit()
            .foregroundStyle(isFull ? Theme.onAccent : Theme.text)
            .frame(width: 34, height: 34)
            .background(isFull ? Theme.accent : Theme.surfaceRaised, in: .circle)
            .overlay {
                Circle()
                    .trim(from: 0, to: isFull ? 0 : Double(item.done) / Double(max(item.planned, 1)))
                    .stroke(Theme.accentText, lineWidth: 3)
                    .rotationEffect(.degrees(-90))
            }
            .overlay { Circle().strokeBorder(Theme.text, lineWidth: item.id == focus ? 2 : 0).padding(-4) }
            .frame(width: 46, height: 46)
            .contentShape(.rect)
            .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }
}

/// The rest after a set: −15, +15, pause and skip (M12).
private struct RestBar: View {
    let live: LiveModel
    let rest: RestTimer
    @State private var picksRest = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // On its own line, so that a long name has the whole width.
            title.font(.flexFootnote).lineLimit(1).truncationMode(.tail).padding(.trailing, 12)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) {
                    time
                    Spacer(minLength: 0)
                    buttons
                }
                VStack(spacing: 4) {
                    time
                    HStack(spacing: 8) { buttons }
                }
            }
        }
        .padding(.leading, 20)
        .padding(.trailing, 8)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity)
        .floating()
        .padding(.horizontal, 12)
        .padding(.vertical, 4)
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .sheet(isPresented: $picksRest) {
            RestDial(rest: rest, next: live.card.next) { live.setRest($0) }
        }
        .onAppear { if LaunchOptions.current.detail == .liveLimit { picksRest = true } }
    }

    /// "Rest • Up next Hill Sprints"
    private var title: Text {
        let word = Text(rest.isPaused ? "Rest, paused" : "Rest").foregroundStyle(Theme.infoText)
        guard let next = live.workout.upNext else { return word }
        return Text("\(word) \(Text("• Up next \(next.name)").foregroundStyle(Theme.textSecondary))")
    }

    private var time: some View {
        TimelineView(.periodic(from: rest.start, by: 1)) { context in
            Button { picksRest = true } label: {
                SteadyNumber(text: text(at: context.date), font: .flexReps)
                .fixedSize()
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Rest time")
            .accessibilityValue(text(at: context.date))
            .accessibilityHint("Changes the rest")
        }
    }

    private func text(at now: Date) -> String {
        // A little slack, so the clock does not repeat or miss a number.
        clockText(rest.remaining(at: now).map { Int(($0 - 0.05).rounded(.up)) } ?? Int(rest.elapsed(at: now) + 0.05))
    }

    @ViewBuilder
    private var buttons: some View {
        if rest.seconds != nil {
            button("−15", "15 seconds less") { live.addRest(-15) }
            button("+15", "15 seconds more") { live.addRest(15) }
        } else {
            Button { picksRest = true } label: {
                Text("Limit").font(.flexHeadline).foregroundStyle(Theme.text).padding(.horizontal, 16).frame(minHeight: 48).background(Theme.surfaceSelected, in: .capsule)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Set a rest limit")
        }
        Button { live.pauseRest() } label: {
            Image(systemName: rest.isPaused ? "play.fill" : "pause.fill").frame(width: 48, height: 48).background(Theme.surfaceSelected, in: .circle)
        }
        .buttonStyle(.plain)
        .foregroundStyle(Theme.text)
        .accessibilityLabel(rest.isPaused ? "Resume rest" : "Pause rest")
        Button { live.skipRest() } label: {
            Text("Skip")
                .font(.flexHeadline)
                .foregroundStyle(Theme.onAccent)
                .padding(.horizontal, 16)
                .frame(minHeight: 48)
                .background(Theme.accent, in: .capsule)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Skip rest")
    }

    private func button(_ title: String, _ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.flexSubheadlineMedium)
                .monospacedDigit()
                .foregroundStyle(Theme.text)
                .frame(minWidth: 48, minHeight: 48)
                .background(Theme.surfaceSelected, in: .circle)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

/// One slow fade when a rest ends, for loud gyms (S36). Never a strobe.
private struct RestFlash: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let count: Int
    /// The rest the banner is about. Nil hides it.
    @State private var shown: Int?

    var body: some View {
        Group {
            if reduceMotion {
                if shown != nil {
                    Text("Rest is over")
                        .font(.flexTitle)
                        .foregroundStyle(Theme.onAccent)
                        .frame(maxWidth: .infinity)
                        .padding(16)
                        .background(Theme.accent)
                        .frame(maxHeight: .infinity, alignment: .top)
                }
            } else {
                Theme.accent
                    .ignoresSafeArea()
                    .phaseAnimator([0, 0.7, 0], trigger: count) { view, opacity in
                        view.opacity(opacity)
                    } animation: { _ in .easeInOut(duration: 0.8) }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        // Not when the screen opens again, and a new rest gets its full 4 seconds.
        .onChange(of: count) { _, new in shown = new }
        .task(id: shown) {
            guard shown != nil else { return }
            try? await Task.sleep(for: .seconds(4))
            if !Task.isCancelled { shown = nil }
        }
    }
}

/// Above the tab bar while the workout is minimized. Tap it to go back.
struct LiveBanner: View {
    @Environment(AppModel.self) private var app
    let live: LiveModel

    var body: some View {
        Button { app.showsLive = true } label: {
            HStack(spacing: 12) {
                Image(systemName: live.isPaused ? "pause.circle.fill" : "figure.strengthtraining.traditional")
                    .foregroundStyle(Theme.accentText)
                    .accessibilityHidden(true)
                SlidingTitle(live.session.name).font(.flexHeadline).foregroundStyle(Theme.text)
                Spacer(minLength: 0)
                WorkoutClock(live: live)
                Image(systemName: "chevron.up").foregroundStyle(Theme.textSecondary).accessibilityHidden(true)
            }
            .padding(.horizontal, 20)
            .frame(minHeight: 52)
            .floating(cornerRadius: 26)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .accessibilityLabel("Back to \(live.session.name)")
    }
}
