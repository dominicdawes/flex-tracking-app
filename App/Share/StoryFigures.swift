import FlexCore
import SwiftUI

/// The front and back of a figure whose pose fits the workout, with the
/// workout's own muscles lit (C12). Strong enough to read on any photo.
struct StoryFigures: View {
    let pose: StoryPose
    let muscles: [MuscleUse]
    @Environment(\.bodySex) private var sex

    var body: some View {
        let sides = BodySide.allCases.compactMap { DotFigure.story(pose, $0, sex) }
        // A figure on all fours is wide and low, so its two sides go above each other.
        let layout = pose == .pilates ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0)) : AnyLayout(HStackLayout(alignment: .bottom, spacing: 0))
        layout {
            ForEach(sides.indices, id: \.self) { StoryFigure(figure: sides[$0], muscles: muscles) }
        }
        .padding(.horizontal, -StoryFigure.edge) // so the dots line up with the words
    }
}

private struct StoryFigure: View {
    /// Points for one body height, so a lunge is drawn no larger than the statue.
    static let bodyHeight = 204.0
    /// The empty edge inside each figure's frame.
    static let edge = 6.0

    let figure: DotFigure
    let muscles: [MuscleUse]

    var body: some View {
        Canvas { context, size in
            let scale = size.height / figure.height
            let uses = Dictionary(muscles.map { ($0.muscle, $0) }, uniquingKeysWith: { first, _ in first })
            var backing = Path(), outline = Path(), unused = Path(), auxiliary = Path(), secondary = Path(), primary = Path()
            func add(_ dot: BodyDot, to path: inout Path, share: Double) {
                let radius = figure.spacing * share * scale
                path.addEllipse(in: CGRect(x: dot.x * scale - radius, y: dot.y * scale - radius, width: radius * 2, height: radius * 2))
            }
            for dot in figure.dots + figure.gear { add(dot, to: &backing, share: 1.3) }
            for dot in figure.gear { add(dot, to: &unused, share: 0.44) }
            for dot in figure.dots {
                let use = dot.muscle.flatMap { uses[$0] }
                switch use?.covers(dot.part) == true ? use?.role : nil {
                case .primary: add(dot, to: &primary, share: 0.54)
                case .secondary: add(dot, to: &secondary, share: 0.50)
                case .auxiliary: add(dot, to: &auxiliary, share: 0.40)
                case nil: if dot.muscle == nil { add(dot, to: &outline, share: 0.38) } else { add(dot, to: &unused, share: 0.42) }
                }
            }
            // One path, so the circles never add up where they overlap.
            context.fill(backing, with: .color(.black.opacity(0.6)))
            context.fill(outline, with: .color(Theme.text.opacity(0.85)))
            context.fill(unused, with: .color(Theme.text))
            // The darkest lime would vanish on a photo, so smaller dots tell it apart.
            context.fill(auxiliary, with: .color(Theme.muscleSecondary))
            context.fill(secondary, with: .color(Theme.muscleSecondary))
            context.fill(primary, with: .color(Theme.musclePrimary))
        }
        .frame(width: figure.width * Self.bodyHeight, height: figure.height * Self.bodyHeight)
    }
}
