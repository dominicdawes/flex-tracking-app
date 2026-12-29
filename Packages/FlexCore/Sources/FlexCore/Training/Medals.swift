import Foundation

/// A personal record, given as soon as the set is done (C2).
public enum Medal: String, CaseIterable, Sendable {
    case weight, oneRepMax, reps, volume

    public var title: String {
        switch self {
        case .weight: "Heaviest yet"
        case .oneRepMax: "Best estimated max"
        case .reps: "Most reps at this weight"
        case .volume: "Most volume in a day"
        }
    }
}

/// The best of one exercise before today. The first time has nothing to beat, so it gets no medals.
public struct LiftRecords: Equatable, Sendable {
    private var weight = 0.0
    private var oneRepMax = 0.0
    private var volume = 0.0
    /// The most reps at each weight, in hundredths of a kilogram. Zero is no weight.
    private var reps: [Int: Int] = [:]
    private let settings: TrainingSettings

    /// `sets` without warm-ups. Nil when there are none.
    public init?(_ sets: [ExerciseSet], settings: TrainingSettings = .init()) {
        guard !sets.isEmpty else { return nil }
        self.settings = settings
        var days: [LocalDay: Double] = [:]
        for set in sets {
            add(kilograms: set.kilograms, reps: set.reps)
            days[set.day, default: 0] += max(0, set.kilograms ?? 0) * Double(set.reps ?? 0)
        }
        volume = days.values.max() ?? 0
    }

    private static func key(_ kilograms: Double) -> Int { Int((max(0, kilograms) * 100).rounded()) }

    private mutating func add(kilograms: Double?, reps count: Int?) {
        let kilograms = max(0, kilograms ?? 0), count = count ?? 0
        guard count > 0 else { return }
        weight = max(weight, kilograms)
        oneRepMax = max(oneRepMax, Training.oneRepMax(kilograms: kilograms, reps: count, settings: settings) ?? 0)
        reps[Self.key(kilograms)] = max(reps[Self.key(kilograms)] ?? 0, count)
    }

    /// The medals of today's sets, in the order they were done.
    public func medals(for sets: [SetLog]) -> [UUID: [Medal]] {
        var best = self, today = 0.0, hasVolume = false, medals: [UUID: [Medal]] = [:]
        let slack = 0.02 // pounds and kilograms round differently
        for set in sets.filter({ $0.type != .warmUp }).sorted(by: { $0.completedAt < $1.completedAt }) {
            guard let count = set.reps, count > 0 else { continue }
            let kilograms = max(0, set.load?.total.kilograms ?? 0), key = Self.key(kilograms)
            var won: [Medal] = []
            if best.weight > 0, kilograms > best.weight + slack { won.append(.weight) }
            if best.oneRepMax > 0, let max = Training.oneRepMax(kilograms: kilograms, reps: count, settings: settings), max > best.oneRepMax + slack { won.append(.oneRepMax) }
            if best.reps[key] != nil, count > best.reps.lazy.filter({ $0.key >= key }).map(\.value).max() ?? 0 { won.append(.reps) }
            today += kilograms * Double(count)
            if volume > 0, !hasVolume, today > volume + slack {
                won.append(.volume)
                hasVolume = true
            }
            if !won.isEmpty { medals[set.id] = won }
            best.add(kilograms: kilograms, reps: count)
        }
        return medals
    }
}
