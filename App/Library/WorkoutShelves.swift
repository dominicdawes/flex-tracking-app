import FlexCore
import SwiftUI

/// The first block of the Workouts tab (S69): the user's routines and programs, then
/// ready-made ones, in one row that moves sideways so the whole block fits on the screen.
struct PlanShelf: View {
    @Environment(AppModel.self) private var model
    let onContinue: () -> Void
    @State private var added: [UUID: Int] = [:]

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            ShelfHeader(title: "Routines and programs", route: .presets, spoken: "See all routines and programs")
            ScrollView(.horizontal) {
                HStack(spacing: 12) {
                    if let draft = model.routineDraft {
                        Button(action: onContinue) {
                            PlanTile(title: "Continue \(draft.routine.name.isEmpty ? "new routine" : draft.routine.name)", tag: "Not saved yet", detail: draft.routine.weekSummary)
                        }
                    }
                    ForEach(own) { $0 }
                    ForEach(seasons.prefix(1)) { season($0) }
                    ForEach(presets) { preset in
                        NavigationLink(value: WorkoutsView.Route.preset(preset.id)) {
                            PlanTile(title: preset.name, tag: "Ready-made", detail: "\(preset.days.count) days a week", days: Set(preset.days.map(\.weekday)))
                        }
                    }
                    ForEach(seasons.dropFirst()) { season($0) }
                }
                .fixedSize(horizontal: false, vertical: true) // every card as tall as the tallest
                .padding(.horizontal, 16)
                .buttonStyle(.plain)
            }
            .scrollIndicators(.hidden)
            .padding(.horizontal, -16)
        }
        .task(id: model.planVersion) {
            let order = await model.newestPlans()
            added = Dictionary(uniqueKeysWithValues: order.enumerated().map { ($1, $0) })
        }
    }

    /// The one in use first, then the newest.
    private var own: [OwnPlan] {
        let plans = model.programs.map { OwnPlan(id: $0.id, program: $0) } + model.listedRoutines.map { OwnPlan(id: $0.id, routine: $0) }
        return plans.filter(\.isActive) + plans.filter { !$0.isActive }.sorted { added[$0.id, default: 0] < added[$1.id, default: 0] }
    }

    /// One that is already in use as it is shows as the user's own.
    private var presets: [PlanPreset] {
        let used = Set(model.routines.filter(\.isReadyMade).compactMap(\.sourcePreset))
        return PlanPreset.all.filter { !used.contains($0.id) }
    }

    private var seasons: [SeasonPlan] { SeasonPlan.all }

    private func season(_ plan: SeasonPlan) -> some View {
        NavigationLink(value: WorkoutsView.Route.season(plan.id)) {
            PlanTile(title: plan.name, tag: "Ready-made", detail: "\(SeasonPlan.fewestWeeks) to \(SeasonPlan.mostWeeks) weeks")
        }
    }

    private struct OwnPlan: View, Identifiable {
        let id: UUID
        var program: Program?
        var routine: Routine?

        var isActive: Bool { program?.isActive ?? routine?.isActive ?? false }

        nonisolated private static func tag(_ isActive: Bool, _ isReceived: Bool) -> String { isActive ? "Active" : isReceived ? "Shared with me" : "Yours" }

        var body: some View {
            if let program {
                let weeks = program.phases.reduce(0) { $0 + $1.weeks.count }
                NavigationLink(value: WorkoutsView.Route.program(program.id)) {
                    PlanTile(title: program.name, tag: Self.tag(isActive, program.receivedAt != nil), isActive: isActive, detail: "\(weeks) \(weeks == 1 ? "week" : "weeks")")
                }
            } else if let routine {
                let count = Set(routine.days.filter { $0.workoutId != nil }.map(\.weekday)).count
                NavigationLink(value: WorkoutsView.Route.routine(routine.id)) {
                    PlanTile(
                        title: routine.name, tag: Self.tag(isActive, routine.receivedAt != nil), isActive: isActive,
                        detail: routine.isRotation ? "\(routine.days.count) in rotation" : "\(count) \(count == 1 ? "day" : "days") a week",
                        days: routine.isRotation ? nil : Set(routine.days.filter { $0.workoutId != nil }.map(\.weekday))
                    )
                }
            }
        }
    }
}

