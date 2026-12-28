import FlexCore
import SwiftUI

/// Builds a routine one step at a time (S24): name, days, a workout for each
/// day, the week, then finish. Each step is saved, so quitting loses nothing.
struct RoutineFlow: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var draft: RoutineDraft
    @State private var builder: Workout?
    @State private var asksToLeave = false
    @State private var isDone = false
    @State private var error: String?
    @FocusState private var isTyping: Bool

    init(draft: RoutineDraft) {
        _draft = State(initialValue: draft)
    }

    var body: some View {
        content
            .id(stepId)
            .transition(.opacity)
            .safeAreaInset(edge: .top, spacing: 0) { header }
            .screenBackground { bottomButton }
            .flexStyle()
            .fullScreenCover(item: $builder) { workout in
                WorkoutBuilder(workout: Workout(id: workout.id, name: ""), draft: workout) { kept in
                    draft.newWorkout = kept
                    keep()
                } onSave: { saved in
                    change { $0.fill(with: saved.id) }
                }
            }
            .errorAlert($error)
            .onAppear {
                draft.forgetWorkouts(notIn: Set(model.workouts.map(\.id)))
            }
            .task(id: draft) {
                // Typing changes the draft on every key, so wait for a short pause.
                try? await Task.sleep(for: .milliseconds(300))
                if !Task.isCancelled { keep() }
            }
    }

    @ViewBuilder
    private var content: some View {
        switch draft.step {
        case .name: page("Name your", "routine") { nameField }
        case .days: page("Which days do you", "train?") { DayPicker(draft: $draft) }
        case .fill: page("What’s on", "\(Weekday.name(draft.currentDay?.weekday ?? 1))?") { choices }
        case .arrange: RoutineWeek(draft: $draft) { weekday in change { $0.open(weekday: weekday) } }
        case .finish: page("Finish your", "routine") { finish }
        }
    }

    /// A new day is a new page, so it slides in and starts at the top.
    private var stepId: String {
        "\(draft.step.rawValue) \(draft.currentDayId?.uuidString ?? "")"
    }

    private func page(_ lead: String, _ accent: String, @ViewBuilder content: () -> some View) -> some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 24) {
                DisplayTitle(lead: lead, accent: accent)
                content()
            }
            .padding(16)
        }
        .scrollDismissesKeyboard(.interactively)
    }

    // MARK: Steps

    private var nameField: some View {
        TextField("Routine name", text: $draft.routine.name, prompt: Text("Such as Push pull legs"))
            .accessibilityLabel("Routine name") // the prompt would replace it
            .font(.flexTitle)
            .textInputAutocapitalization(.words)
            .submitLabel(.continue)
            .focused($isTyping)
            .onSubmit { change { $0.advance() } }
            .card()
    }

    @ViewBuilder
    private var choices: some View {
        if let day = draft.currentDay {
            VStack(spacing: 12) {
                Button(newWorkoutTitle) { builder = draft.newWorkout ?? Workout(name: "") }
                    .buttonStyle(PrimaryButtonStyle())
                Button("Active rest") { change { $0.fill(with: nil) } }
                    .buttonStyle(SecondaryButtonStyle())
                    .accessibilityHint("An easy day, such as stretching. It never counts as missed.")
                Button("Full rest day") { change { $0.remove(day: day.id) } }
                    .buttonStyle(SecondaryButtonStyle())
                    .accessibilityHint("Takes \(Weekday.name(day.weekday)) out of the routine")
            }
            if !model.workouts.isEmpty {
                Text("Saved workouts")
                    .font(.flexTitle)
                    .foregroundStyle(Theme.text)
                    .accessibilityAddTraits(.isHeader)
                ForEach(model.workouts) { workout in
                    Button { change { $0.fill(with: workout.id) } } label: {
                        WorkoutLabel(workout: workout)
                            .card()
                            .overlay {
                                if day.workoutId == workout.id {
                                    RoundedRectangle(cornerRadius: 16).strokeBorder(Theme.accentText, lineWidth: 2)
                                }
                            }
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(day.workoutId == workout.id ? .isSelected : [])
                }
            }
        }
    }

    private var newWorkoutTitle: String {
        guard let unfinished = draft.newWorkout else { return "New workout" }
        return unfinished.name.isEmpty ? "Continue new workout" : "Continue \(unfinished.name)"
    }

    @ViewBuilder
    private var finish: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(draft.routine.name).font(.flexTitle).foregroundStyle(Theme.text)
            Text(draft.routine.weekSummary).foregroundStyle(Theme.textSecondary)
        }
        .card()
        .accessibilityElement(children: .combine)
        TextField("Description", text: $draft.routine.details, prompt: Text("Description, optional"), axis: .vertical)
            .accessibilityLabel("Description")
            .focused($isTyping)
            .card()
        VStack(alignment: .leading, spacing: 8) {
            Toggle("Make this my active routine", isOn: $draft.routine.isActive).foregroundStyle(Theme.text)
            Text(activeNote).font(.flexFootnote).foregroundStyle(Theme.textSecondary)
        }
        .card()
    }

    private var activeNote: String {
        let other = model.routines.first { $0.isActive && $0.id != draft.routine.id }
        guard draft.routine.isActive, let other else { return "The active routine sets your next workout. Only one is active at a time." }
        return "\(other.name) will no longer be active."
    }

    // MARK: Around the steps

    private var header: some View {
        StepHeader(
            step: (RoutineDraft.Step.allCases.firstIndex(of: draft.step) ?? 0) + 1, count: RoutineDraft.Step.allCases.count,
            onBack: draft.step == .name ? nil : { change { $0.goBack() } }
        ) {
            Button("Close", systemImage: "xmark") { if isEmpty { discard() } else { asksToLeave = true } }
                .labelStyle(.iconOnly)
                .confirmationDialog("Finish this routine later?", isPresented: $asksToLeave, titleVisibility: .visible) {
                    Button("Keep for later") {
                        keep()
                        leave()
                    }
                    Button(draft.isNew ? "Discard routine" : "Discard changes", role: .destructive, action: discard)
                }
        }
    }

    @ViewBuilder
    private var bottomButton: some View {
        if draft.step != .fill {
            VStack(spacing: 4) {
                if let missing {
                    Text(missing).font(.flexFootnote).foregroundStyle(Theme.textSecondary).multilineTextAlignment(.center)
                }
                Button(draft.step == .finish ? "Save routine" : "Continue") {
                    if draft.step == .finish { save() } else { change { $0.advance() } }
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(!draft.canContinue)
            }
            .dynamicTypeSize(...DynamicTypeSize.accessibility2)
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
        }
    }

    private var missing: String? {
        guard !draft.canContinue else { return nil }
        return draft.step == .name ? "Type a name to continue." : "Pick at least one day to continue."
    }

    private var isEmpty: Bool {
        draft.isNew && draft.routine.name.isEmpty && draft.routine.days.isEmpty
    }

    private func change(_ edit: (inout RoutineDraft) -> Void) {
        isTyping = false
        withAnimation(reduceMotion ? nil : .smooth(duration: 0.25)) { edit(&draft) }
        keep()
    }

    private func keep() {
        if !isDone, !isEmpty { model.keepRoutine(draft, of: draft.id) }
    }

    private func leave() {
        isDone = true
        dismiss()
    }

    private func discard() {
        model.keepRoutine(nil, of: draft.id)
        leave()
    }

    private func save() {
        var routine = draft.routine
        routine.name = routine.name.trimmingCharacters(in: .whitespacesAndNewlines)
        do {
            try model.save(routine)
            discard()
        } catch {
            self.error = error.localizedDescription
        }
    }
}

