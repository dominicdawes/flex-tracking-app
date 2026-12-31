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
    public static let choices: [Double] = [6, 7, 7.5, 8, 8.5, 9, 9.5, 10]

    /// Which of the eight choices this is, or the one just below it.
    public static func step(_ rpe: Double) -> Int { choices.lastIndex { $0 <= rpe } ?? 0 }

    /// One word beside the number.
    public static func word(_ rpe: Double) -> String {
        ["Easy", "Comfortable", "Working", "Hard", "Tough", "Very hard", "Near limit", "All out"][step(rpe)]
    }

    /// Shorter than `sentence`, for the line under that word.
    public static func repsLeft(_ rpe: Double) -> String {
        ["Many reps left", "Three more reps", "Two or three more", "Two more reps", "One or two more", "One more rep", "Maybe one more", "Nothing left"][step(rpe)]
    }

    public static func sentence(_ rpe: Double) -> String {
        switch rpe {
        case ..<6.5: "Easy, many reps left"
        case ..<7.5: "Three more reps possible"
        case ..<8.5: "Two more reps possible"
        case ..<9.5: "One more rep possible"
        default: "Nothing left"
        }
    }
}
