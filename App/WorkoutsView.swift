import FlexCore
import SwiftUI

struct WorkoutsView: View {
    @Environment(AppModel.self) private var model
    @State private var path = NavigationPath()
    @State private var builder: Building?
    @State private var routineDraft: RoutineDraft?
    @State private var newExercise: Exercise?
    @State private var asksAboutWorkout = false
    @State private var asksAboutRoutine = false
    @State private var hasOpenedDetail = false
    @State private var titleBottom: CGFloat = 0

    enum Route: Hashable { case library, routine(UUID), workout(UUID) }

    /// A workout to build, with unfinished changes from last time.
    private struct Building: Identifiable {
        var workout: Workout
        var draft: Workout?
        var id: UUID { workout.id }
    }

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 12) {
                    DisplayTitle(lead: "Your", accent: "workouts")
                        .largeTitle(bottom: $titleBottom)
                        .padding(.bottom, 12)
                    createButtons
                    unfinished
                    NavigationLink(value: Route.library) {
                        row { titles("Exercise library", "\(model.activeExercises.count) exercises") }
                    }
                    .buttonStyle(.plain)
                    .padding(.vertical, 12)
                    heading("Routines")
                    if model.routines.isEmpty { note("Plan which workout you do on each day of the week.") }
                    ForEach(model.routines) { routine in
                        NavigationLink(value: Route.routine(routine.id)) {
                            row { titles(routine.name, routine.isActive ? "Active · \(routine.weekSummary)" : routine.weekSummary) }
                        }
                        .buttonStyle(.plain)
                    }
                    heading("Saved workouts").padding(.top, 12)
                    if model.workouts.isEmpty { note("Workouts you create will appear here.") }
                    ForEach(model.workouts) { workout in
                        NavigationLink(value: Route.workout(workout.id)) { row { WorkoutLabel(workout: workout) } }
                            .buttonStyle(.plain)
                    }
                }
                .padding(16)
                .headerPage()
            }
            .collapsingHeader("Workouts", below: titleBottom)
            .profileButton()
            .tabBarRoom()
            .background(ScreenBackground())
            .navigationDestination(for: Route.self) { route in
                switch route {
                case .library: LibraryView()
                case .routine(let id): RoutinePage(id: id)
                case .workout(let id): WorkoutPage(id: id)
                }
            }
            .navigationDestination(for: UUID.self) { ExerciseDetail(id: $0) }
        }
        .fullScreenCover(item: $builder) { building in
            WorkoutBuilder(workout: building.workout, draft: building.draft) { model.keepWorkout($0, of: building.id) }
        }
        .fullScreenCover(item: $routineDraft) { RoutineFlow(draft: $0) }
        .sheet(item: $newExercise) { ExerciseEditor(exercise: $0) }
        .onAppear(perform: openDetail)
    }

    private var createButtons: some View {
        VStack(spacing: 12) {
            Button("Create workout") {
                if model.workoutDraft == nil { newWorkout() } else { asksAboutWorkout = true }
            }
            .buttonStyle(PrimaryButtonStyle())
            .confirmationDialog("You have an unfinished workout", isPresented: $asksAboutWorkout, titleVisibility: .visible) {
                Button("Continue it", action: continueWorkout)
                Button("Discard it and start over", role: .destructive) {
                    if let id = model.workoutDraft?.id { model.keepWorkout(nil, of: id) }
                    newWorkout()
                }
            }
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) { smallButtons }
                VStack(spacing: 12) { smallButtons }
            }
        }
    }

    @ViewBuilder
    private var smallButtons: some View {
        Button("Create routine") {
            if model.routineDraft == nil { routineDraft = RoutineDraft() } else { asksAboutRoutine = true }
        }
        .buttonStyle(SecondaryButtonStyle())
        .confirmationDialog("You have an unfinished routine", isPresented: $asksAboutRoutine, titleVisibility: .visible) {
            Button("Continue it") { routineDraft = model.routineDraft }
            Button("Discard it and start over", role: .destructive) {
                if let id = model.routineDraft?.id { model.keepRoutine(nil, of: id) }
                routineDraft = RoutineDraft()
            }
        }
        Button("Create exercise") { newExercise = Exercise(name: "") }
            .buttonStyle(SecondaryButtonStyle())
    }

    @ViewBuilder
    private var unfinished: some View {
        if let draft = model.workoutDraft {
            Button(action: continueWorkout) {
                row { titles("Continue \(draft.name.isEmpty ? "new workout" : draft.name)", "Not saved yet · \(draft.summary)") }
            }
            .buttonStyle(.plain)
        }
        if let draft = model.routineDraft {
            Button { routineDraft = draft } label: {
                row { titles("Continue \(draft.routine.name.isEmpty ? "new routine" : draft.routine.name)", "Routine not saved yet") }
            }
            .buttonStyle(.plain)
        }
    }

    private func newWorkout() {
        builder = Building(workout: Workout(name: ""))
    }

    private func continueWorkout() {
        guard let draft = model.workoutDraft else { return }
        builder = Building(workout: model.workout(draft.id) ?? Workout(id: draft.id, name: ""), draft: draft)
    }

    /// Opens the screen named in the launch arguments, for screenshots.
    private func openDetail() {
        guard !hasOpenedDetail, let detail = LaunchOptions.current.detail else { return }
        hasOpenedDetail = true
        func open(_ name: String) { builder = model.workouts.first { $0.name == name }.map { Building(workout: $0) } }
        switch detail {
        case .library: path.append(Route.library)
        case .workoutPage: if let legs = model.workouts.first(where: { $0.name == "Leg day" }) { path.append(Route.workout(legs.id)) }
        case .exercise, .quickAdd, .exerciseMachine, .exerciseBar, .bar, .exerciseArt:
            let name = detail == .exerciseArt ? "Standing Cable Chest Press" : [.exerciseBar, .bar].contains(detail) ? "Barbell Bench Press - Medium Grip" : "Seated Cable Rows"
            if let exercise = model.exercises.first(where: { $0.name == name }) { path.append(exercise.id) }
        case .newExercise:
            newExercise = Exercise(
                name: "Grant Rows", pattern: .pull, defaultEquipment: .machine,
                muscles: [MuscleUse(.lats, .primary), MuscleUse(.middleBack, .primary), MuscleUse(.biceps, .secondary)]
            )
        case .workout, .workoutOrder, .blockTypes, .targets, .gyms, .machine: open("Push and pull")
        case .blockOptions: open("Engine circuit")
        case .routine, .planCalendar: if let first = model.routines.first { path.append(Route.routine(first.id)) }
        case .routineName, .routineDays, .routineFill, .routineWeek, .routineFinish: openRoutineStep(detail)
        default: break
        }
    }

    private func openRoutineStep(_ detail: DetailScreen) {
        guard let routine = model.routines.first else { return }
        var draft = RoutineDraft(editing: routine)
        switch detail {
        case .routineName: draft = RoutineDraft()
        case .routineDays: draft.goBack()
        case .routineFill: draft.open(weekday: 2)
        case .routineFinish: draft.advance()
        default: break
        }
        routineDraft = draft
    }

    private func heading(_ title: String) -> some View {
        Text(title).font(.flexTitle).foregroundStyle(Theme.text).accessibilityAddTraits(.isHeader)
    }

    private func note(_ text: String) -> some View {
        Text(text).foregroundStyle(Theme.textSecondary)
    }

    private func titles(_ title: String, _ detail: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.flexHeadline).foregroundStyle(Theme.text)
            Text(detail).font(.flexSubheadline).foregroundStyle(Theme.textSecondary)
        }
    }

    private func row(@ViewBuilder label: () -> some View) -> some View {
        HStack(spacing: 12) {
            label()
            Spacer(minLength: 0)
            Image(systemName: "chevron.right").foregroundStyle(Theme.textSecondary).accessibilityHidden(true)
        }
        .card()
        .contentShape(.rect)
    }
}

private struct LibraryView: View {
    @State private var newExercise: Exercise?

    var body: some View {
        ExerciseList { exercise in
            NavigationLink(value: exercise.id) { ExerciseLabel(exercise: exercise) }
        }
        .tabBarRoom()
        .navigationTitle("Exercise library")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            Button("New exercise", systemImage: "plus") { newExercise = Exercise(name: "") }
        }
        .sheet(item: $newExercise) { ExerciseEditor(exercise: $0) }
    }
}
