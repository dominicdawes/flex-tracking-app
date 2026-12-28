import FlexCore
import SwiftUI

/// Front and back, about 44 points tall, for cards and rows (S28). It uses solid
/// shapes, because dots are unreadable this small.
struct TinyBodyMap: View {
    let muscles: [MuscleUse]
    var height: CGFloat = 44

    var body: some View {
        TinyBodies(muscles: muscles)
            .frame(width: height * TinyBodies.width, height: height)
            .accessibilityElement()
            .accessibilityLabel(spoken)
    }

    private var spoken: String {
        let top = muscles.filter { $0.role == .primary }.prefix(3).map(\.muscle.title)
        return top.isEmpty ? "" : "Works \(top.formatted(.list(type: .and)))"
    }
}

/// Only the drawing, so SwiftUI skips it unless the muscles change.
private struct TinyBodies: View {
    static let width = BodyMap.width * 2 + gap
    private static let gap = 0.06

    let muscles: [MuscleUse]

    var body: some View {
        Canvas { context, size in
            let roles = Dictionary(muscles.map { ($0.muscle, $0.role) }, uniquingKeysWith: { first, _ in first })
            for (index, side) in TinyShapes.sides.enumerated() {
                let place = CGAffineTransform(
                    a: size.height, b: 0, c: 0, d: size.height,
                    tx: Double(index) * (BodyMap.width + Self.gap) * size.height, ty: 0
                )
                context.fill(side.outline.applying(place), with: .color(Theme.surfaceSelected))
                for (muscle, path) in side.muscles {
                    guard let role = roles[muscle] else { continue }
                    let color = switch role {
                    case .primary: Theme.musclePrimary
                    case .secondary: Theme.muscleSecondary
                    case .auxiliary: Theme.muscleAuxiliary
                    }
                    context.fill(path.applying(place), with: .color(color))
                }
            }
        }
    }
}

/// The shapes as paths, made once, for a body one unit tall.
private enum TinyShapes {
    struct Side {
        var outline = Path()
        var muscles: [(Muscle, Path)] = []
    }

    static let sides: [Side] = BodySide.allCases.map { bodySide in
        var side = Side()
        for shape in BodyMap.shapes(for: bodySide) {
            if let muscle = shape.muscle {
                var path = Path()
                add(shape, to: &path)
                side.muscles.append((muscle, path))
            } else {
                add(shape, to: &side.outline)
            }
        }
        return side
    }

    /// Both halves turn the same way, so shapes that overlap never cut holes.
    private static func add(_ shape: BodyMap.Shape, to path: inout Path) {
        let oval = CGRect(x: -shape.radiusX, y: -shape.radiusY, width: shape.radiusX * 2, height: shape.radiusY * 2)
        for mirror in [1.0, -1.0] {
            let turn = CGAffineTransform(rotationAngle: -shape.tilt * .pi / 180 * mirror)
            let move = CGAffineTransform(translationX: BodyMap.width / 2 + shape.x * mirror, y: shape.y)
            path.addEllipse(in: oval, transform: turn.concatenating(move))
        }
    }
}
