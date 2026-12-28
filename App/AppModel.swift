import FlexCore
import FlexStore
import Foundation
import Observation

/// What the screens show. Every change is saved to the database first, then
/// updated in memory, so screens never wait for the whole library to reload.
@MainActor @Observable
final class AppModel {
    /// The whole library by name, with archived exercises.
    private(set) var exercises: [Exercise]
    private(set) var workouts: [Workout]
    private var exercisesById: [UUID: Exercise]
    private let store: FlexStore

    /// Everything the first screen needs, read away from the main thread.
    struct Loaded: Sendable {
        let store: FlexStore
        let exercises: [Exercise]
        let workouts: [Workout]

        nonisolated init(store: FlexStore) throws {
            self.store = store
            exercises = try store.exercises(includeArchived: true).sorted(by: AppModel.byName)
            workouts = try store.workouts()
        }
    }

    init(_ loaded: Loaded) {
        store = loaded.store
        exercises = loaded.exercises
        workouts = loaded.workouts
        exercisesById = Dictionary(uniqueKeysWithValues: loaded.exercises.map { ($0.id, $0) })
    }

    var activeExercises: [Exercise] {
        exercises.filter { $0.archivedAt == nil }
    }

    func exercise(_ id: UUID) -> Exercise? {
        exercisesById[id]
    }

    func save(_ exercise: Exercise) throws {
        try store.save(exercise)
        exercisesById[exercise.id] = exercise
        var changed = exercises.filter { $0.id != exercise.id }
        let place = changed.firstIndex { Self.byName(exercise, $0) } ?? changed.endIndex
        changed.insert(exercise, at: place)
        exercises = changed
    }

    func save(_ workout: Workout) throws {
        try store.save(workout)
        workouts = try store.workouts()
    }

    func deleteWorkout(_ id: UUID) throws {
        try store.deleteWorkout(id)
        workouts.removeAll { $0.id == id }
    }

    nonisolated private static func byName(_ a: Exercise, _ b: Exercise) -> Bool {
        a.name.localizedStandardCompare(b.name) == .orderedAscending
    }
}
