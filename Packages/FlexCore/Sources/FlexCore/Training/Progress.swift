import Foundation

/// One set of an exercise from history, without warm-ups.
public struct ExerciseSet: Equatable, Sendable {
    public var day: LocalDay
    public var kilograms: Double?
    public var reps: Int?
    public var seconds: Int?

    public init(day: LocalDay, kilograms: Double?, reps: Int?, seconds: Int? = nil) {
        self.day = day
        self.kilograms = kilograms
        self.reps = reps
        self.seconds = seconds
    }
}

/// One finished workout, seen from one of its exercises.
public struct ExerciseVisit: Hashable, Identifiable, Sendable {
    /// The workout's.
    public var id: UUID
    public var name: String
    public var day: LocalDay
    public var sets: [SetLog]

    public init(_ session: Session, exerciseId: UUID) {
        id = session.id
        name = session.name
        day = session.localDay
        sets = session.blocks.flatMap(\.exercises).filter { $0.exerciseId == exerciseId }.flatMap(\.sets)
    }
}

public enum ProgressPeriod: String, CaseIterable, Sendable {
    case day, week, month, year

    public var title: String { rawValue.capitalized }

    /// How far back the chart goes, in days. Nil shows everything.
    public var reach: Int? {
        switch self {
        case .day: 90
        case .week: 26 * 7
        case .month: 730
        case .year: nil
        }
    }

    /// The first day of the period that `day` is in.
    public func start(of day: LocalDay, firstWeekday: Int) -> LocalDay {
        switch self {
        case .day: return day
        case .week: return day.weekStart(firstWeekday: firstWeekday)
        case .month, .year:
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = .gmt
            let parts = calendar.dateComponents(self == .month ? [.year, .month] : [.year], from: day.utcDate)
            return calendar.date(from: parts).map { LocalDay($0, in: .gmt) } ?? day
        }
    }
}

/// What an exercise's chart shows (M3).
public enum ProgressMetric: String, CaseIterable, Sendable {
    case topSet, oneRepMax, volume, reps, time

    public var title: String {
        switch self {
        case .topSet: "Top set"
        case .oneRepMax: "Estimated max"
        case .volume: "Volume"
        case .reps: "Most reps"
        case .time: "Longest"
        }
    }

    /// Whether the value is a weight in kilograms.
    public var isWeight: Bool { [.topSet, .oneRepMax, .volume].contains(self) }

    func value(of set: ExerciseSet, _ settings: TrainingSettings) -> Double? {
        let kilograms = set.kilograms.flatMap { $0 > 0 ? $0 : nil }
        switch self {
        case .topSet: return kilograms
        case .oneRepMax: return kilograms.flatMap { Training.oneRepMax(kilograms: $0, reps: set.reps ?? 0, settings: settings) }
        case .volume:
            guard let kilograms, let reps = set.reps else { return nil }
            return kilograms * Double(reps)
        case .reps: return set.reps.map(Double.init)
        case .time: return set.seconds.map(Double.init)
        }
    }

    /// The ones that say something about these sets.
    public static func useful(for sets: [ExerciseSet]) -> [ProgressMetric] {
        allCases.filter { metric in sets.contains { metric.value(of: $0, TrainingSettings()) != nil } }
    }
}

public struct ProgressPoint: Hashable, Identifiable, Sendable {
    /// The first day of its week, month or year.
    public var day: LocalDay
    public var value: Double
    public var id: Int { day.number }

    public init(day: LocalDay, value: Double) {
        self.day = day
        self.value = value
    }
}

extension Training {
    /// One point for each period with a set, oldest first: the best set, or all of the volume.
    public static func progress(
        _ sets: [ExerciseSet], _ metric: ProgressMetric, by period: ProgressPeriod, start: WeekStart, today: LocalDay,
        settings: TrainingSettings = .init()
    ) -> [ProgressPoint] {
        var totals: [LocalDay: Double] = [:]
        var starts: [LocalDay: LocalDay] = [:] // sets share days, and calendars are slow
        for set in sets where period.reach.map({ today - set.day < $0 }) ?? true {
            guard let value = metric.value(of: set, settings) else { continue }
            let first = starts[set.day] ?? period.start(of: set.day, firstWeekday: start.weekday)
            starts[set.day] = first
            totals[first] = metric == .volume ? totals[first, default: 0] + value : max(totals[first] ?? 0, value)
        }
        return totals.map { ProgressPoint(day: $0.key, value: $0.value) }.sorted { $0.day < $1.day }
    }
}

/// The best estimated max of one exercise (S41).
public struct LiftBest: Equatable, Identifiable, Sendable {
    public var id: UUID
    public var name: String
    public var kilograms: Double

    public init(id: UUID, name: String, kilograms: Double) {
        self.id = id
        self.name = name
        self.kilograms = kilograms
    }

    /// 125 means a quarter more than the user weighs.
    public func percent(ofBodyWeight weight: Weight?) -> Int? {
        guard let weight, weight.kilograms > 0 else { return nil }
        return Int((kilograms / weight.kilograms * 100).rounded())
    }
}
