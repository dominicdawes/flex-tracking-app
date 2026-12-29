import Foundation

extension Exercise {
    /// Exercises that could stand in for this one, best first. They share a
    /// primary muscle, and the same push or pull pattern when both are known.
    /// Only ones the user has the equipment for.
    public func suggestedAlternates(from library: [Exercise], with kinds: Set<EquipmentKind>? = nil, limit: Int = 6) -> [Exercise] {
        let primary = Set(muscles.filter { $0.role == .primary }.map(\.muscle))
        let secondary = Set(muscles.filter { $0.role == .secondary }.map(\.muscle))
        guard !primary.isEmpty else { return [] }

        func score(_ other: Exercise) -> Int? {
            guard other.id != id, other.archivedAt == nil, other.canBeDone(with: kinds) else { return nil }
            if let pattern, let otherPattern = other.pattern, pattern != otherPattern { return nil }
            var score = 0
            for use in other.muscles {
                switch (use.role, primary.contains(use.muscle), secondary.contains(use.muscle)) {
                case (.primary, true, _): score += 6
                case (.secondary, true, _): score += 1
                case (.secondary, _, true): score += 2
                case (.primary, _, true): score += 1
                case (.auxiliary, _, _): break
                default: score -= 1
                }
            }
            guard other.muscles.contains(where: { $0.role == .primary && primary.contains($0.muscle) }) else {
                return nil
            }
            if other.category == category { score += 3 }
            if other.defaultEquipment == defaultEquipment { score += 1 }
            return score
        }

        return library.compactMap { other in score(other).map { (other, $0) } }
            .sorted { $0.1 != $1.1 ? $0.1 > $1.1 : $0.0.name < $1.0.name }
            .prefix(limit).map(\.0)
    }
}
