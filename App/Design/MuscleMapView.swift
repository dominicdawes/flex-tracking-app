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
            DotBody(side: side, muscles: muscles)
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
        let parts = muscles.filter { shown.contains($0.muscle) }.map { "\($0.title), \($0.role.title)" }
        return parts.isEmpty ? "No muscles" : parts.joined(separator: ". ")
    }
}

/// Only the drawing. It has no closures, so SwiftUI skips it unless the
/// muscles change. Dots of one kind share a path, which makes five fills
/// instead of about 700.
private struct DotBody: View {
    let side: BodySide
    let muscles: [MuscleUse]

    var body: some View {
        Canvas { context, size in
            let scale = size.height
            let uses = Dictionary(muscles.map { ($0.muscle, $0) }, uniquingKeysWith: { first, _ in first })
            var primary = Path(), secondary = Path(), auxiliary = Path(), unused = Path(), outline = Path()
            func add(_ dot: BodyDot, to path: inout Path, share: Double) {
                let radius = BodyMap.spacing * share * scale
                path.addEllipse(in: CGRect(
                    x: dot.x * scale - radius, y: dot.y * scale - radius, width: radius * 2, height: radius * 2
                ))
            }
            for dot in BodyMap.dots(for: side) {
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
            context.fill(outline, with: .color(Theme.muscleUnused))
            context.fill(unused, with: .color(Theme.muscleUnused))
            context.fill(auxiliary, with: .color(Theme.muscleAuxiliary))
            context.fill(secondary, with: .color(Theme.muscleSecondary))
            context.fill(primary, with: .color(Theme.musclePrimary))
        }
    }
}

/// Front and back, side by side.
struct BodyPairView: View {
    let muscles: [MuscleUse]
    var onTap: ((Muscle) -> Void)?

    var body: some View {
        HStack(spacing: 24) {
            ForEach(BodySide.allCases, id: \.self) { side in
                VStack(spacing: 8) {
                    MuscleMapView(side: side, muscles: muscles, onTap: onTap)
                        .frame(height: 280)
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
