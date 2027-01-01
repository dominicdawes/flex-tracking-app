import FlexCore
import SwiftUI

extension Program {
    var weeks: [ProgramWeek] { phases.flatMap(\.weeks) }

    /// "Active · 8 weeks from Jan 4"
    var summary: String {
        let count = weeks.count
        let text = "\(count) \(count == 1 ? "week" : "weeks")" + (startDate.map { " from \($0.formatted(.dateTime.month(.abbreviated).day()))" } ?? "")
        return isActive ? "Active · \(text)" : text
    }

    var endDate: Date? { startDate.flatMap { Calendar.current.date(byAdding: .day, value: weeks.count * 7 - 1, to: $0) } }
}

/// A program's home page (S53): its dates, the plan, and a routine for each week.
struct ProgramPage: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let id: UUID
    @State private var tab = PlanTab.first
    @State private var muscles: [MuscleUse] = []
    @AppStorage("weekStart") private var weekStart = WeekStart.local
    @State private var edits: ProgramDraft?
    @State private var asksToDelete = false
    @State private var shared: PlanShare?
    @State private var error: String?
    @State private var titleBottom: CGFloat = 0

    var body: some View {
        if let program = model.programs.first(where: { $0.id == id }) {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    BodyPairView(muscles: muscles, pose: .classic)
                    VStack(alignment: .leading, spacing: 8) {
                        Text(program.name).font(.flexDisplay).foregroundStyle(Theme.text).accessibilityAddTraits(.isHeader).largeTitle(bottom: $titleBottom)
                        MadeBy(creator: program.createdBy, isReceived: program.receivedAt != nil)
                        if !program.details.isEmpty { Text(program.details).foregroundStyle(Theme.textSecondary) }
                    }
                    PlanTabs(tab: $tab)
                    switch tab {
                    case .overview:
                        FactRow(facts: facts(program))
                        overview(program)
                    case .details:
                        if program.isActive { PlanView() }
                        weeks(program)
                    }
                }
                .padding(16)
                .headerPage()
            }
            .collapsingHeader(program.name, below: titleBottom)
            .screenBackground(inTab: true) { button(program) }
            .navigationTitle("Program")
            .toolbar {
                ToolbarItem(placement: .primaryAction) { Button("Edit") { edits = ProgramDraft(editing: program, now: .now) } }
                PlanShareMenu(card: nil, plan: { model.planFile(program) }, shared: $shared)
                ToolbarItem(placement: .secondaryAction) {
                    Button("Delete program", systemImage: "trash", role: .destructive) { asksToDelete = true }
                }
            }
            .confirmationDialog("Delete this program?", isPresented: $asksToDelete, titleVisibility: .visible) {
                Button("Delete program", role: .destructive, action: delete)
            } message: {
                Text("Its routines, workouts and your history stay.")
            }
            .fullScreenCover(item: $edits) { ProgramBuilder(draft: $0) }
            .errorAlert($error)
            .sheet(item: $shared) { PlanShareSheet(share: $0) }
            .task(id: Contents(program: program, routines: model.routines, workouts: model.workouts)) {
                let used = Set(program.weeks.compactMap(\.routineId))
                let ids = Set(model.routines.filter { used.contains($0.id) }.flatMap(\.workoutIds))
                muscles = await model.muscles(of: model.workouts.filter { ids.contains($0.id) })
            }
        }
    }

    private struct Contents: Equatable {
        let program: Program, routines: [Routine], workouts: [Workout]
    }

    private func facts(_ program: Program) -> [FactRow.Fact] {
        let dates = [("Starts", program.startDate), ("Ends", program.endDate), ("Target", program.targetDate)]
        return dates.compactMap { name, date in
            date.map { FactRow.Fact(name: name, value: $0.formatted(.dateTime.month(.abbreviated).day())) }
        }
    }

    /// Its phases, then the split of this week's routine, or of the first one.
    @ViewBuilder
    private func overview(_ program: Program) -> some View {
        let spans = program.spans, routines = Dictionary(uniqueKeysWithValues: model.routines.map { ($0.id, $0) })
        OverviewSection(title: "Phases") {
            PhaseList(spans: spans) { span in span.routineId.map { routines[$0]?.name ?? "Pick a routine" } ?? "Week off" }
        }
        if let routine = (program.stage(on: .now)?.week.routineId ?? spans.compactMap(\.routineId).first).flatMap({ routines[$0] }) {
            OverviewSection(title: "Workout split") {
                if Set(spans.map(\.routineId)).count > 1 { Text(routine.name).foregroundStyle(Theme.textSecondary) }
                SplitList(days: model.split(of: routine, from: weekStart))
            }
        }
    }

    private func weeks(_ program: Program) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Weeks").font(.flexTitle).foregroundStyle(Theme.text).accessibilityAddTraits(.isHeader)
            ForEach(ProgramDraft(editing: program, now: .now).rows(model.routines)) { row in
                if let routineId = row.routineId {
                    NavigationLink(value: WorkoutsView.Route.routine(routineId)) { ProgramWeekRow(row: row).contentShape(.rect) }.buttonStyle(.plain)
                } else {
                    ProgramWeekRow(row: row)
                }
            }
        }
        .card()
    }

    private func button(_ program: Program) -> some View {
        Group {
            if program.isActive {
                Button("Stop using this program") { setActive(program, false) }.buttonStyle(SecondaryButtonStyle())
            } else {
                Button("Make active") { setActive(program, true) }.buttonStyle(PrimaryButtonStyle())
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
    }

    private func setActive(_ program: Program, _ isActive: Bool) {
        var changed = program
        changed.isActive = isActive
        do { try model.save(changed) } catch { self.error = error.localizedDescription }
    }

    private func delete() {
        do {
            try model.deleteProgram(id)
            dismiss()
        } catch {
            self.error = error.localizedDescription
        }
    }
}

struct ProgramWeekRow: View {
    struct Row: Hashable, Identifiable {
        let id: Int
        /// "Jan 4 – Jan 10"
        let dates: String
        let routine: String?
        let phase: String?
        /// Nil in a week off, or when the routine was deleted.
        let routineId: UUID?
    }

    let row: Row

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Week \(row.id)").font(.flexHeadline).foregroundStyle(Theme.text)
                Text(row.dates).font(.flexFootnote).foregroundStyle(Theme.textSecondary)
            }
            Spacer(minLength: 0)
            VStack(alignment: .trailing, spacing: 2) {
                Text(row.routine ?? "Week off").foregroundStyle(row.routine == nil ? Theme.textSecondary : Theme.text)
                if let phase = row.phase { Text(phase).font(.flexFootnote).foregroundStyle(Theme.textSecondary) }
            }
            .multilineTextAlignment(.trailing)
        }
        .accessibilityElement(children: .combine)
    }
}

extension ProgramDraft {
    func rows(_ routines: [Routine]) -> [ProgramWeekRow.Row] {
        let names = Dictionary(uniqueKeysWithValues: routines.map { ($0.id, $0.name) }), style = Date.FormatStyle.dateTime.month(.abbreviated).day()
        return weeks.enumerated().map { index, week in
            let first = start(ofWeek: index + 1), last = Calendar.current.date(byAdding: .day, value: 6, to: first) ?? first
            return ProgramWeekRow.Row(
                id: index + 1, dates: "\(first.formatted(style)) – \(last.formatted(style))",
                routine: week.routineId.flatMap { names[$0] }, phase: week.phase.title, routineId: week.routineId.flatMap { names[$0] == nil ? nil : $0 }
            )
        }
    }
}
