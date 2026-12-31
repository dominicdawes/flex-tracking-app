import FlexCore
import SwiftUI

extension Effort {
    /// One color for each of the eight steps, from calm blue to a spent pink.
    static func faceColor(_ rpe: Double) -> Color { Theme.effort[step(rpe)] }
}

/// How the last set felt. A grey face waits for an answer.
struct EffortFace: View {
    let rpe: Double?
    let size: CGFloat

    private enum Eyes { case smiling, open, tired, squeezed, closed }
    private enum Mouth { case grin, curve(Double), teeth, wail }

    private struct Look {
        var eyes = Eyes.open
        var mouth = Mouth.curve(0)
        /// How wide the mouth is, as a part of the face.
        var width = 0.34
        /// Turns the brows. Above 0 they press down, below 0 they lift in the middle. 0 has none.
        var brow = 0.0
        var drops = 0
        var isFlushed = false
    }

    private var look: Look {
        guard let rpe else { return Look(width: 0.26) }
        return switch Effort.step(rpe) {
        case 0: Look(eyes: .smiling, mouth: .grin, width: 0.4)
        case 1: Look(mouth: .curve(0.9), width: 0.4)
        case 2: Look(mouth: .curve(0.5))
        case 3: Look(mouth: .teeth, brow: 9)
        case 4: Look(eyes: .closed, mouth: .teeth, width: 0.44, brow: 20)
        case 5: Look(eyes: .tired, mouth: .curve(-0.45), width: 0.26, brow: -18, drops: 1)
        case 6: Look(eyes: .squeezed, mouth: .wail, width: 0.32, drops: 1, isFlushed: true)
        default: Look(eyes: .squeezed, mouth: .wail, width: 0.36, drops: 2, isFlushed: true)
        }
    }

    var body: some View {
        let look = look, color = rpe.map(Effort.faceColor) ?? Theme.textSecondary
        ZStack {
            Circle().fill(RadialGradient(
                colors: [color.mix(with: Theme.text, by: 0.28), color], center: UnitPoint(x: 0.35, y: 0.25), startRadius: 0, endRadius: size * 0.8
            ))
            if look.isFlushed { cheek.offset(x: -size * 0.27, y: size * 0.12); cheek.offset(x: size * 0.27, y: size * 0.12) }
            HStack(spacing: size * 0.22) {
                eye(look.eyes, isLeft: true)
                eye(look.eyes, isLeft: false)
            }
            .offset(y: -size * 0.08)
            if look.brow != 0 {
                HStack(spacing: size * 0.2) {
                    brow.rotationEffect(.degrees(look.brow))
                    brow.rotationEffect(.degrees(-look.brow))
                }
                .offset(y: -size * 0.23)
            }
            mouth(look.mouth).frame(width: size * look.width, height: size * 0.2).offset(y: size * 0.2)
            if look.drops > 0 { drop.offset(x: size * 0.36, y: -size * 0.2) }
            if look.drops > 1 { drop.offset(x: -size * 0.38, y: -size * 0.12) }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true) // the scale says it
    }

    private var ink: Color { Theme.onAccent.opacity(0.85) }
    private var line: CGFloat { size * 0.055 }
    private var round: StrokeStyle { StrokeStyle(lineWidth: line, lineCap: .round, lineJoin: .round) }
    private var brow: some View { Capsule().fill(ink).frame(width: size * 0.17, height: line) }
    private var drop: some View { Image(systemName: "drop.fill").font(.system(size: size * 0.15)).foregroundStyle(Theme.infoText.mix(with: Theme.text, by: 0.55)) }
    private var cheek: some View {
        Circle().fill(RadialGradient(colors: [Theme.error.opacity(0.45), .clear], center: .center, startRadius: 0, endRadius: size * 0.14))
            .frame(width: size * 0.28, height: size * 0.28)
    }

    @ViewBuilder
    private func eye(_ eyes: Eyes, isLeft: Bool) -> some View {
        switch eyes {
        case .smiling: Arc(bend: -1.6).stroke(ink, style: round).frame(width: size * 0.15, height: size * 0.09)
        case .open: Capsule().fill(ink).frame(width: size * 0.085, height: size * 0.14)
        case .tired: Capsule().fill(ink).frame(width: size * 0.15, height: line)
        case .closed: Arc(bend: 1.6).stroke(ink, style: round).frame(width: size * 0.14, height: size * 0.03)
        case .squeezed: Squeezed(isLeft: isLeft).stroke(ink, style: round).frame(width: size * 0.15, height: size * 0.135)
        }
    }

    @ViewBuilder
    private func mouth(_ mouth: Mouth) -> some View {
        switch mouth {
        case .grin: Smile(mood: 1, open: 0.5).fill(ink)
        case .curve(let mood): Smile(mood: mood).stroke(ink, style: round)
        case .wail: Smile(mood: -0.9, open: 0.7).fill(ink)
        case .teeth: Teeth(ink: ink, line: line).frame(height: size * 0.135)
        }
    }

    /// A line that bends up (below 0) or down.
    private struct Arc: Shape {
        let bend: CGFloat

        func path(in box: CGRect) -> Path {
            var path = Path()
            let y = bend < 0 ? box.maxY : box.minY
            path.move(to: CGPoint(x: box.minX, y: y))
            path.addQuadCurve(to: CGPoint(x: box.maxX, y: y), control: CGPoint(x: box.midX, y: y + bend * box.height))
            return path
        }
    }

    /// ">" on the left and "<" on the right.
    private struct Squeezed: Shape {
        let isLeft: Bool

        func path(in box: CGRect) -> Path {
            let outer = isLeft ? box.minX : box.maxX, inner = isLeft ? box.maxX : box.minX
            var path = Path()
            path.move(to: CGPoint(x: outer, y: box.minY))
            path.addLine(to: CGPoint(x: inner, y: box.midY))
            path.addLine(to: CGPoint(x: outer, y: box.maxY))
            return path
        }
    }

    /// 1 smiles, -1 frowns. An open one is a filled shape.
    private struct Smile: Shape {
        let mood: CGFloat
        var open: CGFloat = 0

        func path(in box: CGRect) -> Path {
            var path = Path()
            let y = box.midY - mood * box.height * 0.28, bend = y + mood * box.height * 1.1
            path.move(to: CGPoint(x: box.minX, y: y))
            path.addQuadCurve(to: CGPoint(x: box.maxX, y: y), control: CGPoint(x: box.midX, y: bend))
            if open > 0 {
                path.addQuadCurve(to: CGPoint(x: box.minX, y: y), control: CGPoint(x: box.midX, y: bend + (mood < 0 ? 1 : -1) * box.height * open))
                path.closeSubpath()
            }
            return path
        }
    }

    private struct Teeth: View {
        let ink: Color
        let line: CGFloat

        var body: some View {
            GeometryReader { box in
                let size = box.size, corner = size.height * 0.42
                ZStack {
                    RoundedRectangle(cornerRadius: corner).fill(Theme.text)
                    Path { path in
                        for tooth in 1..<4 {
                            path.move(to: CGPoint(x: size.width * CGFloat(tooth) / 4, y: 0))
                            path.addLine(to: CGPoint(x: size.width * CGFloat(tooth) / 4, y: size.height))
                        }
                        path.move(to: CGPoint(x: 0, y: size.height / 2))
                        path.addLine(to: CGPoint(x: size.width, y: size.height / 2))
                    }
                    .stroke(ink, lineWidth: line * 0.4)
                    RoundedRectangle(cornerRadius: corner).stroke(ink, lineWidth: line * 0.8)
                }
            }
        }
    }
}
