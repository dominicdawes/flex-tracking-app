import FlexCore
import SwiftUI

/// One end of the bar with its plates (S25). A plate slides on from the end and off again.
/// Every plate is a picture of Dominic's 3D model, seen without perspective, so moving it is exact.
struct BarbellView: View {
    /// One plate, in a place of `spots` that it keeps while it moves.
    private struct Item: Identifiable {
        let id = UUID()
        let spot: Int
        let size: Int
        var look: PlateLook
    }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let plates: [Int]
    let unit: WeightUnit
    /// The whole bar, which decides whether the plates are thin.
    let total: Weight
    @State private var items: [Item] = []
    /// What is on the bar, without the plates that are sliding off.
    @State private var on: [Item] = []
    @State private var spots = Spots()
    @State private var isThin = false
    @State private var isShown = false
    @State private var move: Task<Void, Never>?

    var body: some View {
        BarbellDrawing(
            plates: items.map { .init(spot: $0.spot, look: $0.look, number: Weight(hundredths: $0.size, unit: unit).text) },
            unit: unit, isThin: isThin, spots: spots
        )
        .onChange(of: plates, initial: true) { load() }
        .onChange(of: total) { load() }
        .onDisappear { move?.cancel() }
        .accessibilityHidden(true) // the words beside it say the same
    }

    private func load() {
        let stack = PlateStack(plates, unit: unit, total: total)
        move?.cancel()
        // The plates nearest to the lifter stay. What is outside of a change slides off first.
        let kept = zip(on, stack.plates).prefix { $0.size == $1.size }.count
        let leaving = Array(on[kept...])
        var used = Set(items.map(\.spot))
        let coming = stack.plates[kept...].map { plate in
            let spot = (0..<Spots.count).first { !used.contains($0) } ?? 0
            used.insert(spot)
            return Item(spot: spot, size: plate.size, look: plate.look)
        }
        on = Array(on[..<kept]) + coming
        items += coming
        isThin = stack.isThin
        let goals = Dictionary(zip(on, stack.plates).map { ($0.spot, $1.place) }, uniquingKeysWith: { $1 })
        guard isShown, !reduceMotion else {
            isShown = true
            items = on
            for (spot, place) in goals { spots.values[spot] = place }
            return
        }
        for item in coming { spots.values[item.spot] = Spots.off }
        let staying = on[..<kept].map(\.spot), gone = Set(leaving.map(\.id))
        move = Task { @MainActor in
            await Task.yield() // the new plates are drawn off the bar first
            withAnimation(.easeIn(duration: 0.22)) {
                for item in leaving { spots.values[item.spot] = Spots.off }
            } completion: {
                items.removeAll { gone.contains($0.id) }
            }
            withAnimation(.snappy(duration: 0.3)) { for spot in staying { spots.values[spot] = goals[spot] ?? 0 } }
            if !leaving.isEmpty, !coming.isEmpty { try? await Task.sleep(for: .milliseconds(230)) }
            for item in coming {
                // Interrupted by the next tap: it goes straight to its place.
                withAnimation(.smooth(duration: 0.42)) { spots.values[item.spot] = goals[item.spot] ?? 0 }
                if !Task.isCancelled { try? await Task.sleep(for: .milliseconds(70)) }
            }
        }
    }
}

/// Where up to 48 plates are along the bar, as one value that SwiftUI can animate.
private struct Spots: VectorArithmetic {
    static let count = 48
    /// Past the end of the bar, where a plate cannot be seen.
    static let off = 4.3
    static var zero: Self { Self(values: Array(repeating: 0, count: count)) }

    var values = Array(repeating: off, count: count)

    static func + (a: Self, b: Self) -> Self { Self(values: zip(a.values, b.values).map(+)) }
    static func - (a: Self, b: Self) -> Self { Self(values: zip(a.values, b.values).map(-)) }
    mutating func scale(by factor: Double) { for i in values.indices { values[i] *= factor } }
    var magnitudeSquared: Double { values.reduce(0) { $0 + $1 * $1 } }
}

private struct BarbellDrawing: View, @MainActor Animatable {
    struct Plate {
        let spot: Int
        let look: PlateLook
        let number: String
    }

    let plates: [Plate]
    let unit: WeightUnit
    let isThin: Bool
    var spots: Spots

    var animatableData: Spots {
        get { spots }
        set { spots = newValue }
    }

    var body: some View {
        Canvas { context, size in
            // The camera of the model: where one unit along the bar, across it and up end on the screen.
            let scale = size.height / 3.2
            let origin = CGPoint(x: size.width * 0.38, y: size.height * 0.42)
            func point(_ along: Double, _ across: Double, _ up: Double) -> CGPoint {
                CGPoint(x: origin.x + scale * (0.8381 * along + 0.5455 * across), y: origin.y + scale * (0.2451 * along - 0.3765 * across - 0.8934 * up))
            }
            func box(_ width: Double, _ height: Double, at middle: CGPoint) -> CGRect {
                CGRect(x: middle.x - width * scale / 2, y: middle.y - height * scale / 2, width: width * scale, height: height * scale)
            }
            let bar = context.resolve(Image("barbell-bar")), barBox = box(7.6, 3.05, at: origin)
            context.draw(bar, in: barBox)
            for plate in plates.sorted(by: { spots.values[$0.spot] < spots.values[$1.spot] }) {
                let place = spots.values[plate.spot], width = plate.look.width(isThin: isThin), radius = plate.look.radius
                var layer = context
                layer.opacity = min(max((Spots.off - place) / 0.7, 0), 1)
                layer.draw(Image("barbell-\(isThin ? "thin" : "plate")-\(plate.look.rawValue)"), in: box(2.9, 2.9, at: point(place, 0, 0)))

                // The numbers lie on the face of the plate.
                var face = layer
                let front = point(place + width * (isThin ? 0.62 : 0.94), 0, 0)
                face.concatenate(CGAffineTransform(a: 0.5455 * scale, b: -0.3765 * scale, c: 0, d: 0.8934 * scale, tx: front.x, ty: front.y))
                let isSmall = radius < 0.7, ink = Color.white.opacity(0.82)
                func word(_ text: String, _ size: Double) -> Text {
                    Text(text).font(.custom("InstrumentSans-SemiBold", fixedSize: size * 100)).foregroundStyle(ink)
                }
                face.scaleBy(x: 0.01, y: 0.01) // letters are made large and drawn small
                face.draw(word(plate.number, radius * (isSmall ? 0.22 : 0.28)), at: CGPoint(x: 0, y: -radius * (isSmall ? 0.73 : 0.62) * 100))
                if !isSmall { face.draw(word(unit.rawValue.uppercased(), radius * 0.13), at: CGPoint(x: 0, y: radius * 0.62 * 100)) }

                // The bar comes out of the hole again, in front of this plate.
                let end = place + width + 0.02
                guard end < 2.6 else { continue }
                var ahead = context
                ahead.clip(to: Path { path in
                    // The half of the bar that the camera sees, from this plate to past the end.
                    let angles = stride(from: -1.0, through: 1.0, by: 0.1).map { 2.601 + $0 * .pi / 2 }
                    let edge = angles.map { (0.195 * cos($0), 0.195 * sin($0)) }
                    path.addLines(edge.map { point(end, $0.0, $0.1) } + edge.reversed().map { point(end + 3, $0.0 * 1.2, $0.1 * 1.2) })
                    path.closeSubpath()
                })
                ahead.draw(bar, in: barBox)
            }
        }
    }
}
