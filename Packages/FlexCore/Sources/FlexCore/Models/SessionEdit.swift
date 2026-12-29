import Foundation

/// A finished workout while the user corrects it, or one they did on paper (N3).
/// Nothing is saved until `result` is.
public struct SessionEdit: Equatable, Identifiable, Sendable {
    public private(set) var session: Session
    public let isNew: Bool
    /// When it began. The sets move with it.
    public var start: Date
    /// Without pauses.
    public var minutes: Int
    private let original: Session
    private let originalMinutes: Int

    public var id: UUID { session.id }

    public init(_ session: Session, isNew: Bool = false) {
        self.session = session
        self.isNew = isNew
        original = session
        start = session.start
        originalMinutes = max(1, Int(((session.activeSeconds ?? 3_600) / 60).rounded()))
        minutes = originalMinutes
    }

    /// Fills in every planned set of a workout done on paper, from the plan and last time.
    public init(logging workout: LiveWorkout, minutes: Int, setup: (SessionExercise) -> LoadSetup) {
        var filled = workout
        for exercise in workout.exercises {
            let setup = setup(exercise)
            for target in exercise.targets {
                if let log = workout.finished(target.id, entry: workout.entry(for: target.id, setup: setup), at: workout.session.start) { filled.apply(log) }
            }
        }
        self.init(filled.session, isNew: true)
        self.minutes = max(1, minutes)
    }

    public var hasChanges: Bool { isNew || session != original || start != original.start || minutes != originalMinutes }

    // MARK: Details

    public var name: String {
        get { session.name }
        set { session.name = newValue }
    }

    public var notes: String {
        get { session.notes }
        set { session.notes = newValue }
    }

    public var rpe: Double? {
        get { session.rpe }
        set { session.rpe = newValue }
    }

    // MARK: Sets

    public func set(_ id: UUID) -> SetLog? { session.allSets.first { $0.id == id } }

    public mutating func change(_ setId: UUID, _ edit: (inout SetEntry) -> Void) {
        update(exerciseWithSet: setId) { exercise in
            guard let index = exercise.sets.firstIndex(where: { $0.id == setId }) else { return }
            let old = exercise.sets[index]
            var entry = SetEntry(old)
            edit(&entry)
            guard entry != SetEntry(old) else { return }
            exercise.sets[index] = entry.log(id: old.id, at: old.completedAt, replacing: old)
        }
    }

    /// Repeats the last set, or starts with 8 reps.
    public mutating func addSet(to exerciseId: UUID, id: UUID = UUID()) {
        let first = original.start
        update { exercise in
            guard exercise.id == exerciseId else { return }
            var set = exercise.sets.last ?? SetLog(reps: 8, completedAt: first)
            (set.id, set.revision, set.note, set.rpe) = (id, 1, "", nil)
            exercise.sets.append(set)
        }
    }

    public mutating func delete(set id: UUID) {
        update(exerciseWithSet: id) { $0.sets.removeAll { $0.id == id } }
    }

    // MARK: Exercises

    public mutating func add(_ exercise: Exercise, id: UUID = UUID()) {
        let new = SessionExercise(
            id: id, exerciseId: exercise.id, name: exercise.name, muscles: exercise.muscles, sets: [SetLog(reps: 8, completedAt: original.start)]
        )
        session.blocks.append(SessionBlock(exercises: [new]))
    }

    public mutating func delete(exercise id: UUID) {
        for index in session.blocks.indices { session.blocks[index].exercises.removeAll { $0.id == id } }
        session.blocks.removeAll { $0.exercises.isEmpty }
    }

    private mutating func update(exerciseWithSet setId: UUID? = nil, _ edit: (inout SessionExercise) -> Void) {
        for block in session.blocks.indices {
            for index in session.blocks[block].exercises.indices
            where setId == nil || session.blocks[block].exercises[index].sets.contains(where: { $0.id == setId }) {
                edit(&session.blocks[block].exercises[index])
            }
        }
    }

    // MARK: Saving

    /// Why it cannot be saved yet.
    public func problem(at now: Date) -> String? {
        if name.allSatisfy(\.isWhitespace) { return "Give the workout a name." }
        if session.allSets.isEmpty { return "Add at least one set." }
        if session.allSets.contains(where: { SetEntry($0).isEmpty }) { return "Every set needs reps, a time or a distance." }
        if !(1...1_440).contains(minutes) { return "The time must be between 1 minute and 24 hours." }
        if (isNew || start != original.start || minutes != originalMinutes) && result.end! > now { return "The workout must end before now." }
        return nil
    }

    /// The workout to save. Its sets and pauses keep their place when the start
    /// or length changes. A new workout spreads its sets evenly.
    public var result: Session {
        var done = session
        done.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        done.start = start
        if isNew {
            done.end = start + Double(minutes) * 60
            let step = Double(minutes) * 60 / Double(max(session.allSets.count, 1))
            var count = 0.0
            done.mapSets { set in
                count += 1
                set.completedAt = start + (count * step).rounded(.down)
            }
            return done
        }
        let active = original.activeSeconds ?? 0
        let scale = minutes == originalMinutes || active <= 0 ? 1 : Double(minutes) * 60 / active
        func moved(_ date: Date) -> Date { start + (date.timeIntervalSince(original.start) * scale * 1_000).rounded() / 1_000 }
        if start != original.start || scale != 1 {
            done.end = original.end.map(moved)
            done.pauses = original.pauses.map { Pause(start: moved($0.start), end: $0.end.map(moved)) }
            done.mapSets { $0.completedAt = moved($0.completedAt) }
        }
        if done.end == nil || active <= 0 { done.end = start + Double(minutes) * 60 }
        if hasChanges { done.revision = original.revision + 1 }
        return done
    }
}

extension Session {
    fileprivate mutating func mapSets(_ edit: (inout SetLog) -> Void) {
        for block in blocks.indices {
            for exercise in blocks[block].exercises.indices {
                for set in blocks[block].exercises[exercise].sets.indices { edit(&blocks[block].exercises[exercise].sets[set]) }
            }
        }
    }
}
