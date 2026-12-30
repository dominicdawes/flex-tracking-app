import Foundation

/// Where a workout happened, for the location look of a story (C12). It is only made for a story,
/// and never saved.
public struct StoryPlace: Equatable, Sendable {
    /// The user's own name for the gym. FLEX asks no server for one.
    public var name: String?
    public var latitude: Double
    public var longitude: Double

    public init(name: String?, latitude: Double, longitude: Double) {
        self.name = name.flatMap { $0.isEmpty ? nil : $0 }
        self.latitude = latitude
        self.longitude = longitude
    }

    /// How long after a workout the phone still counts as being where it happened.
    public static let fresh: TimeInterval = 2 * 3_600

    /// "40.75° N, 73.98° W". Two decimals are about a kilometer: a part of town, not a front door, because a story is public.
    public var coordinates: String {
        func text(_ value: Double, _ plus: String, _ minus: String) -> String {
            let hundredths = Int((abs(value) * 100).rounded())
            let decimals = hundredths % 100
            return "\(hundredths / 100).\(decimals < 10 ? "0" : "")\(decimals)° \(value < 0 ? minus : plus)"
        }
        return "\(text(latitude, "N", "S")), \(text(longitude, "E", "W"))"
    }
}

extension ShareCard {
    /// Whether the phone can still be where the workout was.
    public func isFresh(at now: Date) -> Bool {
        end.map { now.timeIntervalSince($0) < StoryPlace.fresh } ?? false
    }

    /// The saved place of the workout's gym. Without one, where the phone is, but only soon after the
    /// workout: a post from Logs days later must not show the user's home.
    public func whereabouts(places: GymPlaces, fix: PlaceFix?, at now: Date) -> StoryPlace? {
        if let gymId, let saved = places.places.first(where: { $0.gymId == gymId }) {
            return StoryPlace(name: gymName, latitude: saved.latitude, longitude: saved.longitude)
        }
        guard let fix, isFresh(at: now), (0...1_000).contains(fix.accuracy) else { return nil }
        return StoryPlace(name: gymName, latitude: fix.latitude, longitude: fix.longitude)
    }
}
