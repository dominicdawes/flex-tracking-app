import Foundation

/// How a week is divided (S11).
public enum Split: String, CaseIterable, Sendable {
    case fullBody, upperLower, pushPullLegs

    public var title: String {
        switch self {
        case .fullBody: "Full body"
        case .upperLower: "Upper/Lower"
        case .pushPullLegs: "Push, pull, legs"
        }
    }

    /// Each muscle about twice a week.
    public static func suggested(days: Int) -> Split {
        switch days {
        case ...3: .fullBody
        case 4: .upperLower
        default: .pushPullLegs
        }
    }

    fileprivate var parts: [(name: String, slots: [PlanGenerator.Slot])] {
        switch self {
        case .fullBody: [("Full body", [.squat, .press, .row, .hinge, .shoulders, .core])]
        case .upperLower:
            [("Upper", [.press, .row, .overhead, .pulldown, .shoulders, .biceps, .triceps]), ("Lower", [.squat, .hinge, .lunge, .hamstrings, .calves, .core])]
        case .pushPullLegs:
            [
                ("Push", [.press, .overhead, .incline, .shoulders, .triceps]), ("Pull", [.row, .pulldown, .rearDelts, .biceps]),
                ("Legs", [.squat, .hinge, .lunge, .hamstrings, .calves, .core]),
            ]
        }
    }
}

/// Builds a week from a split and the equipment the user has (S11, S17). The
/// result is ordinary workouts, for the user to change.
public enum PlanGenerator {
    fileprivate enum Slot {
        case squat, hinge, lunge, press, incline, overhead, row, pulldown, shoulders, rearDelts, biceps, triceps, hamstrings, calves, core

        /// The best first. Later ones need less equipment, or fill the second time in a week.
        var choices: [String] {
            switch self {
            case .squat: ["Barbell Squat", "Leg Press", "Goblet Squat", "Dumbbell Squat", "Bodyweight Squat"]
            case .hinge: ["Romanian Deadlift", "Barbell Hip Thrust", "Stiff-Legged Dumbbell Deadlift", "One-Arm Kettlebell Swings", "Butt Lift (Bridge)"]
            case .lunge: ["Dumbbell Lunges", "Split Squat with Dumbbells", "Barbell Lunge", "Bodyweight Walking Lunge"]
            case .press: ["Barbell Bench Press - Medium Grip", "Dumbbell Bench Press", "Machine Bench Press", "Pushups"]
            case .incline: ["Incline Dumbbell Press", "Barbell Incline Bench Press - Medium Grip", "Leverage Incline Chest Press", "Push-Ups With Feet Elevated"]
            case .overhead: ["Dumbbell Shoulder Press", "Barbell Shoulder Press", "Machine Shoulder (Military) Press", "Shoulder Press - With Bands", "Handstand Push-Ups"]
            case .row: ["Bent Over Barbell Row", "Seated Cable Rows", "One-Arm Dumbbell Row", "Inverted Row"]
            case .pulldown: ["Wide-Grip Lat Pulldown", "Pullups", "Chin-Up"]
            case .shoulders: ["Side Lateral Raise", "Seated Side Lateral Raise", "Lateral Raise - With Bands"]
            case .rearDelts: ["Face Pull", "Reverse Flyes", "Seated Bent-Over Rear Delt Raise", "Band Pull Apart"]
            case .biceps: ["Barbell Curl", "Hammer Curls", "Dumbbell Bicep Curl", "Cable Hammer Curls - Rope Attachment"]
            case .triceps: ["Triceps Pushdown", "Dumbbell One-Arm Triceps Extension", "Close-Grip Barbell Bench Press", "Bench Dips"]
            case .hamstrings: ["Lying Leg Curls", "Seated Leg Curl", "Ball Leg Curl"]
            case .calves: ["Standing Calf Raises", "Seated Calf Raise", "Standing Dumbbell Calf Raise", "Calf Raises - With Bands"]
            case .core: ["Hanging Leg Raise", "Cable Crunch", "Plank", "Reverse Crunch"]
            }
        }

        var isHeavy: Bool {
            switch self {
            case .squat, .hinge, .press, .overhead, .row, .pulldown: true
            default: false
            }
        }
    }

    /// Every exercise it can pick, for a test against the library.
    static let exerciseNames = Set(Split.allCases.flatMap(\.parts).flatMap(\.slots).flatMap(\.choices))

    /// One workout for each training day, in order. A workout comes back when
    /// there are more days than different ones. `ids` finds the library's
    /// exercises by name.
    public static func workouts(
        for split: Split, days: Int, equipment: Set<EquipmentKind>?, goals: [Goal], ids: [String: UUID], library: [Exercise]
    ) -> (workouts: [Workout], order: [UUID]) {
        let known = Dictionary(library.map { ($0.id, $0) }) { first, _ in first }, parts = split.parts
        let count = min(days, parts.count * (split == .fullBody ? 3 : 2))
        let isStrength = goals.contains(.getStronger)
        var used: [String: Int] = [:]

        func pick(_ slot: Slot, taken: Set<UUID>) -> UUID? {
            let options = slot.choices.compactMap { name in ids[name].flatMap { known[$0] } }
                .filter { $0.archivedAt == nil && $0.canBeDone(with: equipment) && !taken.contains($0.id) }
            // Another one the second time, so the week has some variety.
            let least = options.map { used[$0.id.uuidString] ?? 0 }.min()
            let choice = options.first { used[$0.id.uuidString] ?? 0 == least }
            if let choice { used[choice.id.uuidString, default: 0] += 1 }
            return choice?.id
        }

        func block(_ slot: Slot, _ id: UUID) -> Block {
            let isTimed = known[id]?.pattern == .hold && slot == .core
            let (sets, reps, rest) = slot.isHeavy ? (isStrength ? (4, 5, 180) : (3, 8, 120)) : (3, 12, 60)
            let targets = (0..<sets).map { _ in isTimed ? SetTarget(seconds: 40) : SetTarget(reps: reps) }
            return Block(type: .straight, restSeconds: rest, exercises: [BlockExercise(exerciseId: id, targets: targets)])
        }

        let workouts = (0..<count).map { index in
            let part = parts[index % parts.count], round = index / parts.count
            var taken = Set<UUID>()
            let blocks = part.slots.compactMap { slot in
                pick(slot, taken: taken).map { id in
                    taken.insert(id)
                    return block(slot, id)
                }
            }
            let letter = count > parts.count ? " " + ["A", "B", "C"][round] : ""
            return Workout(name: part.name + letter, type: .lifting, blocks: blocks)
        }
        return (workouts, count == 0 ? [] : (0..<days).map { workouts[$0 % count].id })
    }
}
