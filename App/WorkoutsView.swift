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
    /// Room for one more workout before the second block runs off the screen.
    @State private var isTall = false

    enum Route: Hashable { case library, dictionary, workouts(WorkoutShelf), routine(UUID), workout(UUID), program(UUID), presets, preset(String), season(String) }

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
                        .padding(.bottom, 4)
                    createCard
                    PlanShelf(onContinue: { routineDraft = model.routineDraft }).padding(.top, 4)
                    WorkoutList(rows: isTall ? 5 : 4, onContinue: continueWorkout).padding(.top, 4)
                }
                .padding(16)
                .headerPage()
            }
            .onGeometryChange(for: Bool.self) { $0.size.height + $0.safeAreaInsets.top + $0.safeAreaInsets.bottom > 900 } action: { isTall = $0 }
            .collapsingHeader("Workouts", below: titleBottom)
            .profileButton() // keeps the corner it has on every tab
            .toolbar {
                ToolbarItem(placement: .primaryAction) { more }
                ToolbarSpacer(.fixed, placement: .primaryAction)
            }
            .tabBarRoom()
            .background(ScreenBackground())
            .navigationDestination(for: Route.self) { route in
                switch route {
                case .library: LibraryView()
                case .dictionary: DictionaryPage()
                case .routine(let id): RoutinePage(id: id)
                case .workout(let id): WorkoutPage(id: id)
                case .program(let id): ProgramPage(id: id)
                case .workouts(let shelf): AllWorkoutsPage(shelf: shelf, onNew: createWorkout)
                case .presets: PresetsPage(onModify: modify)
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
        .onChange(of: model.wantsNew, initial: true) { _, wanted in
            guard let wanted else { return }
            model.wantsNew = nil
            switch wanted {
            case .workout: createWorkout()
            case .routine: newRoutine()
            case .program: programDraft = newProgram
            }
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

    /// What is neither a plan nor a workout, in a menu beside the profile button.
    private var more: some View {
        Menu {
            Button("Exercise library", systemImage: "dumbbell") { path.append(Route.library) }
            Button("Dictionary", systemImage: "character.book.closed") { path.append(Route.dictionary) }
            Divider()
            Button("Create exercise", systemImage: "plus") { newExercise = Exercise(name: "") }
            Button("Add a plan from a file", systemImage: "square.and.arrow.down") { picksPlan = true }
        } label: {
            Image(systemName: "line.3.horizontal").foregroundStyle(Theme.text)
        }
        .accessibilityLabel("Library and more")
    }

    private var createCard: some View {
        CreateCard()
            .confirmationDialog("You have an unfinished workout", isPresented: $asksAboutWorkout, titleVisibility: .visible) {
                Button("Continue it", action: continueWorkout)
                Button("Discard it and start over", role: .destructive) {
                    if let id = model.workoutDraft?.id { model.keepWorkout(nil, of: id) }
                    newWorkout()
                }
            }
            .confirmationDialog("You have an unfinished routine", isPresented: $asksAboutRoutine, titleVisibility: .visible) {
                Button("Continue it") { routineDraft = model.routineDraft }
                Button("Discard it and start over", role: .destructive) {
                    if let id = model.routineDraft?.id { model.keepRoutine(nil, of: id) }
                    routineDraft = RoutineDraft()
                }
            }
    }

    private func createWorkout() {
        if model.workoutDraft == nil { newWorkout() } else { asksAboutWorkout = true }
    }

    private func newRoutine() {
        if model.routineDraft == nil { routineDraft = RoutineDraft() } else { asksAboutRoutine = true }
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
        case .allWorkouts: path.append(Route.workouts(.mix))
        case .onDemand: path.append(Route.workout(OnDemandWorkout.all[3].id))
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
