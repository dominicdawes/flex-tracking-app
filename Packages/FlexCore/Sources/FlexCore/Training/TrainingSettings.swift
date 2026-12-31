import Foundation

/// Every number behind the training calculations. These are starting values, not
/// validated science, and never medical advice. Change them here.
public struct TrainingSettings: Equatable, Sendable {
    public var maxRepsForOneRepMax = 12
    public var secondaryMuscleShare = 0.5
    public var auxiliaryMuscleShare = 0.25

    /// Levels on a workout's muscle map, compared with its hardest-worked muscle.
    public var strongMuscleShare = 0.6
    public var mediumMuscleShare = 0.3
    public var lightMuscleShare = 0.1

    public var fatigueAtRPE6 = 0.5
    public var fatigueAtRPE10 = 1.3
    public var fatigueWithoutRPE = 0.75
    /// Levels on the recovery map. One hard set adds about 1.
    public var lightFatigue = 0.75
    public var mediumFatigue = 2.0
    public var strongFatigue = 4.0
    public var largeMuscleHalfLife: TimeInterval = 48 * 3600
    public var smallMuscleHalfLife: TimeInterval = 36 * 3600

    /// Used when neither the session nor any set has an RPE. It gives the same
    /// effort as `fatigueWithoutRPE`.
    public var sessionRPEWhenUnknown = 7.25

    public var shortWindow = 7
    public var longWindow = 28
    public var highWindow = 84
    public var overtrainedRatio = 1.5
    public var overtrainedDays = 7
    public var riskRatio = 1.3
    public var detrainedRatio = 0.6
    public var detrainedDays = 14
    public var peakingRatio = 0.9
    public var peakingShareOfHigh = 0.9
    public var risingRatio = 1.05

    /// When one muscle gets too much: this week's sets against an average week of the past four.
    public var muscleOverloadRatio = 1.5
    /// Fewer sets than this are never too much, however few the user did before.
    public var muscleOverloadSets = 10.0

    public init() {}

    func share(of role: MuscleRole) -> Double {
        switch role {
        case .primary: 1
        case .secondary: secondaryMuscleShare
        case .auxiliary: auxiliaryMuscleShare
        }
    }
}
