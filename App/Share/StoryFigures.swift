import FlexCore
import SwiftUI

/// The front and back of a figure whose pose fits the workout, with the
/// workout's own muscles lit (C12). A light veil of dots: the photo stays visible through it.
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
    static let bodyHeight = 180.0
    /// The empty edge inside each figure's frame.
    static let edge = 6.0

    let figure: DotFigure
    let muscles: [MuscleUse]

    var body: some View {
        Canvas { context, size in
            DotPaths(figure, muscles: muscles, scale: size.height / figure.height, isOnDark: true)
                .fill(context) { role in
                    switch role {
                    case .primary: Theme.musclePrimary
                    case .secondary: Theme.muscleSecondary
                    case .auxiliary: Theme.muscleSecondary.opacity(0.8) // the darkest lime would vanish on a photo
                    case nil: Theme.text.opacity(0.75)
                    }
                }
        }
        .frame(width: figure.width * Self.bodyHeight, height: figure.height * Self.bodyHeight)
    }
}
