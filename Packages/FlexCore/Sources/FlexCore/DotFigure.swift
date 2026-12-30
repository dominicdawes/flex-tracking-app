import Foundation

/// Dot-art poses besides the standing map (S58).
public enum Pose: String, CaseIterable, Sendable {
    case run, jump, classic
}

extension Sex {
    /// What the names of the pictures start with.
    public var artPrefix: String { self == .female ? "female-" : "" }
}

/// A pose from one side. One unit is the body's height.
public struct DotFigure: Sendable {
    public let width: Double
    public let height: Double
    public let spacing: Double
    public let dots: [BodyDot]
    /// A barbell and the like. Only the story figures hold any.
    public let gear: [BodyDot]

    /// Read once, on first use. Call it away from the main thread at launch.
    public static let all: [Sex: [Pose: [BodySide: DotFigure]]] = load("Poses", Pose.self)
    /// The figures of the muscle look on a story. Read on first use, because most launches never need them.
    private static let stories: [Sex: [StoryPose: [BodySide: DotFigure]]] = load("StoryPoses", StoryPose.self)

    public static func story(_ pose: StoryPose, _ side: BodySide, _ sex: Sex) -> DotFigure? { stories[sex]?[pose]?[side] }

    /// Nil only if FLEX's own file is broken, which the tests rule out.
    public static func figure(_ pose: Pose, _ side: BodySide, _ sex: Sex) -> DotFigure? { all[sex]?[pose]?[side] }

    private struct Stored: Decodable {
        var width: Double, height: Double, spacing: Double
        /// x, y, x, y and so on for each muscle, or `muscle.part`, or `body`.
        var dots: [String: [Double]]
    }

    private static func load<P: Hashable & CaseIterable & RawRepresentable<String>>(_ file: String, _: P.Type) -> [Sex: [P: [BodySide: DotFigure]]] {
        guard let url = Bundle.module.url(forResource: file, withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let stored = try? JSONDecoder().decode([String: Stored].self, from: data)
        else { return [:] }
        var all: [Sex: [P: [BodySide: DotFigure]]] = [:]
        for sex in Sex.allCases {
            for (pose, side) in P.allCases.flatMap({ pose in BodySide.allCases.map { (pose, $0) } }) {
                guard let figure = stored["\(sex.artPrefix)\(pose.rawValue)-\(side.rawValue)"] else { continue }
                all[sex, default: [:]][pose, default: [:]][side] = DotFigure(
                    width: figure.width, height: figure.height, spacing: figure.spacing,
                    dots: figure.dots.sorted { $0.key < $1.key }.flatMap { name, places in name == "gear" ? [] : dots(name, places) },
                    gear: dots("gear", figure.dots["gear"] ?? [])
                )
            }
        }
        return all
    }

    private static func dots(_ name: String, _ places: [Double]) -> [BodyDot] {
        let parts = name.split(separator: ".").map(String.init)
        let muscle = parts.first.flatMap(Muscle.init), part = parts.count > 1 ? MusclePart(rawValue: parts[1]) : nil
        return stride(from: 0, to: places.count - 1, by: 2).map {
            BodyDot(x: places[$0], y: places[$0 + 1], muscle: muscle, part: part)
        }
    }
}

extension BlockType {
    /// Runs through stations or intervals, rather than sets with rest.
    var isConditioning: Bool { isTimed || self == .circuit || self == .hyrox }
}

private func pose(_ blocks: [BlockType], _ activity: Activity?) -> Pose {
    switch activity {
    case .running, .cycling, .rowing, .stairClimbing, .jumpRope, .elliptical, .mixedCardio, .hiit: return .run
    default: return blocks.filter(\.isConditioning).count * 2 > blocks.count ? .run : .classic
    }
}

extension Workout {
    /// The art on its page (S57): the runner for cardio and intervals, or else the statue.
    public var pose: Pose { FlexCore.pose(blocks.map(\.type), activity ?? type.usualActivity) }
}

extension Session {
    public var pose: Pose { FlexCore.pose(blocks.map(\.type), activity) }
}

/// Exercises with a picture at the start and the end of the movement (S58).
/// Raw values are the picture's name, before `-start` or `-stop`.
public enum ExerciseArt: String, CaseIterable, Sendable {
    case chestPress = "standing-chest-press"
    case shoulderPress = "standing-shoulder-press"
    case bicepsCurl = "cable-biceps-curl"
    case tricepsExtension = "triceps-extension"
    case legCurl = "standing-leg-curl"
    case crunch = "cable-crunch"
    case smithBenchPress = "smith-bench-press"
    case legPress = "leg-press"
    case row = "diverging-row"
    case lunge = "cable-lunge"
    case torsoRotation = "torso-rotation"

    /// Library exercises that the picture really shows. The last three have no
    /// library exercise yet, so only one that the user names the same finds them.
    public var exerciseNames: [String] {
        switch self {
        case .chestPress: ["Standing Cable Chest Press"]
        case .shoulderPress: ["Cable Shoulder Press"]
        case .bicepsCurl: ["Standing Biceps Cable Curl"]
        case .tricepsExtension: ["Triceps Pushdown", "Triceps Pushdown - Rope Attachment", "Triceps Pushdown - V-Bar Attachment"]
        case .legCurl: ["Standing Leg Curl"]
        case .crunch: ["Cable Crunch"]
        case .smithBenchPress: ["Smith Machine Bench Press"]
        case .legPress: ["Leg Press"]
        case .row: ["Diverging Row", "Standing Cable Row"]
        case .lunge: ["Cable Lunge"]
        case .torsoRotation: ["Torso Rotation", "Cable Torso Rotation"]
        }
    }

    private static let byName = Dictionary(uniqueKeysWithValues: allCases.flatMap { art in art.exerciseNames.map { ($0.lowercased(), art) } })

    public init?(exercise name: String) {
        guard let art = Self.byName[name.trimmingCharacters(in: .whitespaces).lowercased()] else { return nil }
        self = art
    }

    /// Wider than tall, so the two pictures go above each other.
    public var isWide: Bool { self == .legPress }
}
