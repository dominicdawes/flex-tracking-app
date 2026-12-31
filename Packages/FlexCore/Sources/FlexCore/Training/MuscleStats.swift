import Foundation

/// One working set, on the day it was done where the user was.
public struct DatedSet: Sendable {
    public var day: LocalDay
    public var set: WorkingSet

    public init(day: LocalDay, set: WorkingSet) {
        self.day = day
        self.set = set
    }
}

/// The three views of the muscle page (M4).
public enum MuscleView: String, CaseIterable, Sendable {
    case volume, recovering, untrained

    public var title: String { rawValue.capitalized }

    public var hint: String {
        switch self {
        case .volume: "Where your sets went in the past 7 days."
        case .recovering: "An estimate of what is still tired, from your sets and effort. Not medical advice."
        case .untrained: "What you have not trained for a while. The brightest needs it most."
        }
    }
}

/// Volume, sets and fatigue of every muscle over the past 12 weeks.
public struct MuscleStats: Equatable, Sendable {
    public static let weeks = 12

    /// In kilograms, over the past 7 days.
    public var volume: [Muscle: Double] = [:]
    /// Sets over the past 7 days, with less credit for helping muscles.
    public var sets: [Muscle: Double] = [:]
    public var fatigue: [Muscle: Double] = [:]
    /// Ever, not only in the past 12 weeks.
    public var lastTrained: [Muscle: LocalDay] = [:]
    /// Twelve blocks of 7 days, oldest first. The last one ends today.
    public var weeklyVolume: [Muscle: [Double]] = [:]
    public var weeklySets: [Muscle: [Double]] = [:]
    /// What was left at the end of each of the past 84 days.
    public var dailyFatigue: [Muscle: [Double]] = [:]
    /// Muscles with far more sets than in their usual week (C15), the furthest above it first.
    public private(set) var overloads: [MuscleOverload] = []
    public let today: LocalDay
    private let settings: TrainingSettings

    public static func == (a: MuscleStats, b: MuscleStats) -> Bool {
        a.today == b.today && a.volume == b.volume && a.sets == b.sets && a.fatigue == b.fatigue && a.lastTrained == b.lastTrained
            && a.weeklyVolume == b.weeklyVolume && a.weeklySets == b.weeklySets
            && a.overloads == b.overloads
    }

    public init(_ sets: [DatedSet], lastTrained: [Muscle: LocalDay], today: LocalDay, now: Date, settings: TrainingSettings = .init()) {
        self.today = today
        self.settings = settings
        self.lastTrained = lastTrained
        let days = Self.weeks * 7
        let past = sets.filter { $0.day <= today && $0.day > today - days }.sorted { $0.set.completedAt < $1.set.completedAt }
        fatigue = Training.fatigueByMuscle(past.map(\.set), at: now, settings: settings)
        // Fatigue fades to nearly nothing in two weeks, so the first days are a little low.
        var added: [Muscle: [Double]] = [:]
        for item in past {
            let week = Self.weeks - 1 - (today - item.day) / 7, day = days - 1 - (today - item.day)
            let tired = Training.fatigue(rpe: item.set.rpe, settings: settings)
            for use in item.set.muscles {
                let share = settings.share(of: use.role)
                weeklyVolume[use.muscle, default: Array(repeating: 0, count: Self.weeks)][week] += item.set.volume * share
                weeklySets[use.muscle, default: Array(repeating: 0, count: Self.weeks)][week] += share
                added[use.muscle, default: Array(repeating: 0, count: days)][day] += tired * share
            }
        }
        volume = weeklyVolume.compactMapValues { $0[Self.weeks - 1] > 0 ? $0[Self.weeks - 1] : nil }
        self.sets = weeklySets.compactMapValues { $0[Self.weeks - 1] > 0 ? $0[Self.weeks - 1] : nil }
        for (muscle, sums) in added {
            let left = pow(0.5, 86_400 / (muscle.isLarge ? settings.largeMuscleHalfLife : settings.smallMuscleHalfLife))
            var level = 0.0
            dailyFatigue[muscle] = sums.map { sum in
                level = level * left + sum
                return level
            }
        }
        // Without four weeks of history there is no usual week.
        if let first = past.map(\.day).min(), today - first + 1 >= settings.longWindow { overloads = findOverloads() }
    }

