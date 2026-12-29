import Foundation

/// What the user wants their body weight to do (S40).
public struct BodyWeightGoal: Codable, Hashable, Sendable {
    public enum Aim: String, Codable, CaseIterable, Sendable {
        case lose, gain, hold

        public var title: String { rawValue.capitalized }
    }

    public var aim: Aim
    public var target: Weight
    /// How far above or below the target is still fine. Nil shows only a line.
    public var range: Weight?

    public init(aim: Aim, target: Weight, range: Weight? = nil) {
        self.aim = aim
        self.target = target
        self.range = range
    }

    public func isReached(by weight: Weight) -> Bool {
        let now = weight.kilograms, goal = target.kilograms, room = range?.kilograms ?? 0
        return switch aim {
        case .lose: now <= goal + room + 0.001
        case .gain: now >= goal - room - 0.001
        case .hold: abs(now - goal) <= max(room, 1)
        }
    }

    /// `rate` is kilograms a week, or nil when it is not known yet.
    public func summary(now weight: Weight, rate: Double?) -> String {
        if isReached(by: weight) { return aim == .hold ? "In your range" : "You reached your goal" }
        guard let rate else { return "Add a few more weights to see your direction" }
        let toGoal = target.kilograms - weight.kilograms
        guard abs(rate) >= 0.05 else { return "Holding steady" }
        return rate * toGoal > 0 ? "Moving toward your goal" : "Moving away from your goal"
    }
}

extension Training {
    /// Kilograms a week over the past four weeks, from a straight line through the
    /// entries. Nil with fewer than two, or less than a week between them.
    public static func weeklyRate(_ weights: [BodyWeight], now: Date) -> Double? {
        let recent = weights.filter { $0.date <= now && now.timeIntervalSince($0.date) <= 28 * 86_400 }
        guard let first = recent.map(\.date).min(), let last = recent.map(\.date).max(), last.timeIntervalSince(first) >= 6.5 * 86_400 else { return nil }
        let points = recent.map { ($0.date.timeIntervalSince(first) / (7 * 86_400), $0.weight.kilograms) }
        let count = Double(points.count)
        let meanX = points.reduce(0) { $0 + $1.0 } / count, meanY = points.reduce(0) { $0 + $1.1 } / count
        let spread = points.reduce(0) { $0 + ($1.0 - meanX) * ($1.0 - meanX) }
        guard spread > 0 else { return nil }
        return points.reduce(0) { $0 + ($1.0 - meanX) * ($1.1 - meanY) } / spread
    }
}
