import FlexCore
import FlexStore
import SwiftUI

/// Every routine and program: the user's own, then the ready-made ones (N7).
struct PresetsPage: View {
    @Environment(AppModel.self) private var model
    let onModify: (Routine) -> Void
    @State private var error: String?

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 12) {
                if !model.listedRoutines.isEmpty || !model.programs.isEmpty {
                    heading("Yours")
                    ForEach(model.programs) { program in
                        NavigationLink(value: WorkoutsView.Route.program(program.id)) { ShelfRow(title: program.name, detail: program.summary).card() }.buttonStyle(.plain)
                    }
                    ForEach(model.listedRoutines) { routine in
                        RoutineCard(routine: routine, onModify: onModify) { error = $0 }
                    }
                }
                heading("Build to a date").padding(.top, 12)
                ForEach(SeasonPlan.all) { plan in
                    NavigationLink(value: WorkoutsView.Route.season(plan.id)) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(plan.name).font(.flexTitle).foregroundStyle(Theme.text)
                            Text(plan.suits).font(.flexSubheadline).foregroundStyle(Theme.text)
                            Text("\(SeasonPlan.fewestWeeks) to \(SeasonPlan.mostWeeks) weeks").font(.flexSubheadline).foregroundStyle(Theme.textSecondary)
                        }
                        .multilineTextAlignment(.leading)
                        .card()
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                }
                heading("Every week the same").padding(.top, 12)
                ForEach(PlanPreset.all) { preset in
                    NavigationLink(value: WorkoutsView.Route.preset(preset.id)) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(preset.name).font(.flexTitle).foregroundStyle(Theme.text)
                            Text(preset.suits).font(.flexSubheadline).foregroundStyle(Theme.text)
                            Text("\(preset.days.count) days a week · \(preset.workouts.count) workouts").font(.flexSubheadline).foregroundStyle(Theme.textSecondary)
                        }
                        .multilineTextAlignment(.leading)
                        .card()
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(16)
        }
        .tabBarRoom()
        .background(ScreenBackground())
        .navigationTitle("Routines and programs")
        .navigationBarTitleDisplayMode(.inline)
        .errorAlert($error)
    }

    private func heading(_ text: String) -> some View {
        Text(text).font(.flexTitle).foregroundStyle(Theme.text).accessibilityAddTraits(.isHeader)
    }
}

/// A routine with its menu (S12).
struct RoutineCard: View {
    @Environment(AppModel.self) private var model
    let routine: Routine
    let onModify: (Routine) -> Void
    let onError: (String) -> Void
    @State private var asksToDelete = false

    var body: some View {
        HStack(spacing: 4) {
            NavigationLink(value: WorkoutsView.Route.routine(routine.id)) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(routine.name).font(.flexHeadline).foregroundStyle(Theme.text)
                    Text(routine.isActive ? "Active · \(routine.weekSummary)" : routine.weekSummary).font(.flexSubheadline).foregroundStyle(Theme.textSecondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(.rect)
            }
            Menu {
                Button("Modify a copy", systemImage: "slider.horizontal.3") { onModify(routine) }
                Button(routine.isActive ? "Stop using" : "Make active", systemImage: routine.isActive ? "stop.circle" : "checkmark.circle") {
                    var changed = routine
                    changed.isActive.toggle()
                    run { try model.save(changed) }
                }
                Button("Delete", systemImage: "trash", role: .destructive) { asksToDelete = true }
            } label: {
                Image(systemName: "ellipsis").foregroundStyle(Theme.textSecondary).frame(width: 44, height: 44).contentShape(.rect)
            }
            .accessibilityLabel("More for \(routine.name)")
        }
        .buttonStyle(.plain)
        .card()
        .confirmationDialog("Delete \(routine.name)?", isPresented: $asksToDelete, titleVisibility: .visible) {
            Button("Delete routine", role: .destructive) { run { try model.deleteRoutine(routine.id) } }
        } message: {
            Text("Its workouts and your history stay.")
        }
    }

    private func run(_ change: () throws -> Void) {
        do { try change() } catch { onError(error.localizedDescription) }
    }
}

/// One plan before the user adds it: what each day holds.
struct PresetPage: View {
    @Environment(AppModel.self) private var model
    let preset: PlanPreset
    /// The new routine, and whether the user wants to change it first.
    let onAdd: (Routine, _ edits: Bool) -> Void
    @State private var made: (routine: Routine, workouts: [Workout])?
    @State private var tab = PlanTab.first
    @State private var muscles: [MuscleUse] = []
    @AppStorage("weekStart") private var weekStart = WeekStart.local
    @State private var titleBottom: CGFloat = 0
    @State private var error: String?

