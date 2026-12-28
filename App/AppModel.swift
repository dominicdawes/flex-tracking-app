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
    private(set) var profile: Profile
    /// The newest entries, or nil when the user has none.
    private(set) var bodyWeight: BodyWeight?
    private(set) var bodyFat: BodyFat?
    private var exercisesById: [UUID: Exercise]
    private let store: FlexStore

    /// Everything the first screen needs, read away from the main thread.
    struct Loaded: Sendable {
        let store: FlexStore
        let exercises: [Exercise]
        let workouts: [Workout]
        let profile: Profile
        let bodyWeight: BodyWeight?
        let bodyFat: BodyFat?

        nonisolated init(store: FlexStore) throws {
            self.store = store
            exercises = try store.exercises(includeArchived: true).sorted(by: AppModel.byName)
            workouts = try store.workouts()
            profile = try store.profile()
            bodyWeight = try store.bodyWeights().last
            bodyFat = try store.bodyFats().last
        }
    }

    init(_ loaded: Loaded) {
        store = loaded.store
        exercises = loaded.exercises
        workouts = loaded.workouts
        profile = loaded.profile
        bodyWeight = loaded.bodyWeight
        bodyFat = loaded.bodyFat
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

    func save(_ profile: Profile) throws {
        try store.save(profile)
        self.profile = profile
    }

    /// A second entry on the same day corrects the first one.
    func save(_ weight: Weight) throws {
        let id = bodyWeight.flatMap { Calendar.current.isDateInToday($0.date) ? $0.id : nil }
        let entry = BodyWeight(id: id ?? UUID(), date: .now, weight: weight)
        try store.save(entry)
        bodyWeight = entry
    }

    func saveBodyFat(_ percent: Double) throws {
        let id = bodyFat.flatMap { Calendar.current.isDateInToday($0.date) ? $0.id : nil }
        let entry = BodyFat(id: id ?? UUID(), date: .now, percent: percent)
        try store.save(entry)
        bodyFat = entry
    }

    nonisolated private static func byName(_ a: Exercise, _ b: Exercise) -> Bool {
        a.name.localizedStandardCompare(b.name) == .orderedAscending
    }
}
