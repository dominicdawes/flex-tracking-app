import Foundation

/// A place the user trains, such as "Home Planet Fitness".
public struct Gym: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var name: String
    public var archivedAt: Date?
    /// Its plates, dumbbells and bars. Nil means the usual ones.
    public var gear: GymGear?

    public init(id: UUID = UUID(), name: String, archivedAt: Date? = nil, gear: GymGear? = nil) {
        self.id = id
        self.name = name
        self.archivedAt = archivedAt
        self.gear = gear
    }
}

/// The machine the user picks for an exercise at one gym. Remembered from the
/// first time they choose it, so the right starting weight comes up next time.
public struct GymMachine: Codable, Hashable, Sendable {
    public var gymId: UUID
    public var exerciseId: UUID
    public var equipmentId: UUID

    public init(gymId: UUID, exerciseId: UUID, equipmentId: UUID) {
        self.gymId = gymId
        self.exerciseId = exerciseId
        self.equipmentId = equipmentId
    }
}
