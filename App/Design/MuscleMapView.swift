import FlexCore
import SwiftUI

extension EnvironmentValues {
    /// Whose body the muscle maps show. Set at the top of the app from the profile.
    @Entry var bodySex = Sex.male
}

/// FLEX's dot-art body. Color shows the muscles, and the strength of the dots shows light and shadow.
struct MuscleMapView: View {
    let side: BodySide
    let muscles: [MuscleUse]
    /// Muscles that got too many sets. They are red, and pulse slowly (C15).
    var tooMuch: [Muscle] = []
    var onTap: ((Muscle) -> Void)?
    @Environment(\.bodySex) private var sex

    var body: some View {
        GeometryReader { geometry in
            let scale = geometry.size.height
            ZStack {
                DotBody(body: .standing(sex), side: side, muscles: tooMuch.isEmpty ? muscles : muscles.filter { !tooMuch.contains($0.muscle) })
                if !tooMuch.isEmpty { RedMuscles(side: side, muscles: tooMuch) }
            }
            .contentShape(.rect)
            .gesture(
                SpatialTapGesture().onEnded { tap in
                    if let muscle = DotFigure.standing(side, sex)?.muscle(atX: tap.location.x / scale, y: tap.location.y / scale) { onTap?(muscle) }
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
        let shown = Set(DotFigure.standing(side, sex)?.dots.compactMap(\.muscle) ?? [])
        let parts = tooMuch.filter(shown.contains).map { "\($0.title), too much" }
            + muscles.filter { shown.contains($0.muscle) && !tooMuch.contains($0.muscle) }.map { "\($0.title), \($0.role.title)" }
        return parts.isEmpty ? "No muscles" : parts.joined(separator: ". ")
    }
}

/// Lies on the body. Only its opacity moves, so the dots are drawn once.
private struct RedMuscles: View {
    let side: BodySide
    let muscles: [Muscle]
    @Environment(\.bodySex) private var sex
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isSoft = false

    var body: some View {
        Canvas { context, size in
            guard let figure = DotFigure.standing(side, sex) else { return }
            DotPaths(
                figure, muscles: muscles.map { MuscleUse($0, .primary) }, scale: size.height / figure.height,
                isOnDark: context.environment.colorScheme == .dark, isBold: true, onlyLit: true
            )
            .fill(context) { _ in Theme.strainOver }
        }
        .opacity(isSoft ? 0.5 : 1)
        // Three and a half seconds for a whole breath. It never flashes.
        .animation(reduceMotion ? nil : .easeInOut(duration: 1.75).repeatForever(autoreverses: true), value: isSoft)
        .onAppear { isSoft = !reduceMotion }
        .onChange(of: reduceMotion) { isSoft = !reduceMotion }
        .allowsHitTesting(false)
    }
}

/// Only the drawing. It has no closures, so SwiftUI skips it unless the
/// muscles change. Dots of one kind share a path, which makes about 40 fills
/// instead of about 5,000.
private struct DotBody: View {
    enum Figure: Equatable { case standing(Sex), pose(Pose, Sex) }

    let figure: Figure
    let side: BodySide
    let muscles: [MuscleUse]

    init(body figure: Figure, side: BodySide, muscles: [MuscleUse]) {
        (self.figure, self.side, self.muscles) = (figure, side, muscles)
    }

    private var shape: DotFigure? {
        switch figure {
        case .standing(let sex): DotFigure.standing(side, sex)
        case .pose(let pose, let sex): DotFigure.figure(pose, side, sex)
        }
    }

    var body: some View {
        Canvas { context, size in
            guard let shape else { return }
            DotPaths(shape, muscles: muscles, scale: size.height / shape.height, isOnDark: context.environment.colorScheme == .dark)
                .fill(context) { role in
                    switch role {
                    case .primary: Theme.musclePrimary
                    case .secondary: Theme.muscleSecondary
                    case .auxiliary: Theme.muscleAuxiliary
                    case nil: Theme.muscleSkin
                    }
                }
        }
    }
}

/// A shaded body as one path for each color and level of light.
struct DotPaths {
    private struct Kind: Hashable {
        let role: MuscleRole?
        let light: Double
    }

    private var paths: [Kind: Path] = [:]
    private let isOnDark: Bool
    private let isBold: Bool

    /// `frame` leaves out the dots outside it, for a close-up. `isBold` keeps the lit muscles strong on a light page, at small sizes.
    /// `onlyLit` leaves out the rest of the body.
    init(_ figure: DotFigure, in frame: MapFrame? = nil, muscles: [MuscleUse], scale: Double, isOnDark: Bool, isBold: Bool = false, onlyLit: Bool = false) {
        (self.isOnDark, self.isBold) = (isOnDark, isBold)
        let uses = Dictionary(muscles.map { ($0.muscle, $0) }, uniquingKeysWith: { first, _ in first })
        for dot in figure.gear + figure.dots where frame?.contains(dot, margin: figure.spacing) != false {
            let use = dot.muscle.flatMap { uses[$0] }, role = use?.covers(dot.part) == true ? use?.role : nil
            if onlyLit, role == nil { continue }
            let radius = DotShade(light: dot.light, isLit: role != nil, isOnDark: isOnDark || isBold && role != nil).radius * figure.spacing * scale
            let place = CGRect(x: dot.x * scale - radius, y: dot.y * scale - radius, width: radius * 2, height: radius * 2)
            paths[Kind(role: role, light: dot.light), default: Path()].addEllipse(in: place)
        }
    }

    /// `color` gives the color of each kind of dot at full strength. Nil is skin and equipment.
    func fill(_ context: GraphicsContext, color: (MuscleRole?) -> Color) {
        for (kind, path) in paths {
            let shade = DotShade(light: kind.light, isLit: kind.role != nil, isOnDark: isOnDark || isBold && kind.role != nil)
            context.fill(path, with: .color(color(kind.role).opacity(shade.opacity)))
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
                            .frame(maxHeight: 200) // leaves the tabs below it in view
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
