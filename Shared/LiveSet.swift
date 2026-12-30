import FlexCore
import Foundation

/// Everything a set row shows, worked out before the row is drawn.
struct LiveSet: Identifiable, Equatable {
    let id: UUID
    /// "Set 2" or "Warm-up 1"
    let name: String
    /// "2" or "W"
    let badge: String
    let entry: SetEntry
    let measure: Measure
    let isDone: Bool
    let change: SetChange?
    let medals: [Medal]
    let setup: LoadSetup

    @MainActor
    static func all(of exercise: SessionExercise, in live: LiveModel) -> [LiveSet] {
        let setup = live.setup(exercise), medals = live.workout.medals(of: exercise)
        var working = 0, others: [SetType: Int] = [:]
        return exercise.targets.map { target in
            let entry = live.workout.entry(for: target.id, setup: setup)
            let name: String, badge: String
            if entry.type == .working {
                working += 1
                (name, badge) = ("Set \(working)", "\(working)")
            } else {
                others[entry.type, default: 0] += 1
                let short = switch entry.type {
                case .warmUp: "W"
                case .drop: "D"
                default: "RP"
                }
                (name, badge) = ("\(entry.type.title) \(others[entry.type] ?? 1)", short)
            }
            return LiveSet(
                id: target.id, name: name, badge: badge, entry: entry, measure: target.measure,
                isDone: live.workout.isDone(target.id), change: live.workout.change(of: target.id), medals: medals[target.id] ?? [], setup: setup
            )
        }
    }

    /// "135 lb", or nil with no weight
    var weight: String? {
        guard let selected = entry.load?.selected else { return nil }
        if setup.kind == .bodyweight, selected.hundredths == 0 { return nil }
        return "\(selected.text) \(selected.unit.rawValue)"
    }

    /// "8 reps", "10 + 8 reps", "45 s" or "200 m"
    var amount: String {
        switch measure {
        case .reps:
            let reps = entry.reps ?? 0
            return entry.rightReps.map { "\(reps) + \($0) reps" } ?? "\(reps) \(reps == 1 ? "rep" : "reps")"
        case .time: return durationText(entry.seconds ?? 0)
        case .distance: return "\(Int(entry.meters ?? 0)) m"
        case .calories: return "\(entry.calories ?? 0) cal"
        }
    }

    var detail: String? { setup.detail(for: entry.load) }
}