/// One plan: whose it is, its name, and the days of the week it fills.
private struct PlanTile: View {
    let title: String
    let tag: String
    var isActive = false
    let detail: String
    /// 1 is Sunday. Nil when no day is fixed.
    var days: Set<Int>?
    @AppStorage("weekStart") private var weekStart = WeekStart.local
    @ScaledMetric(relativeTo: .headline) private var width = 164.0

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                if isActive { Circle().fill(Theme.accentText).frame(width: 7, height: 7) }
                Text(tag).foregroundStyle(isActive ? Theme.accentText : Theme.textSecondary)
            }
            .font(.flexFootnote)
            Text(title).font(.flexHeadline).foregroundStyle(Theme.text).lineLimit(2).multilineTextAlignment(.leading)
            Spacer(minLength: 8)
            Text(detail).font(.flexFootnote).foregroundStyle(Theme.textSecondary)
            if let days {
                HStack(spacing: 6) {
                    ForEach(0..<7, id: \.self) { place in
                        let isOn = days.contains((weekStart.weekday - 1 + place) % 7 + 1)
                        Capsule().fill(isOn ? (isActive ? Theme.accentText : Theme.text) : Theme.border).frame(height: 5)
                    }
                }
                .padding(.top, 4)
            }
        }
        .padding(14)
        .frame(width: min(width, 300), alignment: .leading)
        .frame(minHeight: 124, maxHeight: .infinity, alignment: .topLeading)
        .background(LinearGradient(colors: [Theme.surface, Theme.surfaceEnd], startPoint: .topLeading, endPoint: .bottomTrailing), in: .rect(cornerRadius: 16))
        .contentShape(.rect)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(title), \(tag), \(detail)")
    }
}

/// The second block (S69): a few workouts to do now, the user's own and ready-made ones together.
struct WorkoutList: View {
    @Environment(AppModel.self) private var model
    let rows: Int
    let onContinue: () -> Void
    @State private var shelf = WorkoutShelf.mix
    @State private var done = DoneWorkouts()

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ShelfHeader(title: "Workouts", route: .workouts(shelf), spoken: "See all workouts")
            ShelfPicker(shelf: $shelf)
            if let draft = model.workoutDraft {
                Button(action: onContinue) {
                    ShelfRow(title: "Continue \(draft.name.isEmpty ? "new workout" : draft.name)", detail: "Not saved yet · \(draft.summary)").card()
                }
                .buttonStyle(.plain)
            }
            let shown = Array(model.workouts(on: shelf, done: done, mixed: rows).prefix(rows))
            if shown.isEmpty { ShelfNote(shelf: shelf) }
            ForEach(shown) { WorkoutRow(workout: $0, done: done) }
        }
        .task(id: [model.historyVersion, model.planVersion]) { done = await model.doneWorkouts() }
    }
}

/// Every workout, saved and ready-made.
struct AllWorkoutsPage: View {
    @Environment(AppModel.self) private var model
    @State var shelf: WorkoutShelf
    let onNew: () -> Void
    @State private var done = DoneWorkouts()

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 8) {
                ShelfPicker(shelf: $shelf, mixTitle: "All").padding(.bottom, 4)
                if shelf == .mix {
                    section("Yours", model.listedWorkouts)
                    ForEach(OnDemandWorkout.Group.allCases, id: \.self) { section($0.title, model.workouts(on: .group($0), done: done)) }
                } else {
                    let shown = model.workouts(on: shelf, done: done)
                    if shown.isEmpty { ShelfNote(shelf: shelf) }
                    ForEach(shown) { WorkoutRow(workout: $0, done: done) }
                }
            }
            .padding(16)
        }
        .tabBarRoom()
        .background(ScreenBackground())
        .navigationTitle("Workouts")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { Button("New workout", systemImage: "plus", action: onNew) }
        .task(id: [model.historyVersion, model.planVersion]) { done = await model.doneWorkouts() }
    }

    @ViewBuilder
    private func section(_ title: String, _ workouts: [Workout]) -> some View {
        if !workouts.isEmpty {
            Text(title).font(.flexTitle).foregroundStyle(Theme.text).accessibilityAddTraits(.isHeader).padding(.top, 12)
            ForEach(workouts) { WorkoutRow(workout: $0, done: done) }
        }
    }
}

// MARK: Parts

/// When the user last did each workout.
struct DoneWorkouts: Equatable, Sendable {
    /// Newest first.
    var order: [UUID] = []
    var days: [UUID: LocalDay] = [:]
    /// The user's workouts and plans, newest first.
    var added: [UUID] = []
}

extension AppModel {
    func doneWorkouts() async -> DoneWorkouts {
        let sessions = await olderSessions(skip: 0)
        var done = DoneWorkouts()
        done.added = await newestPlans()
        for session in sessions {
            guard let id = session.workoutId, done.days[id] == nil else { continue }
            done.days[id] = session.day
            done.order.append(id)
        }
        return done
    }

