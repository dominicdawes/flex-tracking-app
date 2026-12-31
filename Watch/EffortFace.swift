import FlexCore
import SwiftUI

extension Effort {
    /// One color for each of the ten steps, from calm blue to a spent pink.
    static func faceColor(_ rpe: Double) -> Color { Theme.effort[step(rpe)] }
}

/// How the last set felt. Some faces look left, some right, some straight ahead, and each
/// effort always has the same one. A grey face waits for an answer.
struct EffortFace: View {
    let rpe: Double?
    let size: CGFloat

    /// A breath and the drops may reach over the edge of the circle.
    private static let room = 1.2

    var body: some View {
        let color = rpe.map(Effort.faceColor) ?? Theme.textSecondary, step = rpe.map(Effort.step)
        Circle()
            .fill(LinearGradient(colors: [color.mix(with: Theme.text, by: 0.2), color], startPoint: .top, endPoint: .bottom))
            .frame(width: size, height: size)
            .overlay {
                Canvas { context, box in
                    context.translateBy(x: box.width / 2, y: box.height / 2)
                    context.scaleBy(x: size / 100, y: size / 100)
                    FacePen(context: context).draw(step)
                }
                .frame(width: size * Self.room, height: size * Self.room)
            }
            .accessibilityHidden(true) // the scale says it
    }
}

/// Draws on a face that is 100 wide, with 0, 0 in its middle.
private struct FacePen {
    let context: GraphicsContext
    private let ink = GraphicsContext.Shading.color(Theme.onAccent)
    private let white = GraphicsContext.Shading.color(Theme.text)

    init(context: GraphicsContext) { self.context = context }

    func draw(_ step: Int?) {
        switch step {
        case nil:
            eye(-12, -4); eye(12, -4)
            line((-9, 17), (9, 17))
        case 0: // could sleep
            curve((-24, -5), (-9, -5), by: (-16.5, 7)); curve((9, -5), (24, -5), by: (16.5, 7))
            curve((-8, 14), (8, 14), by: (0, 23))
            cheek(-28, 8); cheek(28, 8)
        case 1: // looks left, happy
            curve((-41, -2), (-28, -4), by: (-36, -17)); curve((-18, -6), (-2, -8), by: (-11, -22))
            curve((-32, 10), (-12, 7), by: (-20, 27))
            cheek(2, 5)
            sparks(4, -27)
        case 2: // looks right, at ease
            eye(7, -3); eye(28, -7)
            curve((8, 14), (27, 10), by: (20, 28))
            cheek(-4, 9); cheek(37, 4)
        case 3: // looks left, warmed up
            eye(-29, -6); eye(-7, -3)
            curve((-27, 13), (-9, 16), by: (-19, 25))
            cheek(5, 9)
            sparks(9, -27)
        case 4: // sure of itself
            line((-22, -10), (-9, -6)); line((7, -10), (19, -16))
            eye(-13, 4); eye(13, 0)
            curve((-11, 19), (11, 14), by: (4, 32))
            cheek(-26, 13); cheek(26, 9)
            sparks(25, -27)
        case 5: // determined
            line((-21, -11), (-7, -7)); line((10, -7), (24, -12))
            eye(-12, 4); eye(16, 3)
            wave(from: (-8, 23), to: (13, 17))
            cheek(-26, 13); cheek(29, 11)
            drop(25, -27)
        case 6: // looks left, blows out
            curve((-34, -8), (-21, -10), by: (-26, 6)); curve((-12, -12), (3, -15), by: (-3, 4))
            context.stroke(oval(-17, 16, 8, 11), with: ink, lineWidth: 4)
            cheek(5, 6)
            breath(-39, 26, from: (-23, 20))
        case 7: // worn out
            curve((-22, -8), (-7, -14), by: (-13, -10)); curve((9, -14), (24, -8), by: (15, -10))
            curve((-23, 1), (-7, 1), by: (-15, 13)); curve((9, 1), (25, 1), by: (17, 13))
            context.fill(oval(1, 21, 17, 15), with: ink)
            cheek(-28, 12); cheek(30, 12)
            drop(25, -28)
        case 8: // looks right, at the limit
            line((-6, -10), (10, -4), (-5, 3)); line((33, -14), (21, -7), (34, -2))
            wave(from: (3, 20), to: (24, 13))
            drop(-28, -21); drop(-14, -32, 0.8)
            sparks(28, -25)
            breath(42, 27, from: (25, 20))
        default: // looks left, nothing left
            line((-41, -8), (-27, -3), (-39, 4)); line((-1, -12), (-14, -5), (-1, 1))
            var tilted = context
            tilted.translateBy(x: -21, y: 19)
            tilted.rotate(by: .degrees(-8))
            tilted.fill(Path(roundedRect: CGRect(x: -11.5, y: -8, width: 23, height: 16), cornerRadius: 7.5), with: ink)
            cheek(6, 9)
            drop(23, -27); drop(8, -34, 0.8); drop(15, -13, 0.64)
        }
    }

