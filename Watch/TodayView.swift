import FlexCore
import SwiftUI

/// Today's workout first, then the rest of the week and the recent ones.
struct TodayView: View {
    @Environment(WatchModel.self) private var model
    @State private var path: [UUID] = []

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 8) {
                    if model.plan.workouts.isEmpty {
                        empty
                    } else {
                        today
                        section("This week", coming)
                        section("Recent", model.plan.recent.map { Row(id: $0.id, label: nil, plan: WeekAhead.Plan($0)) })
                        if model.plan.week.isEmpty, model.plan.recent.isEmpty { section("Workouts", all) }
                    }
                    if WatchSync.shared != nil, model.plan.waiting > 0 {
                        Text("\(model.plan.waiting) \(model.plan.waiting == 1 ? "workout is" : "workouts are") saved here and will move to your iPhone.")
                            .font(.flexFootnote).foregroundStyle(Theme.textSecondary).padding(.top, 8)
                    }
                }
                .padding(.horizontal, 4)
            }
            .navigationTitle("Today")
            .navigationDestination(for: UUID.self) { id in
                if let workout = model.plan.workouts[id] { BeforeView(workout: workout) }
            }
        }
        .onAppear {
            guard LaunchOptions.current.watchScreen == .before, path.isEmpty else { return }
            path = Array(model.plan.workouts.values.filter { $0.name == "Engine circuit" }.map(\.id).prefix(1))
        }
    }

    private struct Row: Identifiable {
        let id: UUID
        let label: String?
        let plan: WeekAhead.Plan
    }

    private var empty: some View {
        VStack(spacing: 8) {
            Image("classic-front").resizable().scaledToFit().frame(height: 80).accessibilityHidden(true)
            Text("No workouts yet").font(.flexHeadline).foregroundStyle(Theme.text)
            Text("Make one in FLEX on your iPhone, and it appears here.").font(.flexFootnote).foregroundStyle(Theme.textSecondary)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
    }

    @ViewBuilder
    private var today: some View {
        let plans = model.plan.week.plans(on: model.plan.today)
        if plans.isEmpty {
            VStack(alignment: .leading, spacing: 2) {
                Text("Rest day").font(.flexHeadline).foregroundStyle(Theme.text)
                if let next = model.plan.week.next(after: model.plan.today), let plan = next.plans.first {
                    Text("Next: \(plan.name) on \(Weekday.name(next.day.weekday))").font(.flexFootnote).foregroundStyle(Theme.textSecondary)
                }
            }
            .watchCard()
        } else {
            ForEach(plans) { plan in
                let isDone = model.plan.doneToday.contains(plan.id)
                row(Row(id: plan.id, label: isDone ? "Done today" : nil, plan: plan), isMain: !isDone)
            }
        }
    }

    /// Each workout once, on its next day.
    private var coming: [Row] {
        var seen = Set(model.plan.week.plans(on: model.plan.today).map(\.id))
        return model.plan.week.days.dropFirst().flatMap { day in
            day.plans.filter { seen.insert($0.id).inserted }.map { Row(id: $0.id, label: Weekday.name(day.day.weekday), plan: $0) }
        }
    }

    private var all: [Row] {
        model.plan.workouts.values.sorted { $0.name < $1.name }.map { Row(id: $0.id, label: nil, plan: WeekAhead.Plan($0)) }
    }

    @ViewBuilder
    private func section(_ title: String, _ rows: [Row]) -> some View {
        if !rows.isEmpty {
            Text(title).font(.flexSubheadline).foregroundStyle(Theme.textSecondary).accessibilityAddTraits(.isHeader).padding(.top, 8)
            ForEach(rows) { row($0, isMain: false) }
        }
    }

    private func row(_ row: Row, isMain: Bool) -> some View {
        NavigationLink(value: row.id) {
            VStack(alignment: .leading, spacing: 2) {
                if let label = row.label { Text(label).font(.flexFootnote).foregroundStyle(Theme.accentText) }
                Text(row.plan.name).font(isMain ? .flexTitle : .flexHeadline).foregroundStyle(isMain ? Theme.onAccent : Theme.text)
                Text(row.plan.details).font(.flexFootnote).foregroundStyle(isMain ? Theme.onAccent : Theme.textSecondary)
            }
            .multilineTextAlignment(.leading)
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(isMain ? Theme.accent : Theme.surface, in: .rect(cornerRadius: 16))
        }
        .buttonStyle(.plain)
    }
}

/// The last look before Start: name, length and the timeline as a thin bar.
struct BeforeView: View {
    @Environment(WatchModel.self) private var model
    let workout: Workout
    private let phases: [TimelinePhase]
    private let details: String

    init(workout: Workout) {
        self.workout = workout
        phases = workout.blocks.flatMap(\.timeline)
        details = WeekAhead.Plan(workout).details
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .top, spacing: 4) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(workout.name)
                            .font(.custom("InstrumentSerif-Italic", size: 28, relativeTo: .title2))
                            .foregroundStyle(Theme.text)
                            .lineLimit(3)
                            .minimumScaleFactor(0.7)
                            .accessibilityAddTraits(.isHeader)
                        Text(details).font(.flexFootnote).foregroundStyle(Theme.textSecondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    Image(workout.pose == .run ? "run-front" : "classic-front")
                        .resizable().scaledToFit().frame(width: 48, height: 76).accessibilityHidden(true)
                }
                TimelineBar(phases: phases).frame(height: 8).accessibilityHidden(true)
                Button("Start") { Task { await model.start(workout.id) } }
                    .buttonStyle(WatchPrimaryStyle())
                    .disabled(model.isStarting)
                    .accessibilityLabel("Start \(workout.name)")
                ForEach(workout.blocks) { block in
                    ForEach(block.exercises) { exercise in
                        if let name = model.exercise(exercise.exerciseId)?.name {
                            HStack(alignment: .firstTextBaseline) {
                                Text(name).foregroundStyle(Theme.text)
                                Spacer(minLength: 4)
                                Text("\(exercise.targets.count) ×").foregroundStyle(Theme.textSecondary)
                                    .accessibilityLabel("\(exercise.targets.count) sets")
                            }
                            .font(.flexFootnote)
                        }
                    }
                }
            }
            .padding(.horizontal, 4)
        }
    }
}
