import Foundation

/// Proof that the iPhone has saved a workout from the Watch.
public struct Receipt: Codable, Hashable, Sendable {
    public var sessionId: UUID
    public var revision: Int

    public init(sessionId: UUID, revision: Int) {
        self.sessionId = sessionId
        self.revision = revision
    }
}

/// Settings that the iPhone decides for both devices. Nil when the user never picked one.
public struct WatchSettings: Codable, Equatable, Sendable {
    public var weightUnit: WeightUnit?
    public var effortScale: EffortScale?
    public var weekStart: WeekStart?

    public init(weightUnit: WeightUnit? = nil, effortScale: EffortScale? = nil, weekStart: WeekStart? = nil) {
        self.weightUnit = weightUnit
        self.effortScale = effortScale
        self.weekStart = weekStart
    }
}

/// Everything the Watch needs to run a workout without the iPhone (M15). The
/// iPhone always sends all of it, so a lost or late one does no harm: the next
/// one replaces it.
public struct WatchPlan: Codable, Equatable, Sendable {
    public static let currentVersion = 1

    public var formatVersion = WatchPlan.currentVersion
    /// The FLEX database it comes from. Another iPhone counts on its own.
    public var source: UUID
    /// Goes up with every change, so an older plan never replaces a newer one.
    public var number: Int
    public var exercises: [Exercise] = []
    public var equipment: [Equipment] = []
    public var gyms: [Gym] = []
    public var gymMachines: [GymMachine] = []
    public var workouts: [Workout] = []
    /// The active one.
    public var routine: Routine?
    /// The dates ahead, with moved sessions and program weeks. Nil for a rotation.
    public var agenda: [WeekAhead.Slot]?
    /// The rotation's finished workouts, oldest first.
    public var finished: [UUID]?
    /// The last time each of these workouts and exercises was done, newest first.
    public var history: [Session] = []
    /// The Watch's workouts that the iPhone has, newest first.
    public var received: [Receipt] = []
    public var settings = WatchSettings()
    /// The fastest times, because `history` does not go back far enough.
    public var bests: [BestEffort]?
    /// This week's workouts and the streak, because `history` holds only the last time of each. Nil from an older iPhone app.
    public var training: TrainingWeek?

    public init(source: UUID, number: Int) {
        self.source = source
        self.number = number
    }

    /// The same content, no matter when it was sent.
    public func matches(_ other: WatchPlan) -> Bool {
        var copy = other
        (copy.source, copy.number) = (source, number)
        return copy == self
    }
}

/// One finished workout on its way from the Watch to the iPhone.
public struct WatchWorkout: Codable, Equatable, Sendable {
    public static let currentVersion = 1

    public var formatVersion = WatchWorkout.currentVersion
    public var session: Session
    /// Kept apart from the session, as Health data must be.
    public var heart: HeartLog?

    public init(session: Session, heart: HeartLog? = nil) {
        self.session = session
        self.heart = heart?.withoutReadings
    }
}

/// What the Watch says to the iPhone. The answer is a `Receipt`.
public enum WatchMessage: Codable, Equatable, Sendable {
    case workout(WatchWorkout)
    /// A Watch that never got a plan, such as a new one.
    case needsPlan
}

/// How FLEX writes JSON: dates are whole milliseconds, so copies are exact.
public enum FlexJSON {
    public static func encode(_ value: some Encodable) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        encoder.dateEncodingStrategy = .custom { date, encoder in
            var container = encoder.singleValueContainer()
            try container.encode(date.milliseconds)
        }
        return try encoder.encode(value)
    }

    public static func decode<Value: Decodable>(_ type: Value.Type = Value.self, from data: Data) throws -> Value {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            Date(milliseconds: try decoder.singleValueContainer().decode(Int64.self))
        }
        return try decoder.decode(Value.self, from: data)
    }
}
