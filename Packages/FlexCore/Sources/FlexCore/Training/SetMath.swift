import Foundation

/// A completed set that counts toward training, with the muscles it worked.
public struct WorkingSet: Sendable {
    public var completedAt: Date
    public var kilograms: Double?
    public var reps: Int?
    public var rpe: Double?
    public var muscles: [MuscleUse]

    public init(completedAt: Date, kilograms: Double?, reps: Int?, rpe: Double?, muscles: [MuscleUse]) {
        self.completedAt = completedAt
        self.kilograms = kilograms
        self.reps = reps
        self.rpe = rpe
        self.muscles = muscles
    }

    /// Kilograms lifted. Assisted bodyweight sets count as zero, never negative.
    public var volume: Double {
        max(0, kilograms ?? 0) * Double(reps ?? 0)
    }
}

extension Session {
    /// Every set except warm-ups.
    public var workingSets: [WorkingSet] {
        blocks.flatMap(\.exercises).flatMap { exercise in
            exercise.sets.filter { $0.type != .warmUp }.map { set in
                WorkingSet(
                    completedAt: set.completedAt, kilograms: set.load?.total.kilograms,
                    reps: set.reps, rpe: set.rpe, muscles: exercise.muscles
                )
            }
        }
    }
}

public enum Training {
    /// Epley: weight × (1 + reps ÷ 30). A single counts as its own weight.
    /// Nil when the reps are outside the formula's range.
    public static func oneRepMax(
        kilograms: Double, reps: Int, settings: TrainingSettings = .init()
    ) -> Double? {
        guard kilograms > 0, (1...settings.maxRepsForOneRepMax).contains(reps) else { return nil }
        return reps == 1 ? kilograms : kilograms * (1 + Double(reps) / 30)
    }

    /// Kilograms per muscle: full credit for primary muscles, half for secondary.
    public static func volumeByMuscle(
        _ sets: [WorkingSet], settings: TrainingSettings = .init()
    ) -> [Muscle: Double] {
        var totals: [Muscle: Double] = [:]
        for set in sets where set.volume > 0 {
            for use in set.muscles {
                totals[use.muscle, default: 0] += set.volume * settings.share(of: use.role)
            }
        }
        return totals
    }

    /// The fatigue one set adds to a primary muscle, before it fades.
    public static func fatigue(rpe: Double?, settings: TrainingSettings = .init()) -> Double {
        guard let rpe else { return settings.fatigueWithoutRPE }
        let progress = (min(max(rpe, 6), 10) - 6) / 4
        return settings.fatigueAtRPE6 + (settings.fatigueAtRPE10 - settings.fatigueAtRPE6) * progress
    }

    /// Fatigue left in each muscle at `now`. Sets after `now` are ignored, so the
    /// same function draws a chart of past weeks.
    public static func fatigueByMuscle(
        _ sets: [WorkingSet], at now: Date, settings: TrainingSettings = .init()
    ) -> [Muscle: Double] {
        var totals: [Muscle: Double] = [:]
        for set in sets where set.completedAt <= now {
            let age = now.timeIntervalSince(set.completedAt)
            let added = fatigue(rpe: set.rpe, settings: settings)
            for use in set.muscles {
                let halfLife = use.muscle.isLarge ? settings.largeMuscleHalfLife : settings.smallMuscleHalfLife
                totals[use.muscle, default: 0] += added * settings.share(of: use.role) * pow(0.5, age / halfLife)
            }
        }
        return totals
    }

    /// Minutes × session RPE. Falls back to the average set RPE.
    public static func sessionLoad(
        activeSeconds: TimeInterval, sessionRPE: Double?, averageSetRPE: Double?,
        settings: TrainingSettings = .init()
    ) -> Double {
        activeSeconds / 60 * (sessionRPE ?? averageSetRPE ?? settings.sessionRPEWhenUnknown)
    }
}
