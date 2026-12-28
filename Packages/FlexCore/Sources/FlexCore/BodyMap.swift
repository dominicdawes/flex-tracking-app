import Foundation

public enum BodySide: String, CaseIterable, Sendable {
    case front, back
}

/// One dot of the body picture. The body is 1 unit tall and `BodyMap.width` wide.
public struct BodyDot: Hashable, Sendable {
    public var x: Double
    public var y: Double
    /// Nil for parts that are not a muscle, such as the head and hands.
    public var muscle: Muscle?
    /// Nil for a muscle that FLEX does not divide.
    public var part: MusclePart?
}

/// FLEX's own dot-art body. Every shape is a tilted oval, drawn for FLEX and
/// mirrored left to right.
public enum BodyMap {
    public static let width = 0.52
    /// The distance between dots.
    public static let spacing = 1.0 / 84

    public static let front = dots(.front)
    public static let back = dots(.back)

    public static func dots(for side: BodySide) -> [BodyDot] {
        side == .front ? front : back
    }

    /// The muscle nearest to a tap, within a small reach. Nil off the body.
    public static func muscle(atX x: Double, y: Double, on side: BodySide) -> Muscle? {
        let reach = spacing * 2.5
        var best: (distance: Double, muscle: Muscle)?
        for dot in dots(for: side) {
            guard let muscle = dot.muscle else { continue }
            let distance = hypot(dot.x - x, dot.y - y)
            if distance <= reach, distance < best?.distance ?? .infinity { best = (distance, muscle) }
        }
        return best?.muscle
    }

    /// A solid shape for the tiny map, on one side of the body. Mirror it at `width / 2`.
    public struct Shape: Sendable {
        /// Center, measured from the body's midline.
        public let x: Double, y: Double
        public let radiusX: Double, radiusY: Double
        /// Degrees. Positive leans the bottom outward.
        public let tilt: Double
        /// Nil for the body's outline.
        public let muscle: Muscle?
    }

    /// The outline first, then the muscles. Where they overlap, draw in this order.
    public static func shapes(for side: BodySide) -> [Shape] {
        func shape(_ oval: Oval, _ muscle: Muscle?) -> Shape {
            Shape(x: oval.x, y: oval.y, radiusX: oval.radiusX, radiusY: oval.radiusY, tilt: oval.tilt, muscle: muscle)
        }
        let muscles = side == .front ? frontMuscles : backMuscles
        return outline.map { shape($0, nil) } + muscles.reversed().map { shape($0.oval, $0.muscle) }
    }

    private struct Oval {
        /// Center, measured from the body's midline.
        var x: Double, y: Double
        var radiusX: Double, radiusY: Double
        /// Degrees. Positive leans the bottom outward.
        var tilt = 0.0

        /// Where a point is inside the oval, from -1 to 1: outward and down. Nil outside it.
        func place(_ px: Double, _ py: Double) -> (across: Double, along: Double)? {
            let angle = tilt * .pi / 180
            let dx = px - x, dy = py - y
            let across = (dx * cos(angle) - dy * sin(angle)) / radiusX
            let along = (dx * sin(angle) + dy * cos(angle)) / radiusY
            return across * across + along * along <= 1 ? (across, along) : nil
        }

        func contains(_ px: Double, _ py: Double) -> Bool { place(px, py) != nil }
    }

    /// How an oval divides into parts.
    private enum Split {
        case none
        case all(MusclePart)
        /// The upper part, down to a line across the oval, then the lower part.
        case along(Double, MusclePart, MusclePart)
        /// The inner part, out to a line down the oval, then the outer part.
        case across(Double, MusclePart, MusclePart)
        /// Inner, middle and outer thirds.
        case thirds(MusclePart, MusclePart, MusclePart)