    init(id: String, onAdd: @escaping (Routine, _ edits: Bool) -> Void) {
        preset = PlanPreset.all.first { $0.id == id } ?? PlanPreset.all[0]
        self.onAdd = onAdd
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                BodyPairView(muscles: muscles, pose: .classic)
                VStack(alignment: .leading, spacing: 8) {
                    Text(preset.name).font(.flexDisplay).foregroundStyle(Theme.text).accessibilityAddTraits(.isHeader).largeTitle(bottom: $titleBottom)
                    MadeBy(creator: .flex)
                    Text(preset.details).foregroundStyle(Theme.textSecondary)
                }
                PlanTabs(tab: $tab)
                switch tab {
                case .overview:
                    FactRow(facts: facts)
                    OverviewSection(title: "Good for") { Text(preset.suits).foregroundStyle(Theme.textSecondary) }
                    OverviewSection(title: "Workout split") { SplitList(days: split) }
                case .details: ForEach(made?.workouts ?? []) { workout($0) }
                }
                Text("The sets and reps are a starting point. Pick a weight you can lift for every rep.").font(.flexFootnote).foregroundStyle(Theme.textSecondary)
            }
            .padding(16)
            .headerPage()
        }
        .collapsingHeader(preset.name, below: titleBottom)
        .screenBackground(inTab: true) { buttons }
        .navigationTitle("Plan")
        .errorAlert($error)
        .task { await load() }
    }

    private var known: [UUID: Workout] { Dictionary(uniqueKeysWithValues: (made?.workouts ?? []).map { ($0.id, $0) }) }

    private var split: [SplitDay] { made?.routine.split(known.mapValues(\.name), from: weekStart) ?? [] }

    private var facts: [FactRow.Fact] {
        var facts = [
            FactRow.Fact(name: "Days a week", value: "\(preset.days.count)"), FactRow.Fact(name: "Workouts", value: "\(preset.workouts.count)"),
        ]
        if let length = made?.routine.usualLength(known) { facts.append(FactRow.Fact(name: "About", value: "\(max(1, length.seconds / 60)) min")) }
        return facts
    }

    private func workout(_ workout: Workout) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(workout.name).font(.flexTitle).foregroundStyle(Theme.text).accessibilityAddTraits(.isHeader)
                Text(days(of: workout)).font(.flexSubheadline).foregroundStyle(Theme.textSecondary)
            }
            ForEach(workout.blocks) { block in
                VStack(alignment: .leading, spacing: 4) {
                    if block.type != .straight {
                        HStack(spacing: 0) {
                            Text(block.type.title).font(.flexFootnote).foregroundStyle(Theme.textSecondary)
                            ExplainButton(block: block.type)
                        }
                    }
                    ForEach(block.exercises) { planned in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(model.exercise(planned.exerciseId)?.name ?? "Exercise").foregroundStyle(Theme.text)
                            Text(planned.summary).font(.flexSubheadline).foregroundStyle(Theme.textSecondary)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
            }
        }
        .card()
    }

    /// "Monday and Thursday"
    private func days(of workout: Workout) -> String {
        (made?.routine.days ?? []).filter { $0.workoutId == workout.id }.map { Weekday.name($0.weekday) }.formatted(.list(type: .and))
    }

    private var existing: Routine? { model.routines.first { $0.sourcePreset == preset.id && $0.isReadyMade } }

    private var buttons: some View {
        VStack(spacing: 8) {
            if let existing {
                Button("Open \(existing.name)") { onAdd(existing, false) }.buttonStyle(PrimaryButtonStyle())
            } else {
                Button("Use this plan") { add(adjusts: false) }.buttonStyle(PrimaryButtonStyle())
            }
            Button("Modify a copy") { add(adjusts: true) }.buttonStyle(SecondaryButtonStyle())
        }
        .disabled(made == nil)
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
    }

    private func load() async {
        guard made == nil else { return }
        let preset = preset
        do {
            made = preset.made(ids: try await Task.detached { try FlexStore.starterIds() }.value)
        } catch {
            self.error = error.localizedDescription
        }
        muscles = await model.muscles(of: made?.workouts ?? [])
    }

    private func add(adjusts: Bool) {
        guard let made else { return }
        do {
            guard adjusts else { return onAdd(try model.add(made.routine, with: made.workouts), false) }
            let known = Dictionary(uniqueKeysWithValues: made.workouts.map { ($0.id, $0) })
            let copy = made.routine.adjusted(workouts: known, taken: Set(model.routines.map(\.name)))
            onAdd(try model.add(copy.routine, with: copy.workouts), true)
        } catch {
            self.error = error.localizedDescription
        }
    }
}
