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

/// FLEX's own dot-art bodies, one for each sex. Every shape is a tilted oval,
/// drawn for FLEX and mirrored left to right. `scripts/build-dot-art.py` reads this file.
public enum BodyMap {
    public static let width = 0.52
    /// The distance between dots. The Watch's pictures have fewer.
    public static let spacing = 1.0 / 105

    /// One body in every size, front and back. Made on first use.
    private struct Figure {
        let large: [[BodyDot]]
        let small: [Density: [[BodyDot]]]

        init(_ sex: Sex) {
            large = BodySide.allCases.map { BodyMap.dots($0, sex, spacing: spacing) }
            small = Dictionary(uniqueKeysWithValues: Density.allCases.map { density in
                (density, BodySide.allCases.map { BodyMap.dots($0, sex, spacing: density.spacing) })
            })
        }
    }

    private static let male = Figure(.male)
    private static let female = Figure(.female)

    private static func figure(_ sex: Sex) -> Figure { sex == .male ? male : female }

    /// Fewer, larger dots, for a body too small for all of them.
    public enum Density: Double, CaseIterable, Sendable {
        /// The small map beside a workout's muscles.
        case low = 70
        /// Rows, where the body is about 44 points tall.
        case lowest = 45

        public var spacing: Double { 1 / rawValue }
    }

    public static func dots(for side: BodySide, _ sex: Sex, _ density: Density) -> [BodyDot] {
        figure(sex).small[density]?[side == .front ? 0 : 1] ?? []
    }

    public static func dots(for side: BodySide, _ sex: Sex) -> [BodyDot] {
        figure(sex).large[side == .front ? 0 : 1]
    }

