import Foundation

/// How the user sees effort (S33). It is always stored as RPE.
public enum EffortScale: String, Codable, CaseIterable, Sendable {
    case rpe, rir, hidden

    public var title: String {
        switch self {
        case .rpe: "RPE"
        case .rir: "Reps in reserve"
        case .hidden: "Hidden"
        }
    }

    /// "RPE 8" or "2 RIR"
    public func text(_ rpe: Double) -> String {
        switch self {
        case .rpe, .hidden: "RPE \(Self.number(rpe))"
        case .rir: "\(Self.number(10 - rpe)) RIR"
        }
    }

    /// Only the number, for a chip.
    public func short(_ rpe: Double) -> String {
        Self.number(self == .rir ? 10 - rpe : rpe)
    }

    private static func number(_ value: Double) -> String {
        value == value.rounded() ? "\(Int(value))" : String(format: "%.1f", value)
    }
}

public enum Effort {
    /// Whole numbers, as in Apple's Fitness app. Older workouts and imports may hold a half.
    public static let choices: [Double] = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10]

    /// Places in `choices` that feel alike: easy, moderate, hard, all out.
    public static let groups = [[0, 1, 2], [3, 4, 5], [6, 7], [8, 9]]

    /// Which of the ten choices this is, or the one just below it.
    public static func step(_ rpe: Double) -> Int { choices.lastIndex { $0 <= rpe } ?? 0 }

    /// One word beside the number.
    public static func word(_ rpe: Double) -> String {
        ["Very easy", "Easy", "Comfortable", "Moderate", "Steady", "Working", "Hard", "Very hard", "Near limit", "All out"][step(rpe)]
    }

    /// Shorter than `sentence`, for the line under that word.
    public static func repsLeft(_ rpe: Double) -> String {
        [
            "Barely any work", "Like a warm-up", "Many reps left", "Six more reps", "Five more reps",
            "Four more reps", "Three more reps", "Two more reps", "One more rep", "Nothing left",
        ][step(rpe)]
    }

    public static func sentence(_ rpe: Double) -> String {
        switch rpe {
        case ..<3.5: "Easy, many reps left"
        case ..<6.5: "Moderate, four or more reps left"
        case ..<7.5: "Three more reps possible"
        case ..<8.5: "Two more reps possible"
        case ..<9.5: "One more rep possible"
        default: "Nothing left"
        }
    }
}