        func part(at place: (across: Double, along: Double)) -> MusclePart? {
            switch self {
            case .none: nil
            case .all(let part): part
            case .along(let line, let upper, let lower): place.along < line ? upper : lower
            case .across(let line, let inner, let outer): place.across < line ? inner : outer
            case .thirds(let inner, let middle, let outer): place.across < -0.33 ? inner : place.across < 0.33 ? middle : outer
            }
        }
    }

    private struct Region {
        let muscle: Muscle, oval: Oval, split: Split

        init(_ muscle: Muscle, _ oval: Oval, _ split: Split = .none) {
            (self.muscle, self.oval, self.split) = (muscle, oval, split)
        }
    }

    private static let outline: [Oval] = [
        Oval(x: 0, y: 0.066, radiusX: 0.043, radiusY: 0.058),
        Oval(x: 0, y: 0.135, radiusX: 0.027, radiusY: 0.040),
        Oval(x: 0.050, y: 0.225, radiusX: 0.075, radiusY: 0.070),
        Oval(x: 0.030, y: 0.350, radiusX: 0.062, radiusY: 0.110),
        Oval(x: 0.040, y: 0.465, radiusX: 0.066, radiusY: 0.056),
        Oval(x: 0.146, y: 0.275, radiusX: 0.028, radiusY: 0.090, tilt: 10),
        Oval(x: 0.178, y: 0.410, radiusX: 0.023, radiusY: 0.082, tilt: 12),
        Oval(x: 0.202, y: 0.515, radiusX: 0.017, radiusY: 0.034, tilt: 8),
        Oval(x: 0.062, y: 0.600, radiusX: 0.049, radiusY: 0.125, tilt: 0),
        Oval(x: 0.064, y: 0.720, radiusX: 0.032, radiusY: 0.045),
        Oval(x: 0.066, y: 0.810, radiusX: 0.033, radiusY: 0.088),
        Oval(x: 0.066, y: 0.900, radiusX: 0.017, radiusY: 0.045),
        Oval(x: 0.074, y: 0.948, radiusX: 0.029, radiusY: 0.018),
    ]

    /// Where shapes overlap, the first one wins.
    private static let frontMuscles: [Region] = [
        Region(.neck, Oval(x: 0.012, y: 0.138, radiusX: 0.014, radiusY: 0.022)),
        Region(.traps, Oval(x: 0.045, y: 0.163, radiusX: 0.032, radiusY: 0.013, tilt: -25), .all(.upperTraps)),
        Region(.shoulders, Oval(x: 0.120, y: 0.205, radiusX: 0.031, radiusY: 0.040, tilt: 10), .across(0.1, .frontDelts, .sideDelts)),
        Region(.chest, Oval(x: 0.048, y: 0.223, radiusX: 0.043, radiusY: 0.036), .along(-0.2, .upperChest, .lowerChest)),
        Region(.biceps, Oval(x: 0.146, y: 0.290, radiusX: 0.021, radiusY: 0.048, tilt: 10)),
        Region(.forearms, Oval(x: 0.176, y: 0.400, radiusX: 0.021, radiusY: 0.062, tilt: 12), .across(0, .wristFlexors, .wristExtensors)),
        Region(.abdominals, Oval(x: 0.018, y: 0.350, radiusX: 0.026, radiusY: 0.088), .along(0.05, .upperAbs, .lowerAbs)),
        Region(.abdominals, Oval(x: 0.066, y: 0.372, radiusX: 0.015, radiusY: 0.054, tilt: -6), .all(.obliques)),
        Region(.serratus, Oval(x: 0.071, y: 0.288, radiusX: 0.013, radiusY: 0.026, tilt: -20)),
        Region(.hipFlexors, Oval(x: 0.050, y: 0.476, radiusX: 0.017, radiusY: 0.036, tilt: -35)),
        Region(.abductors, Oval(x: 0.093, y: 0.500, radiusX: 0.014, radiusY: 0.045, tilt: 4)),
        Region(.adductors, Oval(x: 0.026, y: 0.560, radiusX: 0.015, radiusY: 0.062, tilt: 8)),
        Region(.quadriceps, Oval(x: 0.068, y: 0.605, radiusX: 0.036, radiusY: 0.095), .thirds(.innerQuads, .middleQuads, .outerQuads)),
        Region(.tibialis, Oval(x: 0.074, y: 0.806, radiusX: 0.012, radiusY: 0.072, tilt: -3)),
        Region(.calves, Oval(x: 0.067, y: 0.805, radiusX: 0.025, radiusY: 0.062), .along(0.25, .upperCalves, .lowerCalves)),
    ]