/// S M T W Th F Sa.
private struct DayPicker: View {
    @AppStorage("weekStart") private var weekStart = WeekStart.local
    @Binding var draft: RoutineDraft

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 64), spacing: 12)], spacing: 12) {
            ForEach(weekStart.weekdays, id: \.self) { weekday in
                let isOn = draft.routine.days.contains { $0.weekday == weekday }
                Button { draft.toggle(weekday: weekday) } label: {
                    Text(Weekday.letter(weekday))
                        .font(.flexTitle)
                        .foregroundStyle(isOn ? Theme.onAccent : Theme.text)
                        .frame(width: 64, height: 64)
                        .background(isOn ? Theme.accent : Theme.surfaceRaised, in: .circle)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Weekday.name(weekday))
                .accessibilityAddTraits(isOn ? .isSelected : [])
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        Text("The other days are full rest days.").foregroundStyle(Theme.textSecondary)
    }
}

/// The week, with three-bar handles to move a workout to another weekday.
private struct RoutineWeek: View {
    @Environment(AppModel.self) private var model
    @AppStorage("weekStart") private var weekStart = WeekStart.local
    @Binding var draft: RoutineDraft
    let onOpen: (Int) -> Void

    var body: some View {
        List {
            Section {
                ForEach(draft.routine.week(from: weekStart)) { slot in
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(Weekday.name(slot.weekday)).font(.flexFootnote).foregroundStyle(Theme.textSecondary)
                                .lineLimit(1).minimumScaleFactor(0.5) // never "Monda-y"
                            Text(title(slot))
                                .font(.flexHeadline)
                                .foregroundStyle(slot.isFullRest ? Theme.textSecondary : Theme.text)
                        }
                        .accessibilityElement(children: .combine)
                        Spacer(minLength: 0)
                        Button(slot.isFullRest ? "Add" : "Change") { onOpen(slot.weekday) }
                            .buttonStyle(.borderless)
                            .foregroundStyle(Theme.accentText)
                            .frame(minWidth: 44, minHeight: 44)
                            .accessibilityLabel("\(slot.isFullRest ? "Add to" : "Change") \(Weekday.name(slot.weekday))")
                    }
                    .deleteDisabled(true)
                }
                .onMove { from, to in
                    if let index = from.first { draft.routine.moveWeekday(at: index, toOffset: to, from: weekStart) }
                }
            } header: {
                VStack(alignment: .leading, spacing: 8) {
                    DisplayTitle(lead: "Your", accent: "week")
                    Text("Drag the handles to move a workout to another day.")
                        .font(.flexBody)
                        .foregroundStyle(Theme.textSecondary)
                }
                .textCase(nil)
                // Lines up with the titles of the other steps.
                .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 12, trailing: 0))
            }
            .listRowBackground(Theme.surface)
        }
        .listStyle(.insetGrouped)
        .environment(\.editMode, .constant(.active))
        .flexList()
    }

    private func title(_ slot: WeekSlot) -> String {
        guard !slot.isFullRest else { return "Full rest" }
        return slot.days.map { $0.workoutId.flatMap(model.workout)?.name ?? "Active rest" }.joined(separator: ", ")
    }
}
