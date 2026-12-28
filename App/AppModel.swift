import FlexCore
import FlexStore
import Foundation
import Observation

/// What the screens show. Every change is saved to the database first.
@MainActor @Observable
final class AppModel {
    /// The whole library by name, with archived exercises.
    private(set) var exercises: [Exercise] = []
    private(set) var workouts: [Workout] = []
    private var exercisesById: [UUID: Exercise] = [:]
    private let store: FlexStore

    init(store: FlexStore) throws {
        self.store = store
        try reloadExercises()
        workouts = try store.workouts()
    }

    var activeExercises: [Exercise] {
        exercises.filter { $0.archivedAt == nil }
    }

    func exercise(_ id: UUID) -> Exercise? {
        exercisesById[id]
    }

    func save(_ exercise: Exercise) throws {
        try store.save(exercise)
        try reloadExercises()
    }

    func save(_ workout: Workout) throws {
        try store.save(workout)
        workouts = try store.workouts()
    }

    func deleteWorkout(_ id: UUID) throws {
        try store.deleteWorkout(id)
        workouts = try store.workouts()
    }

    private func reloadExercises() throws {
        exercises = try store.exercises(includeArchived: true)
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        exercisesById = Dictionary(uniqueKeysWithValues: exercises.map { ($0.id, $0) })
    }
}
