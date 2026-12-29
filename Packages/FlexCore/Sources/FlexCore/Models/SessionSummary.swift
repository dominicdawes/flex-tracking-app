import Foundation

/// A finished workout in the history list, without its sets.
public struct SessionSummary: Hashable, Identifiable, Sendable {
    public var id: UUID
    public var workoutId: UUID?
    public var name: String
    public var day: LocalDay
    /// Without pauses.
    public var activeSeconds: Int
    public var sets: Int
    public var gymName: String?

    public init(id: UUID, workoutId: UUID? = nil, name: String, day: LocalDay, activeSeconds: Int, sets: Int, gymName: String? = nil) {
        self.id = id
        self.workoutId = workoutId
        self.name = name
        self.day = day
        self.activeSeconds = activeSeconds
        self.sets = sets
        self.gymName = gymName
    }

    /// "52 min · 14 sets · Home Planet Fitness"
    public var details: String {
        let time = activeSeconds < 60 ? "\(activeSeconds) s" : durationText(activeSeconds / 60 * 60)
        return [time, "\(sets) \(sets == 1 ? "set" : "sets")", gymName].compactMap(\.self).joined(separator: " · ")
    }
}