    /// Too much only counts while the muscle is still tired. So a day or two of rest ends the warning.
    private func findOverloads() -> [MuscleOverload] {
        sets.compactMap { muscle, now -> MuscleOverload? in
            guard now >= settings.muscleOverloadSets, (fatigue[muscle] ?? 0) >= settings.mediumFatigue, let weeks = weeklySets[muscle] else { return nil }
            let found = MuscleOverload(muscle: muscle, sets: now, usual: weeks.suffix(4).reduce(0, +) / 4)
            return found.ratio > settings.muscleOverloadRatio ? found : nil
        }
        .sorted { ($0.ratio, $1.muscle.rawValue) > ($1.ratio, $0.muscle.rawValue) }
    }

    /// Nothing was ever logged.
    public var isEmpty: Bool { lastTrained.isEmpty }

    /// What to light up on the muscle map.
    public func map(_ view: MuscleView) -> [MuscleUse] {
        switch view {
        case .volume:
            let source = volume.isEmpty ? sets : volume
            guard let most = source.values.max(), most > 0 else { return [] }
            return source.map { MuscleShare(muscle: $0.key, share: $0.value / most) }.uses(settings: settings).sorted(by: Self.inOrder)
        case .recovering:
            return Muscle.allCases.compactMap { muscle in
                level(fatigue[muscle] ?? 0, settings.lightFatigue, settings.mediumFatigue, settings.strongFatigue).map { MuscleUse(muscle, $0) }
            }
        case .untrained:
            return Muscle.allCases.compactMap { muscle in
                level(Double(daysSince(muscle) ?? .max), 4, 7, Double(settings.detrainedDays)).map { MuscleUse(muscle, $0) }
            }
        }
    }

    private static func inOrder(_ a: MuscleUse, _ b: MuscleUse) -> Bool { a.muscle.rawValue < b.muscle.rawValue }

    private func level(_ value: Double, _ light: Double, _ medium: Double, _ strong: Double) -> MuscleRole? {
        value >= strong ? .primary : value >= medium ? .secondary : value >= light ? .auxiliary : nil
    }

    /// Nil when the muscle was never trained.
    public func daysSince(_ muscle: Muscle) -> Int? { lastTrained[muscle].map { max(0, today - $0) } }

    /// The muscles to list, most important first. Untrained ones with no history come first.
    public func ranked(_ view: MuscleView) -> [Muscle] {
        func order(_ source: [Muscle: Double]) -> [Muscle] {
            source.filter { $0.value >= 0.05 }.sorted { ($0.value, $1.key.rawValue) > ($1.value, $0.key.rawValue) }.map(\.key)
        }
        return switch view {
        case .volume: order(volume.isEmpty ? sets : volume)
        case .recovering: order(fatigue)
        case .untrained: Muscle.allCases.sorted { (daysSince($0) ?? .max, $1.rawValue) > (daysSince($1) ?? .max, $0.rawValue) }
        }
    }

    /// "Fresh", "Nearly fresh", "Tired" or "Very tired"
    public func tiredness(_ muscle: Muscle) -> String {
        switch level(fatigue[muscle] ?? 0, settings.lightFatigue, settings.mediumFatigue, settings.strongFatigue) {
        case nil: "Fresh"
        case .auxiliary: "Nearly fresh"
        case .secondary: "Tired"
        case .primary: "Very tired"
        }
    }

    public func lastTrainedText(_ muscle: Muscle) -> String {
        switch daysSince(muscle) {
        case nil: "Never"
        case 0: "Today"
        case 1: "Yesterday"
        case let days?: "\(days) days ago"
        }
    }
}
