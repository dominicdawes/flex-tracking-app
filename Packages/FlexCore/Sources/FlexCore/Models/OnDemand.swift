import Foundation

/// A single ready-made workout (S69), for a day that is not part of a plan. Like a
/// preset it lives in the app. It reaches the database once the user starts, edits
/// or likes it, always under the same id, so it is never there twice.
public struct OnDemandWorkout: Identifiable, Sendable {
    public enum Group: String, CaseIterable, Sendable {
        case warmUp, short, anywhere, conditioning, recovery

        public var title: String {
            switch self {
            case .warmUp: "Warm-up"
            case .short: "Short on time"
            case .anywhere: "Little equipment"
            case .conditioning: "Conditioning"
            case .recovery: "Recovery"
            }
        }
    }

    public let id: UUID
    public let group: Group
    let details: String
    let plan: PlanPreset.Plan

    public var exerciseNames: Set<String> { Set(plan.blocks.flatMap(\.exercises).map(\.name)) }

    /// `ids` finds the library's exercises by name. One that is missing is left out.
    public func made(ids: [String: UUID]) -> Workout {
        Workout(id: id, name: plan.name, notes: details, type: plan.type, createdBy: .flex, blocks: plan.blocks.compactMap { $0.made(ids: ids) })
    }
}

extension OnDemandWorkout {
    private typealias Preset = PlanPreset

    /// The last digits are the workout's number. Never give a number to another workout.
    private static func id(_ number: Int) -> UUID { UUID(uuidString: String(format: "F1E50000-0000-4000-8000-%012d", number))! }

    private static func circuit(_ rounds: Int, rest: Int, _ exercises: PlanPreset.Exercise...) -> PlanPreset.BlockPlan {
        PlanPreset.BlockPlan(type: .circuit, rounds: rounds, restSeconds: rest, exercises: exercises)
    }

    private static func make(_ number: Int, _ group: Group, _ name: String, _ type: WorkoutType, _ details: String, _ blocks: [PlanPreset.BlockPlan]) -> OnDemandWorkout {
        OnDemandWorkout(id: id(number), group: group, details: details, plan: PlanPreset.Plan(name: name, type: type, blocks: blocks))
    }

    public static let all: [OnDemandWorkout] = [
        make(1, .warmUp, "Dynamic warm-up", .mobility, "Gets you warm and loose before any workout.", [circuit(
            2, rest: 15, Preset.timed("Jumping Jacks", 2, 30), Preset.timed("Arm Circles", 2, 20), Preset.lift("Inchworm", 2, 6),
            Preset.lift("World's Greatest Stretch", 2, 6), Preset.lift("Bodyweight Squat", 2, 10)
        )]),
        make(2, .warmUp, "Shoulder warm-up", .mobility, "Light band work before pressing or pulling. Stop well before it gets hard.", [circuit(
            2, rest: 30, Preset.timed("Shoulder Circles", 2, 20), Preset.lift("Band Pull Apart", 2, 15), Preset.lift("External Rotation with Band", 2, 12),
            Preset.lift("Incline Push-Up", 2, 8)
        )]),
        make(3, .warmUp, "Hips and glutes warm-up", .mobility, "Before squats, deadlifts or a run.", [circuit(
            2, rest: 30, Preset.lift("Pelvic Tilt Into Bridge", 2, 10), Preset.lift("Standing Hip Circles", 2, 10), Preset.lift("Single Leg Glute Bridge", 2, 8),
            Preset.lift("Monster Walk", 2, 12)
        )]),
        make(4, .short, "Quick full body", .circuit, "One dumbbell and four moves, when there is no time for more.", [circuit(
            3, rest: 60, Preset.lift("Goblet Squat", 3, 10), Preset.lift("Pushups", 3, 10), Preset.lift("One-Arm Dumbbell Row", 3, 10), Preset.timed("Plank", 3, 30)
        )]),
        make(5, .short, "Quick core", .circuit, "Keep your lower back still through every rep.", [circuit(
            3, rest: 45, Preset.lift("Dead Bug", 3, 10), Preset.timed("Side Bridge", 3, 30), Preset.lift("Bicycle Crunch", 3, 16)
        )]),
        make(6, .anywhere, "No equipment", .circuit, "Needs only the floor and some room to walk.", [circuit(
            4, rest: 60, Preset.lift("Bodyweight Squat", 4, 15), Preset.lift("Pushups", 4, 10), Preset.lift("Bodyweight Walking Lunge", 4, 16),
            Preset.lift("Single Leg Glute Bridge", 4, 10), Preset.timed("Mountain Climbers", 4, 30)
        )]),
        make(7, .anywhere, "Two dumbbells", .lifting, "A whole-body strength day with one pair of dumbbells.", Preset.straight(
            Preset.lift("Dumbbell Squat", 3, 10), Preset.lift("Dumbbell Floor Press", 3, 10), Preset.lift("Bent Over Two-Dumbbell Row", 3, 10),
            Preset.lift("Stiff-Legged Dumbbell Deadlift", 3, 10), rest: 90
        ) + [Preset.superset(Preset.lift("Standing Dumbbell Press", 3, 10), Preset.lift("Hammer Curls", 3, 12))]),
        make(8, .conditioning, "Row and burpees", .circuit, "Row hard, get off, and keep the burpees steady.", [circuit(
            5, rest: 60, Preset.distance("Rowing, Stationary", 5, 250), Preset.lift("Burpees", 5, 8)
        )]),
        make(9, .conditioning, "Bike sprints", .hiit, "20 seconds all out, 10 seconds easy, twice through.", [
            PlanPreset.BlockPlan(type: .tabata, exercises: [Preset.timed("Bicycling, Stationary", 8, 20)]),
            PlanPreset.BlockPlan(type: .tabata, exercises: [Preset.timed("Bicycling, Stationary", 8, 20)]),
        ]),
        make(10, .recovery, "Cool-down stretch", .recovery, "Slow stretches after training or on a day off. Hold each one and breathe.", [circuit(
            2, rest: 15, Preset.timed("Cat Stretch", 2, 30), Preset.timed("Kneeling Hip Flexor", 2, 40), Preset.timed("Hamstring Stretch", 2, 40),
            Preset.timed("Chest And Front Of Shoulder Stretch", 2, 30)
        )]),
    ]
}