    private typealias Spot = (x: Double, y: Double)

    private func point(_ spot: Spot) -> CGPoint { CGPoint(x: spot.x, y: spot.y) }

    private func oval(_ x: Double, _ y: Double, _ width: Double, _ height: Double) -> Path {
        Path(ellipseIn: CGRect(x: x - width / 2, y: y - height / 2, width: width, height: height))
    }

    private func stroke(_ path: Path, width: Double = 4.6) {
        context.stroke(path, with: ink, style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
    }

    private func eye(_ x: Double, _ y: Double) { context.fill(oval(x, y, 8.5, 12.5), with: ink) }

    private func line(_ spots: Spot...) { stroke(Path { $0.addLines(spots.map(point)) }) }

    private func curve(_ start: Spot, _ end: Spot, by bend: Spot) {
        // Rounder than one control point makes it.
        let (x, y) = (bend.x - (start.x + end.x) / 2, bend.y - (start.y + end.y) / 2), (wide, high) = (end.x - start.x, end.y - start.y)
        stroke(Path {
            $0.move(to: point(start))
            $0.addCurve(
                to: point(end), control1: CGPoint(x: start.x + x * 0.68 + wide * 0.08, y: start.y + y * 0.68 + high * 0.08),
                control2: CGPoint(x: end.x + x * 0.68 - wide * 0.08, y: end.y + y * 0.68 - high * 0.08)
            )
        })
    }

    /// A mouth pressed together.
    private func wave(from start: Spot, to end: Spot) {
        let width = end.x - start.x
        stroke(Path {
            $0.move(to: point(start))
            $0.addCurve(
                to: point(end), control1: CGPoint(x: start.x + width * 0.35, y: start.y - 13), control2: CGPoint(x: start.x + width * 0.6, y: end.y + 9)
            )
        })
    }

    private func cheek(_ x: Double, _ y: Double) {
        let path = Path {
            for side in [-2.2, 2.2] {
                $0.move(to: CGPoint(x: x + side + 1.2, y: y - 2.2))
                $0.addLine(to: CGPoint(x: x + side - 1.2, y: y + 2.2))
            }
        }
        context.stroke(path, with: .color(Theme.error.opacity(0.75)), style: StrokeStyle(lineWidth: 2, lineCap: .round))
    }

    private func sparks(_ x: Double, _ y: Double) {
        for (from, to) in [((-8.0, -8.0), (-6.5, -1.5)), ((2.5, -6.5), (-0.5, 0)), ((10, 1), (4, 4))] {
            stroke(Path { $0.move(to: CGPoint(x: x + from.0, y: y + from.1)); $0.addLine(to: CGPoint(x: x + to.0, y: y + to.1)) }, width: 3.2)
        }
    }

    /// One open line, thinner than the rest: down from the tip, around, and not all the way back.
    /// Each further drop on a face is a fifth smaller, so that they do not take it over.
    private func drop(_ x: Double, _ y: Double, _ size: Double = 1) {
        let path = Path {
            $0.move(to: CGPoint(x: 0.5, y: -9))
            $0.addCurve(to: CGPoint(x: 0, y: 7), control1: CGPoint(x: -5, y: -2), control2: CGPoint(x: -10, y: 7))
            $0.addCurve(to: CGPoint(x: 3.8, y: -3), control1: CGPoint(x: 7, y: 7), control2: CGPoint(x: 7.5, y: 2))
        }
        stroke(path.applying(CGAffineTransform(translationX: x, y: y).scaledBy(x: 0.85 * size, y: 0.85 * size)), width: 2) // about 1.7 points on the largest Watch
    }

    /// A small cloud that comes out of the mouth.
    private func breath(_ x: Double, _ y: Double, from mouth: Spot) {
        let side = mouth.x > x ? 1.0 : -1.0
        var parts: [Path] = []
        for puff in [(-5.0, 1.0, 11.0), (0, -4, 11), (1, 4, 11), (5, 0, 9)] {
            parts.append(oval(x + puff.0 * side, y + puff.1, puff.2, puff.2))
        }
        parts.append(Path {
            $0.addLines([CGPoint(x: x + 5 * side, y: y - 4), point(mouth), CGPoint(x: x + 7 * side, y: y + 3)])
            $0.closeSubpath()
        })
        // Every outline first, so that only the outer one stays.
        for part in parts { context.stroke(part, with: ink, style: StrokeStyle(lineWidth: 2.4, lineJoin: .round)) }
        for part in parts { context.fill(part, with: white) }
    }
}
