import Foundation

/// A muscle that got far more sets this week than in a usual week, and is still tired.
public struct MuscleOverload: Equatable, Sendable, Identifiable {
    public var muscle: Muscle
    /// Over the past 7 days, with less credit for helping muscles.
    public var sets: Double
    /// An average week of the past four.
    public var usual: Double

    public var id: Muscle { muscle }
    public var ratio: Double { sets / max(usual, 0.01) }
}

/// What Dash says when training is too much: for some muscles, in total, or both (C15).
/// It compares the user with themselves. It is about training, never a diagnosis.
public struct LoadWarning: Equatable, Sendable {
    /// Furthest above their usual week first.
    public var muscles: [MuscleOverload]
    /// Only the two states that are too much. Nil when the total is fine.
    public var state: TrainingState?

    /// Nil when nothing is too much, which is nearly always.
    public init?(muscles: [MuscleOverload], load: TrainingLoad) {
        self.muscles = muscles
        state = [.overtrained, .overtrainingRisk].contains(load.state) ? load.state : nil
        if muscles.isEmpty, state == nil { return nil }
    }

    /// One sentence for the card.
    public var sentence: String {
        muscles.isEmpty ? state?.hint ?? "" : "Far more sets than usual for your \(names). An easier day would help."
    }

    /// "chest", "chest and triceps" or "chest, triceps and 2 more"
    public var names: String {
        let all = muscles.map { $0.muscle.title.lowercased() }
        return switch all.count {
        case 0: ""
        case 1: all[0]
        case 2: "\(all[0]) and \(all[1])"
        default: "\(all[0]), \(all[1]) and \(all.count - 2) more"
        }
    }

    /// What to do now, the most useful first.
    public var advice: [String] {
        var steps: [String] = []
        if state != nil { steps.append("Take a rest day, or an easy one with fewer sets and lighter weights.") }
        if !muscles.isEmpty {
            steps.append("Train something other than your \(names) until \(muscles.count == 1 && !muscles[0].muscle.isPlural ? "it feels" : "they feel") fresh. Recovering, on the muscle page, shows when.")
        }
        if let first = muscles.first, first.usual >= 1 {
            steps.append("Next week, go back to about \(Int(first.usual.rounded())) sets for your \(first.muscle.title.lowercased()), then add one or two a week.")
        }
        return steps + ["Sleep and eat well. That is when your body catches up.", "If something hurts, stop and ask a doctor or a physio. FLEX cannot tell why."]
    }
}

extension Muscle {
    /// "Your calves feel", but "your chest feels"
    var isPlural: Bool { title.hasSuffix("s") }
}
