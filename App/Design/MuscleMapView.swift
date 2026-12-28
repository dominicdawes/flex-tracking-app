import FlexCore
import SwiftUI

/// FLEX's dot-art body. Bigger dots are primary muscles.
struct MuscleMapView: View {
    let side: BodySide
    let muscles: [MuscleUse]
    var onTap: ((Muscle) -> Void)?

    var body: some View {
        GeometryReader { geometry in
            let scale = geometry.size.height
            Canvas { context, _ in
                let roles = Dictionary(muscles.map { ($0.muscle, $0.role) }, uniquingKeysWith: { first, _ in first })
                for dot in BodyMap.dots(for: side) {
                    let role = dot.muscle.flatMap { roles[$0] }
                    let share = switch role {
                    case .primary: 0.44
                    case .secondary: 0.31
                    case nil: dot.muscle == nil ? 0.16 : 0.24
                    }
                    let radius = BodyMap.spacing * share * scale
                    let circle = Path(ellipseIn: CGRect(
                        x: dot.x * scale - radius, y: dot.y * scale - radius, width: radius * 2, height: radius * 2
                    ))
                    let color = role == nil ? Theme.surfaceSelected : Theme.accentText
                    context.fill(circle, with: .color(color.opacity(role == .secondary ? 0.65 : 1)))
                }
            }
            .contentShape(.rect)
            .gesture(
                SpatialTapGesture().onEnded { tap in
                    if let muscle = BodyMap.muscle(
                        atX: tap.location.x / scale, y: tap.location.y / scale, on: side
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
        let shown = Set(BodyMap.dots(for: side).compactMap(\.muscle))
        let parts = muscles.filter { shown.contains($0.muscle) }.map { "\($0.muscle.title), \($0.role.title)" }
        return parts.isEmpty ? "No muscles" : parts.joined(separator: ". ")
    }
}

/// Front and back, side by side.
struct BodyPairView: View {
    let muscles: [MuscleUse]
    var onTap: ((Muscle) -> Void)?

    var body: some View {
        HStack(spacing: 24) {
            ForEach(BodySide.allCases, id: \.self) { side in
                MuscleMapView(side: side, muscles: muscles, onTap: onTap)
            }
        }
        .frame(height: 280)
        .frame(maxWidth: .infinity)
    }
}
