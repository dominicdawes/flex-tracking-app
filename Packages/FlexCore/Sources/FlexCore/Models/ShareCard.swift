import Foundation

/// What can lie on top of a shared photo (S13).
public enum ShareOverlay: String, CaseIterable, Sendable {
    case name, split, stats, lifts, muscles, record

    public var title: String {
        switch self {
        case .name: "Name"
        case .split: "Split"
        case .stats: "Stats"
        case .lifts: "Top lifts"
        case .muscles: "Muscles"
        case .record: "Record"
        }
    }
}

/// The facts of one finished workout for a shared photo. No notes, because a post is
/// public. The gym only shows on the location look, which the user has to pick.
public struct ShareCard: Equatable, Sendable {
    public struct Lift: Equatable, Identifiable, Sendable {
        public var id: UUID
        public var name: String
        /// "185 lb × 8 reps"
        public var text: String
        /// Its estimated max, in kilograms.
        public var kilograms: Double
        public var isRecord: Bool
    }

    public struct SplitDay: Equatable, Identifiable, Sendable {
        /// "Mon", or "Day 1" in a rotation
        public var id: String
        public var name: String

        public init(id: String, name: String) {
            self.id = id
            self.name = name
        }
    }

    /// A routine's days (C3). Empty for a finished workout.
    public var split: [SplitDay] = []
    public var name: String
    public var day: LocalDay
    public var seconds: Int
    public var sets: Int
    public var warmUps = 0
    public var exercises: Int
    public var kilograms: Double
    /// The best set of each exercise, heaviest first.
    public var lifts: [Lift]
    public var muscles: [MuscleUse]
    public var pose: StoryPose
    /// The finished workout. Nil for a routine.
    public var sessionId: UUID?
    public var gymId: UUID?
    public var gymName: String?
    public var end: Date?
    /// Nil until FLEX knows it.
    public var place: StoryPlace?
    /// Shows the location look before the place is known, with a button to find it.
    public var offersPlace = false

    /// `before` holds the best estimated max of each exercise up to this workout.
    /// The first time ever is not a record.
    public init(_ session: Session, before: [UUID: Double] = [:], settings: TrainingSettings = .init()) {
        sessionId = session.id
        name = session.name
        day = session.localDay
        (gymId, gymName, end) = (session.gymId, session.gymName, session.end)
        seconds = Int(session.activeSeconds ?? 0)
        sets = session.allSets.count
        warmUps = session.allSets.count { $0.type == .warmUp }
        kilograms = session.workingSets.reduce(0) { $0 + $1.volume }
        muscles = Training.muscleShares(of: session).uses()
        pose = session.storyPose
        var best: [UUID: Lift] = [:], names: Set<String> = []
        for exercise in session.blocks.flatMap(\.exercises) where !exercise.sets.isEmpty {
            names.insert(exercise.name)
            let id = exercise.exerciseId ?? exercise.id
            for set in exercise.sets where set.type != .warmUp {
                guard let load = set.load, let reps = set.reps,
                      let max = Training.oneRepMax(kilograms: load.total.kilograms, reps: reps, settings: settings), max > best[id]?.kilograms ?? 0
                else { continue }
                best[id] = Lift(id: id, name: exercise.name, text: set.text, kilograms: max, isRecord: before[id].map { max > $0 + 0.01 } ?? false)
            }
        }
        exercises = names.count
        lifts = best.values.sorted { ($0.kilograms, $1.name) > ($1.kilograms, $0.name) }
    }

    /// A routine, for sharing a split.
    public init(_ routine: Routine, workouts: [UUID: Workout], muscles: [MuscleUse], weekdays: [String], firstWeekday: Int) {
        (name, day, seconds, sets, kilograms, lifts) = (routine.name, LocalDay(number: 0), 0, 0, 0, [])
        self.muscles = muscles
        exercises = 0
        // Only when every workout agrees. A mixed week gets the statue.
        let poses = Set(routine.days.compactMap { $0.workoutId.flatMap { workouts[$0]?.storyPose } })
        pose = poses.count == 1 ? poses.first ?? .statue : .statue
        let days = routine.rotation == nil ? routine.days.sorted { ($0.weekday - firstWeekday + 7) % 7 < ($1.weekday - firstWeekday + 7) % 7 } : routine.days
        split = days.enumerated().map { index, day in
            let when = routine.rotation == nil && weekdays.count == 7 ? weekdays[(day.weekday - 1) % 7] : "Day \(index + 1)"
            return SplitDay(id: when, name: day.workoutId.map { workouts[$0]?.name ?? "Workout" } ?? "Active rest")
        }
        // Two workouts on one day share its line.
        split = split.reduce(into: []) { days, day in
            if let last = days.indices.last, days[last].id == day.id { days[last].name += " and \(day.name)" } else { days.append(day) }
        }
    }

    public var records: [Lift] { lifts.filter(\.isRecord) }

    /// Only the ones with something to show.
    /// Stickers from the workout, without what the look behind them already says.
    public func stickers(on look: ShareLook?) -> [ShareOverlay] {
        overlays.filter { overlay in
            switch (overlay, look) {
            case (.name, _), (.split, _), (.stats, .glance), (.lifts, .lifts), (.muscles, .muscles): false
            default: true
            }
        }
    }

    public var overlays: [ShareOverlay] {
        ShareOverlay.allCases.filter { overlay in
            switch overlay {
            case .name: !name.isEmpty
            case .split: !split.isEmpty
            case .stats: split.isEmpty
            case .lifts: !lifts.isEmpty
            case .muscles: !muscles.isEmpty
            case .record: !records.isEmpty
            }
        }
    }

    public func volume(in unit: WeightUnit) -> Int {
        Weight(hundredths: Int((kilograms * 100).rounded()), unit: .kg).converted(to: unit).hundredths / 100
    }

    /// For apps that take a picture without its words, such as Strava.
    public func caption(in unit: WeightUnit) -> String {
        if !split.isEmpty { return ([name] + split.map { "\($0.id): \($0.name)" }).joined(separator: "\n") }
        let volume = volume(in: unit)
        let facts = [
            seconds >= 60 ? "\(seconds / 60) min" : nil, "\(sets) \(sets == 1 ? "set" : "sets")", volume > 0 ? "\(volume.formatted()) \(unit.rawValue)" : nil,
        ]
        return ([name, facts.compactMap(\.self).joined(separator: " · ")] + records.prefix(3).map { "New best: \($0.name), \($0.text)" }).joined(separator: "\n")
    }
}
