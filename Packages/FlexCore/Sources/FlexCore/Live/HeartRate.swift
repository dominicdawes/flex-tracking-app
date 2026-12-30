import Foundation

/// One reading from the Watch.
public struct HeartReading: Codable, Equatable, Sendable {
    public var date: Date
    public var bpm: Double

    public init(date: Date, bpm: Double) {
        self.date = date
        self.bpm = bpm
    }
}

/// The heart rate during one set, or during a whole workout.
public struct HeartRange: Codable, Equatable, Sendable {
    public var average: Int
    public var highest: Int

    public init?(_ readings: some Sequence<HeartReading>) {
        let all = readings.map(\.bpm)
        guard let top = all.max() else { return nil }
        average = Int((all.reduce(0, +) / Double(all.count)).rounded())
        highest = Int(top.rounded())
    }

    init(average: Double, highest: Double) {
        self.average = Int(average.rounded())
        self.highest = Int(highest.rounded())
    }
}

/// The heart rate of every set of one workout (M15). It stays apart from the
/// session, because Health data is never exported or backed up with it.
public struct HeartLog: Codable, Equatable, Sendable {
    public let sessionId: UUID
    public private(set) var sets: [UUID: HeartRange] = [:]
    public private(set) var whole: HeartRange?
    /// Readings that later sets may still need.
    public private(set) var readings: [HeartReading] = []
    private var total = 0.0
    private var count = 0
    private var top = 0.0
    /// The totals at the last set, for a workout that ends there.
    private var atLastSet: Totals?

    private struct Totals: Codable, Equatable, Sendable {
        let date: Date
        let total: Double
        let count: Int
        let top: Double
    }

    public init(sessionId: UUID) {
        self.sessionId = sessionId
    }

    init(sessionId: UUID, sets: [UUID: HeartRange], whole: HeartRange) {
        self.sessionId = sessionId
        self.sets = sets
        self.whole = whole
    }

    /// Only the results, to keep on the iPhone.
    public var withoutReadings: HeartLog {
        var copy = self
        copy.readings = []
        return copy
    }

    /// Readings that are out of order or cannot be a heart rate are left out.
    public mutating func add(_ reading: HeartReading) {
        guard (20...260).contains(reading.bpm), reading.date > readings.last?.date ?? .distantPast else { return }
        readings.append(reading)
        total += reading.bpm
        count += 1
        top = max(top, reading.bpm)
        // A set is never looked at for longer than this, so memory stays small.
        if readings.count > 1_000 { readings.removeFirst(500) }
    }

    /// Works out the sets that are done, and forgets the ones that were undone.
    /// Returns whether anything changed.
    @discardableResult
    public mutating func update(for workout: LiveWorkout) -> Bool {
        let old = (sets, whole)
        let done = workout.exercises.flatMap(\.sets)
        let ids = Set(done.map(\.id))
        sets = sets.filter { ids.contains($0.key) }
        for log in done where sets[log.id] == nil {
            guard let work = workout.workTime(of: log.id) else { continue }
            sets[log.id] = HeartRange(readings.filter { work.contains($0.date) })
        }
        if let last = workout.lastDone?.completedAt, last != atLastSet?.date {
            atLastSet = Totals(date: last, total: total, count: count, top: top)
        }
        whole = count == 0 ? nil : HeartRange(average: total / Double(count), highest: top)
        return old.0 != sets || old.1 != whole
    }
}

extension HeartLog {
    /// Leaves out what came after the last set. For a forgotten workout, where
    /// that is someone on a couch.
    public mutating func endAtLastSet() {
        guard let end = atLastSet else { return }
        (total, count, top) = (end.total, end.count, end.top)
        readings.removeAll { $0.date > end.date }
        whole = count == 0 ? nil : HeartRange(average: total / Double(count), highest: top)
    }
}

extension LiveWorkout {
    /// No single set takes longer than this. Without a limit, a long break
    /// would count as part of the next set.
    static let longestSet: TimeInterval = 180

    /// When a finished set was being done. A timed set knows its length. Others
    /// start when the rest before them ended.
    public func workTime(of setId: UUID) -> ClosedRange<Date>? {
        guard let log = log(setId) else { return nil }
        let end = log.completedAt
        let before = exercises.flatMap(\.sets).filter { $0.completedAt < end }.max { $0.completedAt < $1.completedAt }
        let free = before.map { $0.completedAt + Double($0.restSeconds ?? 0) } ?? session.start
        let length = log.seconds.map { Double(max($0, 1)) } ?? Self.longestSet
        return min(max(free, end - length), end)...end
    }

    /// The set that was finished last, to rate it or take it back.
    public var lastDone: SetLog? {
        exercises.flatMap(\.sets).max { $0.completedAt < $1.completedAt }
    }
}
