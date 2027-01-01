import FlexCore
import SwiftUI

/// A routine's home page (S51).
struct RoutinePage: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    /// Becomes the copy's once the user modifies a ready-made routine.
    @State private var id: UUID
    @State private var muscles: [MuscleUse] = []
    @State private var edits: RoutineDraft?
    @State private var asksToDelete = false
    @State private var picksRule = false
    @State private var shared: PlanShare?
    @AppStorage("weightUnit") private var unit = WeightUnit.lb
    @State private var error: String?
    @State private var titleBottom: CGFloat = 0
    @AppStorage("weekStart") private var weekStart = WeekStart.local

    init(id: UUID) { _id = State(initialValue: id) }

    var body: some View {
        if let routine = model.routines.first(where: { $0.id == id }) {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    BodyPairView(muscles: muscles, pose: .classic)
                    VStack(alignment: .leading, spacing: 8) {
                        Text(routine.name)
                            .font(.flexDisplay)
                            .foregroundStyle(Theme.text)
                            .accessibilityAddTraits(.isHeader)
                            .largeTitle(bottom: $titleBottom)
                        MadeBy(creator: routine.createdBy, isReceived: routine.receivedAt != nil)
                        if !routine.details.isEmpty { Text(routine.details).foregroundStyle(Theme.textSecondary) }
                    }
                    RoutineFacts(routine: routine)
                    ProgressionRow(value: routine.progression?.summary(in: unit) ?? "No rule") { picksRule = true }.card()
                    if routine.isActive { PlanView() }
                    schedule(routine)
                    workouts(routine)
                }
                .padding(16)
                .headerPage()
            }
            .collapsingHeader(routine.name, below: titleBottom)
            .screenBackground(inTab: true) { mainButton(routine) }
            .navigationTitle("Routine")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    if routine.isReadyMade {
                        Button("Modify") { modify(routine) }.accessibilityHint("Makes your own copy. The original stays as it is.")
                    } else {
                        Button("Edit") { edits = unfinished(routine) ?? RoutineDraft(editing: routine) }
                    }
                }
                PlanShareMenu(card: { card(routine) }, plan: { model.planFile(routine) }, shared: $shared)
                ToolbarItem(placement: .secondaryAction) {
                    Button("Delete routine", systemImage: "trash", role: .destructive) { asksToDelete = true }
                }
            }
            .confirmationDialog("Delete this routine?", isPresented: $asksToDelete, titleVisibility: .visible) {
                Button("Delete routine", role: .destructive, action: delete)
            } message: {
                Text("Its workouts and your history stay.")
            }
            .fullScreenCover(item: $edits) { RoutineFlow(draft: $0) }
            .errorAlert($error)
            .sheet(item: $shared) { PlanShareSheet(share: $0) }
            .onAppear { if LaunchOptions.current.detail == .shareSplit, shared == nil { shared = .picture(card(routine)) } }
            .sheet(isPresented: $picksRule) {
                ProgressionPicker(rule: routine.progression, none: "No rule", noneHelp: "Targets stay as you planned them.") { rule in
                    var changed = routine
                    changed.progression = rule
                    try model.save(changed)
                }
            }
            .task(id: Contents(routine: routine, workouts: model.workouts)) { muscles = await model.muscles(of: routine) }
        }
    }

    private func card(_ routine: Routine) -> ShareCard {
        ShareCard(
            routine, workouts: Dictionary(uniqueKeysWithValues: model.workouts.map { ($0.id, $0) }), muscles: muscles,
            weekdays: Calendar.current.shortWeekdaySymbols, firstWeekday: weekStart.weekday
        )
    }

    private func unfinished(_ routine: Routine) -> RoutineDraft? {
        model.routineDraft?.id == routine.id ? model.routineDraft : nil
    }

    private struct Contents: Equatable {
        let routine: Routine, workouts: [Workout]
    }

    private func schedule(_ routine: Routine) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            if routine.isRotation { order(routine) } else { week(routine) }
        }
        .card()
    }

    /// A rotation has places instead of weekdays (S31).
    @ViewBuilder
    private func order(_ routine: Routine) -> some View {
        let next = model.next(of: routine), place = routine.days.firstIndex { $0.workoutId == next }
        Text("Order").font(.flexTitle).foregroundStyle(Theme.text).accessibilityAddTraits(.isHeader)
        ForEach(Array(routine.days.enumerated()), id: \.element.id) { index, day in
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Text("\(index + 1)").monospacedDigit().foregroundStyle(Theme.textSecondary)
                Text(day.workoutId.flatMap(model.workout)?.name ?? "Pick a workout").foregroundStyle(Theme.text)
                Spacer(minLength: 0)
                if index == place { Text("Next").foregroundStyle(Theme.accentText) }
            }
            .accessibilityElement(children: .combine)
        }
    }

    @ViewBuilder
    private func week(_ routine: Routine) -> some View {
        Text("Week").font(.flexTitle).foregroundStyle(Theme.text).accessibilityAddTraits(.isHeader)
        ForEach(routine.week(from: weekStart)) { slot in
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Text(Weekday.name(slot.weekday)).foregroundStyle(Theme.textSecondary)
                Spacer(minLength: 0)
                Text(plan(slot))
                    .multilineTextAlignment(.trailing)
                    .foregroundStyle(slot.isFullRest ? Theme.textSecondary : Theme.text)
            }
            .accessibilityElement(children: .combine)
        }
    }

    private func plan(_ slot: WeekSlot) -> String {
        guard !slot.isFullRest else { return "Rest" }
        return slot.days.map { $0.workoutId.flatMap(model.workout)?.name ?? "Active rest" }.joined(separator: ", ")
    }

    @ViewBuilder
    private func workouts(_ routine: Routine) -> some View {
        let workouts = routine.workoutIds.compactMap(model.workout)
        if !workouts.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                Text("Workouts").font(.flexTitle).foregroundStyle(Theme.text).accessibilityAddTraits(.isHeader)
                ForEach(workouts) { workout in
                    NavigationLink(value: WorkoutsView.Route.workout(workout.id)) { WorkoutLabel(workout: workout).card().contentShape(.rect) }
                        .buttonStyle(.plain)
                }
            }
        }
    }

    private func mainButton(_ routine: Routine) -> some View {
        VStack(spacing: 8) {
            if let next = nextWorkout(of: routine) {
                Button(model.running == nil ? "Start \(next.name)" : "Continue workout") { start(next) }.buttonStyle(PrimaryButtonStyle())
            }
            if routine.isActive {
                Button("Stop using this routine") { setActive(routine, false) }.buttonStyle(SecondaryButtonStyle())
            } else {
                Button("Make active") { setActive(routine, true) }.buttonStyle(SecondaryButtonStyle())
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
    }

    /// Today's workout, or the next one in the week.
    private func nextWorkout(of routine: Routine) -> Workout? {
        model.next(of: routine).flatMap { model.workout($0) }
    }

    private func start(_ workout: Workout) {
        Task {
            do { try await model.start(workout.id) } catch { self.error = error.localizedDescription }
        }
    }

    private func setActive(_ routine: Routine, _ isActive: Bool) {
        var changed = routine
        changed.isActive = isActive
        do { try model.save(changed) } catch { self.error = error.localizedDescription }
    }

    private func modify(_ routine: Routine) {
        do {
            let copy = try model.modify(routine)
            id = copy.id
            edits = RoutineDraft(editing: copy)
        } catch {
            self.error = error.localizedDescription
        }
    }

    private func delete() {
        do {
            try model.deleteRoutine(id)
            dismiss()
        } catch {
            self.error = error.localizedDescription
        }
    }
}

/// Days a week, usual length and gym. They stack when the text is large.
private struct RoutineFacts: View {
    @Environment(AppModel.self) private var model
    let routine: Routine
    @State private var past: [UUID: Int] = [:]

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .top, spacing: 16) { facts }
            VStack(alignment: .leading, spacing: 12) { facts }
        }
        .card()
        .task(id: model.running == nil) { past = await model.usualSeconds() }
    }

    @ViewBuilder
    private var facts: some View {
        fact(routine.isRotation ? "Sessions a week" : "Days a week", "\(routine.trainingDays)")
        fact("Usual length", length)
        fact("Gym", gym)
    }

    private func fact(_ name: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(name).font(.flexFootnote).foregroundStyle(Theme.textSecondary)
            Text(value).font(.flexHeadline).foregroundStyle(Theme.text)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private var plans: [Workout] { routine.workoutIds.compactMap(model.workout) }

    private var length: String {
        let known = Dictionary(uniqueKeysWithValues: plans.map { ($0.id, $0) })
        return routine.usualLength(known, past: past)?.text ?? "Not known"
    }

    private var gym: String {
        let names = Set(plans.compactMap { model.gym($0.gymId)?.name }).sorted()
        return names.isEmpty ? "Any" : names.formatted(.list(type: .and))
    }
}
