import Foundation

/// A number of a set that the Watch changes with the Digital Crown (M15).
public enum SetField: String, CaseIterable, Sendable {
    case weight, reps, seconds, meters, calories, watts, effort

    /// What a set counts besides weight.
    public static func amount(of measure: Measure) -> SetField {
        switch measure {
        case .reps: .reps
        case .time: .seconds
        case .distance: .meters
        case .calories: .calories
        }
    }

    /// The fields of one set, in the order they are shown.
    public static func fields(of entry: SetEntry, measure: Measure, kind: EquipmentKind, scale: EffortScale) -> [SetField] {
        var fields: [SetField] = (kind == .bodyweight || measure == .calories) && entry.load == nil ? [] : [.weight]
        fields.append(amount(of: measure))
        if scale != .hidden { fields.append(.effort) }
        return fields
    }
}

extension LoadSetup {
    /// One step of − and +, or of the Digital Crown, in hundredths.
    public var step: Int { unit == .lb ? 500 : 250 }
}

extension SetEntry {
    /// One click of the Crown is one step. Nothing goes below zero.
    public func turning(_ field: SetField, by steps: Int, setup: LoadSetup) -> SetEntry {
        var entry = self
        switch field {
        case .weight:
            let now = load?.selected.converted(to: setup.unit).hundredths ?? 0
            let weight = Weight(hundredths: setup.turning(now, by: steps), unit: setup.unit)
            entry.load = setup.load(selected: weight).keepingBands(of: load)
        case .reps:
            entry.reps = max(0, (reps ?? 0) + steps)
            // Both sides usually get the same change.
            if let rightReps { entry.rightReps = max(0, rightReps + steps) }
        case .seconds: entry.seconds = max(0, (seconds ?? 0) + steps * 5)
        case .meters: entry.meters = max(0, (meters ?? 0) + Double(steps) * 10)
        case .calories: entry.calories = max(0, (calories ?? 0) + steps)
        case .watts: entry.watts = max(0, (watts ?? 0) + steps * 5)
        case .effort: entry.rpe = Effort.turning(rpe, by: steps)
        }
        return entry
    }
}

extension Effort {
    /// Below the lowest choice is no effort at all, so that a turn too far can be undone.
    public static func turning(_ rpe: Double?, by steps: Int) -> Double? {
        let now = rpe.flatMap { rpe in choices.lastIndex { $0 <= rpe } } ?? -1
        // The first turn up starts in the middle, where most sets are.
        let start = rpe == nil && steps > 0 ? choices.firstIndex(of: 8)! - 1 : now
        let place = min(max(start + steps, -1), choices.count - 1)
        return place < 0 ? nil : choices[place]
    }
}