    private static let backMuscles: [Region] = [
        Region(.neck, Oval(x: 0.010, y: 0.128, radiusX: 0.014, radiusY: 0.018)),
        Region(.traps, Oval(x: 0.022, y: 0.192, radiusX: 0.046, radiusY: 0.042), .along(-0.1, .upperTraps, .lowerTraps)),
        Region(.shoulders, Oval(x: 0.120, y: 0.205, radiusX: 0.031, radiusY: 0.040, tilt: 10), .across(0.1, .rearDelts, .sideDelts)),
        Region(.rotatorCuff, Oval(x: 0.076, y: 0.226, radiusX: 0.020, radiusY: 0.018, tilt: 15)),
        Region(.middleBack, Oval(x: 0.022, y: 0.268, radiusX: 0.028, radiusY: 0.045)),
        Region(.lats, Oval(x: 0.070, y: 0.295, radiusX: 0.032, radiusY: 0.068, tilt: -14)),
        Region(.triceps, Oval(x: 0.146, y: 0.285, radiusX: 0.022, radiusY: 0.052, tilt: 10), .across(0, .tricepsLongHead, .tricepsOuterHead)),
        Region(.forearms, Oval(x: 0.176, y: 0.400, radiusX: 0.021, radiusY: 0.062, tilt: 12), .across(0, .wristFlexors, .wristExtensors)),
        Region(.lowerBack, Oval(x: 0.020, y: 0.378, radiusX: 0.030, radiusY: 0.046)),
        Region(.abdominals, Oval(x: 0.070, y: 0.388, radiusX: 0.014, radiusY: 0.036, tilt: -6), .all(.obliques)),
        Region(.abductors, Oval(x: 0.090, y: 0.445, radiusX: 0.016, radiusY: 0.026)),
        Region(.glutes, Oval(x: 0.046, y: 0.482, radiusX: 0.044, radiusY: 0.040), .along(-0.25, .upperGlutes, .lowerGlutes)),
        Region(.adductors, Oval(x: 0.022, y: 0.570, radiusX: 0.012, radiusY: 0.040, tilt: 6)),
        Region(.hamstrings, Oval(x: 0.066, y: 0.620, radiusX: 0.037, radiusY: 0.082), .across(0, .innerHamstrings, .outerHamstrings)),
        Region(.calves, Oval(x: 0.067, y: 0.795, radiusX: 0.028, radiusY: 0.066), .along(0.25, .upperCalves, .lowerCalves)),
    ]

    private static func dots(_ side: BodySide) -> [BodyDot] {
        let muscles = side == .front ? frontMuscles : backMuscles
        let halfColumns = Int(width / 2 / spacing)
        let rows = Int(1 / spacing)
        var dots: [BodyDot] = []
        for row in 0..<rows {
            let y = (Double(row) + 0.5) * spacing
            for column in -halfColumns..<halfColumns {
                let offset = (Double(column) + 0.5) * spacing
                let fromMidline = abs(offset)
                var dot = BodyDot(x: width / 2 + offset, y: y)
                for region in muscles {
                    guard let place = region.oval.place(fromMidline, y) else { continue }
                    (dot.muscle, dot.part) = (region.muscle, region.split.part(at: place))
                    break
                }
                guard dot.muscle != nil || outline.contains(where: { $0.contains(fromMidline, y) }) else { continue }
                dots.append(dot)
            }
        }
        return dots
    }
}
