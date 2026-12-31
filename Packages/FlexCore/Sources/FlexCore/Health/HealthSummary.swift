import Foundation

/// What FLEX reads from Apple Health to show it (M8). It is read when needed,
/// and never saved or exported.
public struct HealthSummary: Equatable, Sendable {
    public struct Weighing: Equatable, Sendable {
        public var date: Date
        public var kilograms: Double

        public init(date: Date, kilograms: Double) {
            self.date = date
            self.kilograms = kilograms
        }

        /// To a tenth, as scales show it.
        public func weight(in unit: WeightUnit) -> Weight {
            let exact = Weight(hundredths: Int((kilograms * 100).rounded()), unit: .kg).converted(to: unit)
            return Weight(hundredths: Int((Double(exact.hundredths) / 10).rounded()) * 10, unit: unit)
        }
    }

    /// A workout that another app saved.
    public struct OtherWorkout: Equatable, Identifiable, Sendable {
        public var id: UUID
        public var name: String
        public var source: String
        public var start: Date
        public var seconds: Int

        public init(id: UUID, name: String, source: String, start: Date, seconds: Int) {
            self.id = id
            self.name = name
            self.source = source
            self.start = start
            self.seconds = seconds
        }
    }

    public var weighing: Weighing?
    /// 18.5 for 18.5%
    public var bodyFat: Double?
    public var stepsToday: Int?
    /// Active calories, from every app and the Watch.
    public var caloriesToday: Int?
    /// Newest first.
    public var workouts: [OtherWorkout]

    public init(weighing: Weighing? = nil, bodyFat: Double? = nil, stepsToday: Int? = nil, caloriesToday: Int? = nil, workouts: [OtherWorkout] = []) {
        self.bodyFat = bodyFat
        self.caloriesToday = caloriesToday
        self.weighing = weighing
        self.stepsToday = stepsToday
        self.workouts = workouts
    }

    public var isEmpty: Bool { weighing == nil && bodyFat == nil && stepsToday == nil && caloriesToday == nil && workouts.isEmpty }
}

extension HeartLog {
    /// The heart rate of a finished workout, from readings that a watch or a
    /// strap saved in Apple Health. Nil without any.
    public init?(of session: Session, readings: [HeartReading]) {
        self.init(sessionId: session.id)
        let end = session.end ?? .distantFuture
        let inside = readings.filter { $0.date >= session.start && $0.date <= end && (20...260).contains($0.bpm) }.sorted { $0.date < $1.date }
        guard let whole = HeartRange(inside) else { return nil }
        let live = LiveWorkout(session)
        var sets: [UUID: HeartRange] = [:]
        for log in session.allSets {
            guard let work = live.workTime(of: log.id) else { continue }
            sets[log.id] = HeartRange(inside.filter { work.contains($0.date) })
        }
        self = HeartLog(sessionId: session.id, sets: sets, whole: whole)
    }
}
