import FlexCore
import SwiftUI

struct WorkoutsView: View {
    @Environment(AppModel.self) private var model
    @State private var path = NavigationPath()
    @State private var builder: Workout?
    @State private var newExercise: Exercise?
    @State private var hasOpenedDetail = false

    enum Route: Hashable { case library }

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    TabHeader(lead: "Your", accent: "workouts")
                    VStack(spacing: 12) {
                        Button("Create workout") { builder = Workout(name: "") }
                            .buttonStyle(PrimaryButtonStyle())
                        Button("Create exercise") { newExercise = Exercise(name: "") }
                            .buttonStyle(SecondaryButtonStyle())
                    }
                    NavigationLink(value: Route.library) {
                        row("Exercise library", "\(model.activeExercises.count) exercises")
                    }
                    .buttonStyle(.plain)
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Saved workouts")
                            .font(.title3.weight(.semibold))
                            .foregroundStyle(Theme.text)
                            .accessibilityAddTraits(.isHeader)
                        if model.workouts.isEmpty {
                            Text("Workouts you create will appear here.").foregroundStyle(Theme.textSecondary)
                        }
                        ForEach(model.workouts) { workout in
                            Button { builder = workout } label: { row(workout.name, workout.summary) }
                                .buttonStyle(.plain)
                                .accessibilityHint("Opens the workout to edit it")
                        }
                    }
                }
                .padding(16)
            }
            .background(ScreenBackground())
            .toolbarVisibility(.hidden, for: .navigationBar)
            .navigationDestination(for: Route.self) { _ in LibraryView() }
            .navigationDestination(for: UUID.self) { ExerciseDetail(id: $0) }
        }
        .fullScreenCover(item: $builder) { WorkoutBuilder(workout: $0) }
        .sheet(item: $newExercise) { ExerciseEditor(exercise: $0) }
        .onAppear(perform: openDetail)
    }

    /// Opens the screen named in the launch arguments, for screenshots.
    private func openDetail() {
        guard !hasOpenedDetail, let detail = LaunchOptions.current.detail else { return }
        hasOpenedDetail = true
        switch detail {
        case .library: path.append(Route.library)
        case .exercise:
            if let exercise = model.exercises.first(where: { $0.name == "Seated Cable Rows" }) { path.append(exercise.id) }
        case .newExercise:
            newExercise = Exercise(
                name: "Grant Rows", pattern: .pull, defaultEquipment: .machine,
                muscles: [MuscleUse(.lats, .primary), MuscleUse(.middleBack, .primary), MuscleUse(.biceps, .secondary)]
            )
        case .workout, .workoutOrder, .blockTypes, .targets:
            builder = model.workouts.first { $0.name == "Push and pull" }
        case .profile: break
        }
    }

    private func row(_ title: String, _ detail: String) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.headline).foregroundStyle(Theme.text)
                Text(detail).font(.subheadline).foregroundStyle(Theme.textSecondary)
            }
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
        .navigationTitle("Exercise library")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            Button("New exercise", systemImage: "plus") { newExercise = Exercise(name: "") }
        }
        .sheet(item: $newExercise) { ExerciseEditor(exercise: $0) }
    }
}
