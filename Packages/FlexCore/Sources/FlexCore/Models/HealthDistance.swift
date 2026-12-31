import Foundation

/// The kinds of distance that Apple Health keeps apart (M8).
public enum HealthDistance: String, CaseIterable, Sendable {
    case walkingRunning, cycling, rowing, swimming

    /// Nil when Apple Health has no place for it, such as a sled or a ski machine.
    public init?(exercise name: String) {
        let words = ActivityWords.words(name)
        func has(_ any: String...) -> Bool { !words.isDisjoint(with: any) }
        if has("ski", "skierg", "sled") { return nil }
        if has("swim", "swims", "swimming", "freestyle", "breaststroke", "backstroke") { self = .swimming }
        else if has("bike", "bicycling", "cycling", "bikeerg") { self = .cycling }
        else if has("rowing", "rower", "row") { self = .rowing }
        else if has("sprint", "sprints", "running", "run", "runs", "runner", "jogging", "shuttle", "walk", "walking", "treadmill") { self = .walkingRunning }
        else { return nil }
    }
}

extension Session {
    /// Meters of each kind, from the sets that were logged with a distance.
    public var healthDistances: [HealthDistance: Double] {
        var meters: [HealthDistance: Double] = [:]
        for exercise in blocks.flatMap(\.exercises) {
            guard let kind = HealthDistance(exercise: exercise.name) else { continue }
            let sum = exercise.sets.reduce(0) { $0 + max(0, $1.meters ?? 0) }
            if sum > 0 { meters[kind, default: 0] += sum }
        }
        return meters
    }
}