    /// The muscle nearest to a tap, within a small reach. Nil off the body.
    public static func muscle(atX x: Double, y: Double, on side: BodySide, _ sex: Sex) -> Muscle? {
        let reach = 0.03
        var best: (distance: Double, muscle: Muscle)?
        for dot in dots(for: side, sex) {
            guard let muscle = dot.muscle else { continue }
            let distance = hypot(dot.x - x, dot.y - y)
            if distance <= reach, distance < best?.distance ?? .infinity { best = (distance, muscle) }
        }
        return best?.muscle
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

    /// The lines on the abs are dots left out: the midline, and these rows on the male body.
    private static let abLines = [0.297, 0.335, 0.373]
    /// The female body is softer: the midline ends at the navel, and a line of tiny dots on
    /// each side curves with the waist. It is nearest the middle at `y`.
    private static let femaleNavel = 0.379
    private static let femaleSide = (x: 0.037, y: 0.350, bend: 4.4, top: 0.286, bottom: 0.386)

    // The female body: slim and athletic, with narrower shoulders, slim lats, a small waist, a soft curve
    // at the hips, long slim legs, and hair to the shoulders.

    private static let femaleOutline: [Oval] = [
        Oval(x: 0, y: 0.064, radiusX: 0.043, radiusY: 0.056),
        Oval(x: 0.040, y: 0.096, radiusX: 0.019, radiusY: 0.057, tilt: 6),
        Oval(x: 0, y: 0.138, radiusX: 0.021, radiusY: 0.040),
        Oval(x: 0.034, y: 0.220, radiusX: 0.054, radiusY: 0.060),
        Oval(x: 0.022, y: 0.335, radiusX: 0.044, radiusY: 0.110),
        Oval(x: 0.026, y: 0.412, radiusX: 0.050, radiusY: 0.050),
        Oval(x: 0.036, y: 0.482, radiusX: 0.056, radiusY: 0.072),
        Oval(x: 0.111, y: 0.275, radiusX: 0.021, radiusY: 0.086, tilt: 11),
        Oval(x: 0.145, y: 0.408, radiusX: 0.018, radiusY: 0.080, tilt: 14),
        Oval(x: 0.171, y: 0.508, radiusX: 0.014, radiusY: 0.033, tilt: 10),
        Oval(x: 0.049, y: 0.590, radiusX: 0.040, radiusY: 0.135, tilt: -4),
        Oval(x: 0.046, y: 0.720, radiusX: 0.024, radiusY: 0.045),
        Oval(x: 0.047, y: 0.804, radiusX: 0.026, radiusY: 0.088),
        Oval(x: 0.047, y: 0.900, radiusX: 0.014, radiusY: 0.045),
        Oval(x: 0.053, y: 0.948, radiusX: 0.024, radiusY: 0.018),
    ]

    private static let femaleFrontMuscles: [Region] = [
        Region(.neck, Oval(x: 0.010, y: 0.142, radiusX: 0.012, radiusY: 0.021)),
        Region(.traps, Oval(x: 0.037, y: 0.168, radiusX: 0.028, radiusY: 0.011, tilt: -25), .all(.upperTraps)),
        Region(.shoulders, Oval(x: 0.090, y: 0.207, radiusX: 0.024, radiusY: 0.035, tilt: 11), .across(0.1, .frontDelts, .sideDelts)),
        Region(.chest, Oval(x: 0.040, y: 0.230, radiusX: 0.034, radiusY: 0.037), .along(-0.25, .upperChest, .lowerChest)),
        Region(.biceps, Oval(x: 0.112, y: 0.288, radiusX: 0.016, radiusY: 0.046, tilt: 11)),
        Region(.forearms, Oval(x: 0.143, y: 0.398, radiusX: 0.017, radiusY: 0.060, tilt: 14), .across(0, .wristFlexors, .wristExtensors)),
        Region(.abdominals, Oval(x: 0.014, y: 0.354, radiusX: 0.034, radiusY: 0.084), .along(0.05, .upperAbs, .lowerAbs)),
        Region(.abdominals, Oval(x: 0.047, y: 0.352, radiusX: 0.0155, radiusY: 0.060, tilt: 0), .all(.obliques)),
        Region(.serratus, Oval(x: 0.056, y: 0.288, radiusX: 0.011, radiusY: 0.025, tilt: -10)),
        Region(.hipFlexors, Oval(x: 0.042, y: 0.474, radiusX: 0.015, radiusY: 0.036, tilt: -35)),
        Region(.abductors, Oval(x: 0.079, y: 0.502, radiusX: 0.012, radiusY: 0.044, tilt: 0)),
        Region(.adductors, Oval(x: 0.019, y: 0.560, radiusX: 0.012, radiusY: 0.062, tilt: 6)),
        Region(.quadriceps, Oval(x: 0.052, y: 0.598, radiusX: 0.030, radiusY: 0.099, tilt: -4), .thirds(.innerQuads, .middleQuads, .outerQuads)),
        Region(.tibialis, Oval(x: 0.053, y: 0.803, radiusX: 0.010, radiusY: 0.070, tilt: -3)),
        Region(.calves, Oval(x: 0.048, y: 0.800, radiusX: 0.020, radiusY: 0.062), .along(0.25, .upperCalves, .lowerCalves)),
    ]

    private static let femaleBackMuscles: [Region] = [
        Region(.neck, Oval(x: 0.009, y: 0.134, radiusX: 0.012, radiusY: 0.018)),
        Region(.traps, Oval(x: 0.019, y: 0.195, radiusX: 0.039, radiusY: 0.040), .along(-0.1, .upperTraps, .lowerTraps)),
        Region(.shoulders, Oval(x: 0.090, y: 0.207, radiusX: 0.024, radiusY: 0.035, tilt: 11), .across(0.1, .rearDelts, .sideDelts)),
        Region(.rotatorCuff, Oval(x: 0.056, y: 0.226, radiusX: 0.015, radiusY: 0.017, tilt: 15)),
        Region(.middleBack, Oval(x: 0.016, y: 0.266, radiusX: 0.022, radiusY: 0.042)),
        Region(.lats, Oval(x: 0.051, y: 0.290, radiusX: 0.020, radiusY: 0.058, tilt: -8)),
        Region(.triceps, Oval(x: 0.112, y: 0.284, radiusX: 0.017, radiusY: 0.050, tilt: 11), .across(0, .tricepsLongHead, .tricepsOuterHead)),
        Region(.forearms, Oval(x: 0.143, y: 0.398, radiusX: 0.017, radiusY: 0.060, tilt: 14), .across(0, .wristFlexors, .wristExtensors)),
        Region(.lowerBack, Oval(x: 0.017, y: 0.374, radiusX: 0.026, radiusY: 0.044)),
        Region(.abdominals, Oval(x: 0.052, y: 0.380, radiusX: 0.013, radiusY: 0.036, tilt: 6), .all(.obliques)),
        Region(.abductors, Oval(x: 0.070, y: 0.452, radiusX: 0.013, radiusY: 0.026, tilt: 12)),
        Region(.glutes, Oval(x: 0.040, y: 0.485, radiusX: 0.0355, radiusY: 0.041), .along(-0.25, .upperGlutes, .lowerGlutes)),
        Region(.adductors, Oval(x: 0.017, y: 0.570, radiusX: 0.010, radiusY: 0.038, tilt: 5)),
        Region(.hamstrings, Oval(x: 0.050, y: 0.618, radiusX: 0.031, radiusY: 0.086, tilt: -4), .across(0, .innerHamstrings, .outerHamstrings)),
        Region(.calves, Oval(x: 0.048, y: 0.790, radiusX: 0.022, radiusY: 0.066), .along(0.25, .upperCalves, .lowerCalves)),
    ]

    private static func dots(_ side: BodySide, _ sex: Sex, spacing: Double) -> [BodyDot] {
        let (outline, muscles) = switch (sex, side) {
        case (.male, .front): (outline, frontMuscles)
        case (.male, .back): (outline, backMuscles)
        case (.female, .front): (femaleOutline, femaleFrontMuscles)
        case (.female, .back): (femaleOutline, femaleBackMuscles)
        }
        // Too few dots leave no room for lines between them.
        let hasAbLines = side == .front && spacing <= 1.0 / 70
        let abRows = sex == .male ? Set(abLines.map { Int($0 / spacing) }) : []
        let halfColumns = Int(width / 2 / spacing)
        let rows = Int(1 / spacing)
        var dots: [BodyDot] = []
        for row in 0..<rows {
            let y = (Double(row) + 0.5) * spacing
            for column in -halfColumns...halfColumns { // one column is the midline
                let offset = Double(column) * spacing
                let fromMidline = abs(offset)
                var dot = BodyDot(x: width / 2 + offset, y: y)
                for region in muscles {
                    guard let place = region.oval.place(fromMidline, y) else { continue }
                    (dot.muscle, dot.part) = (region.muscle, region.split.part(at: place))
                    break
                }
                if hasAbLines, dot.muscle == .abdominals {
                    if column == 0, sex == .male || y < femaleNavel { continue }
                    if dot.part != .obliques, abRows.contains(row) { continue }
                    if sex == .female, y > femaleSide.top, y < femaleSide.bottom {
                        let line = femaleSide.x + femaleSide.bend * (y - femaleSide.y) * (y - femaleSide.y)
                        if abs(column) == Int((line / spacing).rounded()) { (dot.muscle, dot.part) = (nil, nil) }
                    }
                }
                guard dot.muscle != nil || outline.contains(where: { $0.contains(fromMidline, y) }) else { continue }
                dots.append(dot)
            }
        }
        return dots
    }
}
