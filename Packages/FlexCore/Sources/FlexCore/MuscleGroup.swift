/// The areas of the body that the exercise editor shows as cards, so nobody scrolls past all 22 muscles (S59).
public enum MuscleGroup: String, CaseIterable, Sendable {
    // In the order of the cards
    case chest, back, shoulders, arms, legs, glutes, core, neck

    public var title: String { rawValue.capitalized }

    public var muscles: [Muscle] {
        switch self {
        case .chest: [.chest]
        case .back: [.lats, .middleBack, .lowerBack, .erectorSpinae, .traps]
        case .shoulders: [.shoulders, .rotatorCuff]
        case .arms: [.biceps, .triceps, .forearms]
        case .legs: [.quadriceps, .hamstrings, .calves, .adductors, .abductors, .hipFlexors, .tibialis]
        case .glutes: [.glutes]
        case .core: [.abdominals, .serratus]
        case .neck: [.neck]
        }
    }

    public init(_ muscle: Muscle) { self = Self.allCases.first { $0.muscles.contains(muscle) } ?? .core }

    /// The muscle to split into its parts as soon as the group opens, such as the abdominals for the core.
    /// Nil where several muscles have parts. Those show them once picked, so the list stays short.
    public var splitMuscle: Muscle? {
        guard let main = muscles.first, !main.parts.isEmpty, muscles.dropFirst().allSatisfy(\.parts.isEmpty) else { return nil }
        return main
    }

    /// The side that its small map shows.
    public var side: BodySide { self == .back || self == .glutes ? .back : .front }

    /// What its small map lights up and centers on: the muscles that people know the group by.
    /// The thighs stand for the legs, which are too long for a card.
    public var mapMuscles: [Muscle] { self == .legs ? [.quadriceps] : splitMuscle.map { [$0] } ?? muscles }

    /// The part of the standing map to show in a card with this shape, in the map's own units. Nil without a map.
    public func frame(_ sex: Sex, aspect: Double) -> MapFrame? {
        guard let figure = DotFigure.standing(side, sex) else { return nil }
        let dots = figure.dots.filter { dot in dot.muscle.map(mapMuscles.contains) == true }
        guard let left = dots.map(\.x).min(), let right = dots.map(\.x).max(),
              let top = dots.map(\.y).min(), let bottom = dots.map(\.y).max()
        else { return nil }
        // A little room around the muscles, and never so close that it stops looking like a body.
        let height = max((bottom - top) * 1.12, (right - left) * 1.12 / aspect, 0.275)
        return MapFrame(x: (left + right - height * aspect) / 2, y: (top + bottom - height) / 2, width: height * aspect, height: height)
    }
}

public struct MapFrame: Equatable, Sendable {
    public let x: Double, y: Double, width: Double, height: Double

    public func contains(_ dot: BodyDot, margin: Double) -> Bool {
        dot.x > x - margin && dot.x < x + width + margin && dot.y > y - margin && dot.y < y + height + margin
    }
}

extension Exercise {
    /// Whether a main muscle is in the group. Otherwise every press would be under arms.
    public func isMainly(_ group: MuscleGroup) -> Bool {
        muscles.contains { $0.role == .primary && group.muscles.contains($0.muscle) }
    }

    /// What a card says about its picks: "Primary", or "2 picked". Nil if there are none.
    public func summary(of group: MuscleGroup) -> String? {
        let roles = group.muscles.compactMap(role)
        return roles.count > 1 ? "\(roles.count) picked" : roles.first?.title
    }

    /// The group to open first: that of its main muscle.
    public var mainGroup: MuscleGroup? {
        (muscles.first { $0.role == .primary } ?? muscles.first).map { MuscleGroup($0.muscle) }
    }

    /// The muscles of the open group whose parts show: the picked ones, and the one the group stands for.
    public func splitMuscles(in group: MuscleGroup) -> [Muscle] {
        group.muscles.filter { !$0.parts.isEmpty && ($0 == group.splitMuscle || role(of: $0) != nil) }
    }
}
