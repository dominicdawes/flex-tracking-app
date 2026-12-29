import Foundation

/// Where the phone thinks it is.
public struct PlaceFix: Hashable, Sendable {
    public var latitude: Double
    public var longitude: Double
    /// How many meters it may be off. Negative means unknown.
    public var accuracy: Double

    public init(latitude: Double, longitude: Double, accuracy: Double) {
        self.latitude = latitude
        self.longitude = longitude
        self.accuracy = accuracy
    }
}

/// Where the user's gyms are (S38). It stays in one file on the phone, outside
/// the database, backups, exports, plan files and what the Watch gets.
public struct GymPlaces: Codable, Hashable, Sendable {
    public struct Place: Codable, Hashable, Sendable {
        public let gymId: UUID
        public let latitude: Double
        public let longitude: Double
    }

    public private(set) var places: [Place] = []

    /// Meters around a saved place that still count as the gym.
    public static let radius = 150.0
    /// A fix worse than this says nothing about which building it is.
    public static let worstFix = 200.0

    public init() {}

    public func has(_ gymId: UUID) -> Bool { places.contains { $0.gymId == gymId } }

    /// False when the fix is too rough to save. An older place then stays.
    @discardableResult
    public mutating func save(_ gymId: UUID, at fix: PlaceFix) -> Bool {
        guard (0...100).contains(fix.accuracy) else { return false }
        remove(gymId)
        places.append(Place(gymId: gymId, latitude: fix.latitude, longitude: fix.longitude))
        return true
    }

    public mutating func remove(_ gymId: UUID) { places.removeAll { $0.gymId == gymId } }

    /// The nearest of these gyms at a fix, or nil away from all of them. A fix
    /// that is too rough keeps the answer from before.
    public func gym(at fix: PlaceFix, among gyms: Set<UUID>, before: UUID?) -> UUID? {
        guard (0...Self.worstFix).contains(fix.accuracy) else { return before }
        let near = places.filter { gyms.contains($0.gymId) }
            .map { (id: $0.gymId, meters: $0.meters(to: fix)) }
            .min { $0.meters < $1.meters }
        return near.flatMap { $0.meters <= Self.radius + fix.accuracy ? $0.id : nil }
    }
}

extension GymPlaces.Place {
    /// Along the ground, close enough for a gym's front door.
    func meters(to fix: PlaceFix) -> Double {
        let radian = Double.pi / 180
        let north = sin((fix.latitude - latitude) * radian / 2), east = sin((fix.longitude - longitude) * radian / 2)
        let part = north * north + cos(latitude * radian) * cos(fix.latitude * radian) * east * east
        return 2 * 6_371_000 * asin(min(1, part.squareRoot()))
    }
}

/// When walking into a gym may bring a reminder to start (S38): at most once a
/// day, and never during or after training.
public enum StartReminder {
    public static func isDue(today: LocalDay, last: LocalDay?, hasTrainedToday: Bool, isTraining: Bool) -> Bool {
        last != today && !hasTrainedToday && !isTraining
    }
}
