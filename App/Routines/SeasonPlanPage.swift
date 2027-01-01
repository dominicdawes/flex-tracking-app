import FlexCore
import FlexStore
import SwiftUI

/// A plan that builds to a date the user picks (S2).
struct SeasonPlanPage: View {
    @Environment(AppModel.self) private var model
    let plan: SeasonPlan
    let onAdd: (Program) -> Void
    @State private var event: Date
    @State private var tab = PlanTab.first
    @State private var made: SeasonPlan.Made?
    @State private var isActive = true
    @State private var titleBottom: CGFloat = 0
    @State private var error: String?

    init(id: String, onAdd: @escaping (Program) -> Void) {
        plan = SeasonPlan.all.first { $0.id == id } ?? SeasonPlan.all[0]
        self.onAdd = onAdd
        // Twelve weeks is a full plan.
        _event = State(initialValue: Calendar.current.date(byAdding: .day, value: 12 * 7 - 1, to: .now) ?? .now)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(plan.name).font(.flexDisplay).foregroundStyle(Theme.text).accessibilityAddTraits(.isHeader).largeTitle(bottom: $titleBottom)
                    MadeBy(creator: .flex)
                    Text(plan.details).foregroundStyle(Theme.textSecondary)
                }
                VStack(alignment: .leading, spacing: 12) {
                    DatePicker("\(plan.event) date", selection: $event, in: earliest..., displayedComponents: .date).foregroundStyle(Theme.text)
                    if let start = made?.program.startDate {
                        Text("\(weeks) weeks, from \(start.formatted(.dateTime.weekday(.wide).month(.wide).day()))").font(.flexSubheadline).foregroundStyle(Theme.textSecondary)
                    }
                    Toggle("Make this my active plan", isOn: $isActive).foregroundStyle(Theme.text)
                }
                .card()
                PlanTabs(tab: $tab)
                if let made {
                    switch tab {
                    case .overview:
                        OverviewSection(title: "Good for") { Text(plan.suits).foregroundStyle(Theme.textSecondary) }
                        OverviewSection(title: "Phases") { PhaseList(spans: made.program.spans) { SeasonPlan.about($0.type) } }
                    case .details: phases(made)
                    }
                }
                if let caution = plan.caution {
                    Label(caution, systemImage: "exclamationmark.triangle.fill").labelStyle(.wrapping).foregroundStyle(Theme.text).card()
                }
                Text("The weeks follow common coaching practice, and no plan is proven best. Pick weights you can lift for every rep.").font(.flexFootnote).foregroundStyle(Theme.textSecondary)
            }
            .padding(16)
            .headerPage()
        }
        .collapsingHeader(plan.name, below: titleBottom)
        .screenBackground(inTab: true) {
            Button("Add this program", action: add)
                .buttonStyle(PrimaryButtonStyle())
                .disabled(made == nil)
                .dynamicTypeSize(...DynamicTypeSize.accessibility2)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
        }
        .navigationTitle("Program")
        .errorAlert($error)
        .task(id: LocalDay(event, in: .current)) { await make() }
    }

    private var earliest: Date { Calendar.current.date(byAdding: .day, value: SeasonPlan.fewestWeeks * 7 - 1, to: .now) ?? .now }

    private var weeks: Int { made?.program.phases.flatMap(\.weeks).count ?? 0 }

    private func phases(_ made: SeasonPlan.Made) -> some View {
        let routines = Dictionary(uniqueKeysWithValues: made.routines.map { ($0.id, $0) }), workouts = Dictionary(uniqueKeysWithValues: made.workouts.map { ($0.id, $0) })
        return ForEach(made.program.phases) { phase in
            let count = phase.weeks.count, routine = phase.weeks.first?.routineId.flatMap { routines[$0] }
            VStack(alignment: .leading, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(phase.type.title ?? "Weeks").font(.flexTitle).foregroundStyle(Theme.text).accessibilityAddTraits(.isHeader)
                    Text("\(count) \(count == 1 ? "week" : "weeks"), \(routine?.days.count ?? 0) days a week").font(.flexSubheadline).foregroundStyle(Theme.textSecondary)
                    Text(SeasonPlan.about(phase.type)).font(.flexSubheadline).foregroundStyle(Theme.text)
                }
                ForEach(routine?.workoutIds.compactMap { workouts[$0] } ?? []) { workout in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(workout.name.split(separator: ": ").last.map(String.init) ?? workout.name).foregroundStyle(Theme.text)
                        ForEach(workout.blocks.flatMap(\.exercises)) { exercise in
                            Text("\(model.exercise(exercise.exerciseId)?.name ?? "Exercise"): \(exercise.summary)").font(.flexFootnote).foregroundStyle(Theme.textSecondary)
                        }
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            .card()
        }
    }

    private func make() async {
        guard case .fits(let weeks) = SeasonPlan.fit(until: LocalDay(event, in: .current), from: LocalDay(.now, in: .current)) else { return }
        let plan = plan, event = event, routines = Set(model.routines.map(\.name)), programs = Set(model.programs.map(\.name))
        do {
            let new = try await Task.detached { plan.made(weeks: weeks, event: event, ids: try FlexStore.starterIds(), takenRoutines: routines, takenPrograms: programs) }.value
            if !Task.isCancelled { made = new }
        } catch {
            self.error = error.localizedDescription
        }
    }

    private func add() {
        guard var made else { return }
        made.program.isActive = isActive
        do {
            try model.add(made)
            onAdd(made.program)
        } catch {
            self.error = error.localizedDescription
        }
    }
}