    func newestPlans() async -> [UUID] {
        let store = store
        return await Task.detached { (try? store.newestPlans()) ?? [] }.value
    }

    func workouts(on shelf: WorkoutShelf, done: DoneWorkouts, mixed count: Int = 5) -> [Workout] {
        switch shelf {
        case .mix: WorkoutShelf.mixed(count, saved: listedWorkouts, done: done.order, added: done.added, lead: justMade).compactMap(anyWorkout)
        case .recent: done.order.compactMap(workout)
        case .favorites: workouts.filter { $0.favoritedAt != nil }
        case .group(let group): (onDemand[group] ?? []).map { workout($0.id) ?? $0 }
        }
    }
}

private struct ShelfHeader: View {
    let title: String
    let route: WorkoutsView.Route
    let spoken: String

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 8) { heading; Spacer(minLength: 0); seeAll }
            VStack(alignment: .leading, spacing: 0) { heading; seeAll }
        }
    }

    private var heading: some View {
        Text(title).font(.flexTitle).foregroundStyle(Theme.text).accessibilityAddTraits(.isHeader)
    }

    private var seeAll: some View {
        NavigationLink(value: route) {
            HStack(spacing: 4) {
                Text("See all")
                Image(systemName: "chevron.right").font(.caption.weight(.semibold))
            }
            .font(.flexSubheadline)
            .foregroundStyle(Theme.textSecondary)
            .fixedSize()
            .frame(minHeight: 44)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(spoken)
    }
}

private struct ShelfPicker: View {
    @Binding var shelf: WorkoutShelf
    var mixTitle = "For you"

    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                ForEach(WorkoutShelf.all, id: \.self) { choice in
                    Button { shelf = choice } label: { FilterChip(title: title(choice), isOn: shelf == choice, symbol: choice == .favorites ? "heart" : nil) }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(shelf == choice ? .isSelected : [])
                }
            }
            .padding(.horizontal, 16)
        }
        .scrollIndicators(.hidden)
        .padding(.horizontal, -16)
        .sensoryFeedback(.selection, trigger: shelf)
    }

    private func title(_ shelf: WorkoutShelf) -> String {
        switch shelf {
        case .mix: mixTitle
        case .recent: "Recent"
        case .favorites: "Favorites"
        case .group(let group): group.title
        }
    }
}

private struct ShelfNote: View {
    let shelf: WorkoutShelf

    var body: some View {
        Text(shelf == .favorites ? "No favorites yet. Open a workout and tap the heart." : "Workouts you finish will appear here.")
            .foregroundStyle(Theme.textSecondary)
            .frame(maxWidth: .infinity, minHeight: 76, alignment: .leading)
    }
}

private struct WorkoutRow: View {
    @Environment(AppModel.self) private var model
    let workout: Workout
    let done: DoneWorkouts

    var body: some View {
        NavigationLink(value: WorkoutsView.Route.workout(workout.id)) {
            ShelfRow(title: workout.name, detail: detail, muscles: model.workoutMuscles[workout.id] ?? [], isFavorite: workout.favoritedAt != nil).card()
        }
        .buttonStyle(.plain)
    }

    private var detail: String {
        let count = workout.blocks.reduce(0) { $0 + $1.exercises.count }, exercises = "\(count) \(count == 1 ? "exercise" : "exercises")"
        if let day = done.days[workout.id] { return "Done \(day.ago(from: model.today.today)) · \(exercises)" }
        let length = workout.length.text ?? exercises
        return workout.createdBy == .flex ? "Ready-made · \(length)" : length.prefix(1).uppercased() + length.dropFirst()
    }
}

/// The muscles, a name and one line about it.
struct ShelfRow: View {
    let title: String
    let detail: String
    var muscles: [MuscleUse]?
    var isFavorite = false

    var body: some View {
        HStack(spacing: 14) {
            if let muscles { TinyBodyMap(muscles: muscles) }
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(title).font(.flexHeadline).foregroundStyle(Theme.text)
                    if isFavorite { Image(systemName: "heart.fill").font(.caption).foregroundStyle(Theme.strainOver).accessibilityLabel("Favorite") }
                }
                Text(detail).font(.flexSubheadline).foregroundStyle(Theme.textSecondary)
            }
            .multilineTextAlignment(.leading)
            Spacer(minLength: 0)
            Image(systemName: "chevron.right").foregroundStyle(Theme.textSecondary).accessibilityHidden(true)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(title), \(detail)\(isFavorite ? ", favorite" : "")")
        .contentShape(.rect)
    }
}
