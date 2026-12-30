import FlexCore
import SwiftUI

/// Front and back, about 44 points tall, for cards and rows (S28). It has fewer,
/// larger dots than the large map, so they stay clear this small.
struct TinyBodyMap: View {
    let muscles: [MuscleUse]
    var height: CGFloat = 44
    @Environment(\.bodySex) private var sex

    var body: some View {
        TinyBodies(muscles: muscles, sex: sex, density: height < 80 ? .lowest : .low)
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
    let sex: Sex
    let density: BodyMap.Density

    var body: some View {
        Canvas { context, size in
            let uses = Dictionary(muscles.map { ($0.muscle, $0) }, uniquingKeysWith: { first, _ in first })
            var lit: [MuscleRole: Path] = [:], unused = Path(), outline = Path()
            for (index, side) in BodySide.allCases.enumerated() {
                let left = Double(index) * (BodyMap.width + Self.gap)
                for dot in BodyMap.dots(for: side, sex, density) {
                    // Dots touch almost, because the smallest ones would vanish at this size.
                    let use = dot.muscle.flatMap { uses[$0] }, role = use?.covers(dot.part) == true ? use?.role : nil
                    let share = switch role {
                    case .primary: 0.46
                    case .secondary: 0.42
                    case .auxiliary: 0.38
                    case nil: dot.muscle == nil ? 0.28 : 0.34
                    }
                    let radius = density.spacing * share * size.height
                    let place = CGRect(x: (left + dot.x) * size.height - radius, y: dot.y * size.height - radius, width: radius * 2, height: radius * 2)
                    if let role { lit[role, default: Path()].addEllipse(in: place) } else if dot.muscle == nil { outline.addEllipse(in: place) } else { unused.addEllipse(in: place) }
                }
            }
            context.fill(outline, with: .color(Theme.muscleBody))
            context.fill(unused, with: .color(Theme.muscleUnused))
            for (role, color) in [(MuscleRole.auxiliary, Theme.muscleAuxiliary), (.secondary, Theme.muscleSecondary), (.primary, Theme.musclePrimary)] {
                if let path = lit[role] { context.fill(path, with: .color(color)) }
            }
        }
    }
}
