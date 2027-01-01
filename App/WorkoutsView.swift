import FlexCore
import SwiftUI

struct WorkoutsView: View {
    @Environment(AppModel.self) private var model
    @State private var path = NavigationPath()
    @State private var builder: Building?
    @State private var routineDraft: RoutineDraft?
    @State private var newExercise: Exercise?
    @State private var programDraft: ProgramDraft?
    @State private var error: String?
    @State private var asksAboutWorkout = false
    @State private var asksAboutRoutine = false
    @State private var hasOpenedDetail = false
    @State private var picksPlan = false
    @State private var openedPlan: OpenedPlan?
    @State private var titleBottom: CGFloat = 0
    @State private var onlyFavorites = false

    enum Route: Hashable { case library, dictionary, routine(UUID), workout(UUID), program(UUID), presets, preset(String), season(String) }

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
                    .padding(.top, 12)
                    NavigationLink(value: Route.dictionary) {
                        row { titles("Dictionary", "\(GymTerm.all.count) gym words, such as superset, RPE and tempo") }
                    }
                    .buttonStyle(.plain)
                    NavigationLink(value: Route.presets) {
                        row { titles("Ready-made plans", "\(PlanPreset.all.count + SeasonPlan.all.count) plans, such as PPL, 5×5 and Hyrox") }
                    }
                    .buttonStyle(.plain)
                    Button { picksPlan = true } label: {
                        row { titles("Add a plan from a file", "From another FLEX user") }
                    }
                    .buttonStyle(.plain)
                    .padding(.bottom, 12)
                    heading("Routines")
                    if model.listedRoutines.isEmpty { note("Plan which workout you do on each day of the week.") }
                    ForEach(model.listedRoutines) { routine in
                        RoutineCard(routine: routine, onModify: modify) { error = $0 }
                    }
                    HStack {
                        heading("Programs")
                        Spacer(minLength: 8)
                        Button { programDraft = newProgram } label: {
                            Image(systemName: "plus").foregroundStyle(Theme.accentText).frame(width: 44, height: 44).contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Create program")
                    }
                    .padding(.top, 12)
                    if model.programs.isEmpty { note("Pick a routine for each week, up to a game or a contest.") }
                    ForEach(model.programs) { program in
                        NavigationLink(value: Route.program(program.id)) { row { titles(program.name, program.summary) } }.buttonStyle(.plain)
                    }
                    savedHeading.padding(.top, 12)
                    if model.workouts.isEmpty {
                        note("Workouts you create will appear here.")
                    } else if onlyFavorites, savedWorkouts.isEmpty {
                        note("No favorites yet. Open a workout and tap the heart.")
                    }
                    ForEach(savedWorkouts) { workout in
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
                case .dictionary: DictionaryPage()
                case .routine(let id): RoutinePage(id: id)
                case .workout(let id): WorkoutPage(id: id)
                case .program(let id): ProgramPage(id: id)
                case .presets: PresetsPage()
                case .preset(let id): PresetPage(id: id, onAdd: added)
                case .season(let id): SeasonPlanPage(id: id) { program in
                    if !path.isEmpty { path.removeLast() }
                    path.append(Route.program(program.id))
                }
                }
            }
            .navigationDestination(for: UUID.self) { ExerciseDetail(id: $0) }
        }
        .fullScreenCover(item: $builder) { building in
            WorkoutBuilder(workout: building.workout, draft: building.draft) { model.keepWorkout($0, of: building.id) }
        }
        .fullScreenCover(item: $routineDraft) { RoutineFlow(draft: $0) }
        .fullScreenCover(item: $programDraft) { ProgramBuilder(draft: $0) }
        .errorAlert($error)
        .onChange(of: model.wantsNewWorkout, initial: true) { _, wants in
            guard wants else { return }
            model.wantsNewWorkout = false
            if model.workoutDraft == nil { newWorkout() } else { asksAboutWorkout = true }
        }
        .fileImporter(isPresented: $picksPlan, allowedContentTypes: [.flexPlan, .json]) { result in
            switch result {
            case .success(let file): model.planToOpen = file
            case .failure(let failure): error = failure.localizedDescription
            }
        }
        // From the picker, or from a file that was tapped in Messages, Mail or Files.
        .task(id: model.planToOpen) { await openPlan() }
        .sheet(item: $openedPlan) { opened in
            PlanFilePreview(opened: opened) { page in if let page { path.append(page) } }
        }
        .sheet(item: $newExercise) { ExerciseEditor(exercise: $0) }
        .onAppear(perform: openDetail)
    }

    private var savedWorkouts: [Workout] { onlyFavorites ? model.listedWorkouts.filter { $0.favoritedAt != nil } : model.listedWorkouts }

    private var savedHeading: some View {
        ViewThatFits(in: .horizontal) {
            HStack { heading("Saved workouts"); Spacer(minLength: 8); favoritesFilter }
            VStack(alignment: .leading, spacing: 8) { heading("Saved workouts"); favoritesFilter }
        }
    }

    @ViewBuilder
    private var favoritesFilter: some View {
        if !model.workouts.isEmpty {
            Button { onlyFavorites.toggle() } label: { FilterChip(title: "Favorites", isOn: onlyFavorites, symbol: "heart") }
                .buttonStyle(.plain)
                .accessibilityAddTraits(onlyFavorites ? .isSelected : [])
        }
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

    @AppStorage("weekStart") private var weekStart = WeekStart.local

    /// It starts with the next whole week.
    private var newProgram: ProgramDraft {
        let today = LocalDay(.now, in: .current), first = today.weekStart(firstWeekday: weekStart.weekday)
        let days = first == today ? 0 : first + 7 - today
        return ProgramDraft(start: Calendar.current.date(byAdding: .day, value: days, to: .now) ?? .now)
    }

    private func openPlan() async {
        guard let file = model.planToOpen else { return }
        do {
            let opened = try await OpenedPlan.read(file, library: model.exercises)
            openedPlan = opened
        } catch {
            self.error = OpenedPlan.text(error)
        }
        model.planToOpen = nil
    }

    /// The card's menu (S12): makes the copy, and opens it.
    private func modify(_ routine: Routine) {
        do { show(try model.modify(routine), edits: true) } catch { self.error = error.localizedDescription }
    }

    /// A ready-made plan's page gives way to the routine it became.
    private func added(_ routine: Routine, edits: Bool) {
        if !path.isEmpty { path.removeLast() }
        show(routine, edits: edits)
    }

    private func show(_ routine: Routine, edits: Bool) {
        path.append(Route.routine(routine.id))
        if edits { routineDraft = RoutineDraft(editing: routine) }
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
        case .exercise, .quickAdd, .exerciseMachine, .exerciseBar, .bar, .exerciseArt, .progression:
            let name = detail == .exerciseArt ? "Standing Cable Chest Press" : [.exerciseBar, .bar].contains(detail) ? "Barbell Bench Press - Medium Grip" : "Seated Cable Rows"
            if let exercise = model.exercises.first(where: { $0.name == name }) { path.append(exercise.id) }
        case .newExercise:
            newExercise = Exercise(
                name: "Grant Rows", pattern: .pull, defaultEquipment: .machine,
                muscles: [MuscleUse(.lats, .primary), MuscleUse(.middleBack, .primary), MuscleUse(.biceps, .secondary)]
            )
        case .workout, .workoutOrder, .blockTypes, .targets, .gyms, .machine: open("Push and pull")
        case .blockOptions: open("Engine circuit")
        case .seasonPlan, .seasonPlanDetails: path.append(Route.season("powerlifting"))
        case .planPreview:
            // Sent under another name, so its own exercise is new here.
            if let routine = model.routines.first(where: { !$0.workoutIds.isEmpty }) {
                openedPlan = OpenedPlan(model.planFile(routine), library: model.exercises.filter { $0.createdBy == .flex })
            }
        case .routine, .routineDetails, .planCalendar, .shareSplit: if let first = model.routines.first { path.append(Route.routine(first.id)) }
        case .presets: path.append(Route.presets)
        case .dictionary, .dictionaryTempo, .dictionaryTerm: path.append(Route.dictionary)
        case .preset, .presetDetails: path.append(Route.preset(PlanPreset.all[0].id))
        case .program, .programDetails:
            guard var camp = model.programs.first else { return }
            camp.isActive = true
            try? model.save(camp)
            path.append(Route.program(camp.id))
        case .programBuilder: programDraft = model.programs.first.map { ProgramDraft(editing: $0, now: .now) }
        case .routineName, .routineDays, .routineFill, .routineWeek, .routineFinish, .planMaker, .rotation: openRoutineStep(detail)
        default: break
        }
    }

    private func openRoutineStep(_ detail: DetailScreen) {
        guard let routine = model.routines.first else { return }
        var draft = RoutineDraft(editing: routine)
        switch detail {
        case .routineName: draft = RoutineDraft()
        case .routineDays, .planMaker: draft.goBack()
        case .rotation: draft.setRotation(true)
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

/// A routine with its menu (S12).
private struct RoutineCard: View {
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
