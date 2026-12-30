import FlexCore
import SwiftUI

extension EnvironmentValues {
    /// Whose body the muscle maps show. Set at the top of the app from the profile.
    @Entry var bodySex = Sex.male
}

/// FLEX's dot-art body. Bigger dots are primary muscles.
struct MuscleMapView: View {
    let side: BodySide
    let muscles: [MuscleUse]
    var onTap: ((Muscle) -> Void)?
    @Environment(\.bodySex) private var sex

    var body: some View {
        GeometryReader { geometry in
            let scale = geometry.size.height
            DotBody(body: .standing(sex), side: side, muscles: muscles)
            .contentShape(.rect)
            .gesture(
                SpatialTapGesture().onEnded { tap in
                    if let muscle = BodyMap.muscle(
                        atX: tap.location.x / scale, y: tap.location.y / scale, on: side, sex
                    ) { onTap?(muscle) }
                },
                including: onTap == nil ? .none : .all
            )
        }
        .aspectRatio(BodyMap.width, contentMode: .fit)
        .accessibilityElement()
        .accessibilityAddTraits(.isImage)
        .accessibilityLabel(side == .front ? "Muscle map, front" : "Muscle map, back")
        .accessibilityValue(spokenMuscles)
    }

    private var spokenMuscles: String {
        let shown = Set(BodyMap.dots(for: side, sex).compactMap(\.muscle))
        let parts = muscles.filter { shown.contains($0.muscle) }.map { "\($0.title), \($0.role.title)" }
        return parts.isEmpty ? "No muscles" : parts.joined(separator: ". ")
    }
}

/// Only the drawing. It has no closures, so SwiftUI skips it unless the
/// muscles change. Dots of one kind share a path, which makes five fills
/// instead of about 1,000.
private struct DotBody: View {
    enum Figure: Equatable { case standing(Sex), pose(Pose, Sex) }

    let figure: Figure
    let side: BodySide
    let muscles: [MuscleUse]

    init(body figure: Figure, side: BodySide, muscles: [MuscleUse]) {
        (self.figure, self.side, self.muscles) = (figure, side, muscles)
    }

    private var shape: (height: Double, spacing: Double, dots: [BodyDot]) {
        switch figure {
        case .standing(let sex): (1, BodyMap.spacing, BodyMap.dots(for: side, sex))
        case .pose(let pose, let sex): DotFigure.figure(pose, side, sex).map { ($0.height, $0.spacing, $0.dots) } ?? (1, BodyMap.spacing, [])
        }
    }

    var body: some View {
        Canvas { context, size in
            let shape = self.shape
            let scale = size.height / shape.height
            let uses = Dictionary(muscles.map { ($0.muscle, $0) }, uniquingKeysWith: { first, _ in first })
            var primary = Path(), secondary = Path(), auxiliary = Path(), unused = Path(), outline = Path()
            func add(_ dot: BodyDot, to path: inout Path, share: Double) {
                let radius = shape.spacing * share * scale
                path.addEllipse(in: CGRect(
                    x: dot.x * scale - radius, y: dot.y * scale - radius, width: radius * 2, height: radius * 2
                ))
            }
            for dot in shape.dots {
                guard let muscle = dot.muscle else {
                    add(dot, to: &outline, share: 0.16)
                    continue
                }
                let use = uses[muscle]
                switch use?.covers(dot.part) == true ? use?.role : nil {
                case .primary: add(dot, to: &primary, share: 0.44)
                case .secondary: add(dot, to: &secondary, share: 0.36)
                case .auxiliary: add(dot, to: &auxiliary, share: 0.28)
                case nil: add(dot, to: &unused, share: 0.24)
                }
            }
            context.fill(outline, with: .color(Theme.muscleBody))
            context.fill(unused, with: .color(Theme.muscleUnused))
            context.fill(auxiliary, with: .color(Theme.muscleAuxiliary))
            context.fill(secondary, with: .color(Theme.muscleSecondary))
            context.fill(primary, with: .color(Theme.musclePrimary))
        }
    }
}

/// A running, jumping or statue pose with the given muscles lit up (S58).
struct PoseView: View {
    let pose: Pose
    var side = BodySide.front
    var muscles: [MuscleUse] = []
    /// For VoiceOver. Nil when the picture is only decoration.
    var label: String?
    @Environment(\.bodySex) private var sex

    var body: some View {
        let figure = DotFigure.figure(pose, side, sex)
        DotBody(body: .pose(pose, sex), side: side, muscles: muscles)
            .aspectRatio(figure.map { $0.width / $0.height } ?? 1, contentMode: .fit)
            .accessibilityElement()
            .accessibilityLabel(label ?? "")
            .accessibilityHidden(label == nil)
    }
}

extension [MuscleUse] {
    /// Everything lit softly, for a figure that stands for no workout.
    static var statue: [MuscleUse] {
        Muscle.allCases.map { MuscleUse($0, $0.isLarge || $0 == .shoulders || $0 == .abdominals ? .primary : .secondary) }
    }
}

/// Front and back, side by side. The standing map, or the same muscles in a pose.
struct BodyPairView: View {
    let muscles: [MuscleUse]
    var pose: Pose?
    var onTap: ((Muscle) -> Void)?

    var body: some View {
        HStack(spacing: 24) {
            ForEach(BodySide.allCases, id: \.self) { side in
                VStack(spacing: 8) {
                    if let pose {
                        PoseView(pose: pose, side: side, muscles: muscles, label: side == .front ? "Muscle map, front" : "Muscle map, back")
                            .frame(maxHeight: 260)
                    } else {
                        MuscleMapView(side: side, muscles: muscles, onTap: onTap)
                            .frame(height: 280)
                    }
                    Text(side == .front ? "Front" : "Back")
                        .font(.flexFootnote)
                        .foregroundStyle(Theme.textSecondary)
                        .accessibilityHidden(true) // the map's own label says it
                }
            }
        }
        .frame(maxWidth: .infinity)
    }
}
