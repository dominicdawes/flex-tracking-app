import Foundation

/// How hard a muscle works compared with the hardest-worked one, from 0 to 1.
public struct MuscleShare: Hashable, Sendable {
    public var muscle: Muscle
    public var share: Double
}

extension Training {
    /// Hardest first. Each muscle gets sets × reps × weight, with less credit for
    /// secondary and auxiliary muscles. A set without a known weight counts as an
    /// average set, and if none has one, sets are counted instead (S28).
    public static func muscleShares(
        of blocks: [Block], exercises: [UUID: Exercise], lastKilograms: [UUID: Double] = [:],
        settings: TrainingSettings = .init()
    ) -> [MuscleShare] {
        var sets: [WorkedSet] = []
        for planned in blocks.flatMap(\.exercises) {
            guard let exercise = exercises[planned.exerciseId] else { continue }
            for target in planned.targets where target.type != .warmUp {
                let kilograms = target.load?.kilograms ?? lastKilograms[exercise.id] ?? 0
                let volume = kilograms * Double(target.reps ?? 0)
                sets.append(WorkedSet(volume: volume > 0 ? volume : nil, muscles: exercise.muscles))
            }
        }
        return shares(of: sets, settings)
    }

    /// The same for a finished workout, from the sets that were done.
    public static func muscleShares(of session: Session, settings: TrainingSettings = .init()) -> [MuscleShare] {
        shares(of: session.workingSets.map { WorkedSet(volume: $0.volume > 0 ? $0.volume : nil, muscles: $0.muscles) }, settings)
    }

    private struct WorkedSet {
        /// Nil when no weight is known.
        var volume: Double?
        var muscles: [MuscleUse]
    }

    private static func shares(of sets: [WorkedSet], _ settings: TrainingSettings) -> [MuscleShare] {
        let known = sets.compactMap(\.volume)
        let average = known.isEmpty ? 1 : known.reduce(0, +) / Double(known.count)
        var totals: [Muscle: Double] = [:]
        for set in sets {
            for use in set.muscles {
                totals[use.muscle, default: 0] += (set.volume ?? average) * settings.share(of: use.role)
            }
        }
        guard let most = totals.values.max(), most > 0 else { return [] }
        return totals.map { MuscleShare(muscle: $0.key, share: $0.value / most) }
            .sorted { ($0.share, $1.muscle.rawValue) > ($1.share, $0.muscle.rawValue) }
    }
}

extension [MuscleShare] {
    /// The three levels the muscle map can draw. A trace of work is left out.
    public func uses(settings: TrainingSettings = .init()) -> [MuscleUse] {
        compactMap { item in
            if item.share >= settings.strongMuscleShare { return MuscleUse(item.muscle, .primary) }
            if item.share >= settings.mediumMuscleShare { return MuscleUse(item.muscle, .secondary) }
            return item.share >= settings.lightMuscleShare ? MuscleUse(item.muscle, .auxiliary) : nil
        }
    }
}