/// What a short list on the Workouts tab shows, and its page with everything (S69).
public enum WorkoutShelf: Hashable, Sendable {
    case mix, recent, favorites, group(OnDemandWorkout.Group)

    public static let all: [WorkoutShelf] = [.mix, .recent, .favorites] + OnDemandWorkout.Group.allCases.map(WorkoutShelf.group)

    /// About half the user's own: `lead`, the one they just made, then the one done last, the newest
    /// one they have not done, and then the others done, favorites and the rest. `added` is newest first.
    /// Ready-made ones come between them, one of each kind before a second, so both show
    /// without scrolling. `done` is newest first.
    public static func mixed(_ count: Int, saved: [Workout], done: [UUID], added: [UUID] = [], lead: UUID? = nil, ready: [OnDemandWorkout] = OnDemandWorkout.all) -> [UUID] {
        let known = Set(saved.map(\.id)), readyIds = Set(ready.map(\.id))
        var seen = Set<UUID>()
        let favorites = saved.filter { $0.favoritedAt != nil }.map(\.id)
        let finished = done.filter(known.contains), everDone = Set(done)
        let fresh = added.first { known.contains($0) && !readyIds.contains($0) && !everDone.contains($0) }
        let first = [lead.flatMap { known.contains($0) ? $0 : nil }, finished.first, fresh].compactMap(\.self)
        let own = (first + finished + favorites + saved.map(\.id).filter { !readyIds.contains($0) }).filter { seen.insert($0).inserted }
        var turns: [OnDemandWorkout.Group: Int] = [:]
        let unused = ready.filter { !seen.contains($0.id) }.map { workout in
            turns[workout.group, default: 0] += 1
            return (turn: turns[workout.group]!, id: workout.id)
        }
        let others = (1...max(1, ready.count)).flatMap { turn in unused.filter { $0.turn == turn }.map(\.id) }
        let mine = min(own.count, max((count + 1) / 2, count - others.count))
        let theirs = others.prefix(count - mine)
        return (0..<max(mine, theirs.count)).flatMap { place in [own.prefix(mine), theirs].compactMap { $0.dropFirst(place).first } }
    }
}

extension LocalDay {
    /// "today", "yesterday", "6 days ago" or "3 weeks ago"
    public func ago(from today: LocalDay) -> String {
        let days = max(0, today - self)
        return switch days {
        case 0: "today"
        case 1: "yesterday"
        case ..<14: "\(days) days ago"
        default: "\(days / 7) weeks ago"
        }
    }
}
