import Foundation

/// A pair of six-sided dumbbells drawn from dots (S55), one standing and one
/// lying behind it. Each turns around its own handle, so the pair stays in place.
/// The dots sit on a fixed grid, and the light on the steel moves through them.
public enum DotDumbbell {
    public struct Dot: Hashable, Sendable {
        /// From the middle, right and down. The pair is `width` wide and `height` high.
        public let x: Double, y: Double
        /// 0 is black rubber in the shade, and 1 is bright steel.
        public let light: Double
    }

    public static let width = 1.08, height = 0.8
    /// From one dot to the next.
    public static let spacing = 0.012
    /// Where the pair stands still.
    public static let rest = 0.52

    private typealias Vector = SIMD3<Double>

    // Half of a head from flat to flat, half of the whole dumbbell, where its heads begin, its handle and its bright caps.
    private static let head = 0.165, half = 0.33, inner = 0.195, handle = 0.037, cap = 0.078

    private struct Bell {
        let axis: Vector, place: Vector, spin: Double
    }

    private static let bells: [Bell] = [
        Bell(axis: Vector(0, 1, 0), place: Vector(0.33, 0, 0.25), spin: 0),
        Bell(axis: Vector(cos(0.68), 0, -sin(0.68)), place: Vector(-0.145, -0.02, 0), spin: 0.25),
    ]

    private static let sides: [Vector] = (0..<6).map { Vector(0, cos(Double($0) * .pi / 3), sin(Double($0) * .pi / 3)) }

    private static func dot(_ a: Vector, _ b: Vector) -> Double { a.x * b.x + a.y * b.y + a.z * b.z }

    /// The dots of both dumbbells after a turn, in radians. A sixth of a circle looks like no turn at all.
    public static func dots(turn: Double) -> [Dot] {
        let columns = Int(width / spacing) + 1, rows = Int(height / spacing) + 1
        var depth = [Double](repeating: -.infinity, count: columns * rows), light = [Double](repeating: 0, count: columns * rows)
        for bell in bells {
            let ray = Ray(bell, turn: turn)
            // Only the part of the grid that this dumbbell can reach.
            let reach = (half * half + head * head * 4 / 3).squareRoot()
            func range(_ middle: Double, _ size: Double, _ count: Int) -> ClosedRange<Int> {
                max(0, Int((middle - reach + size / 2) / spacing))...min(count - 1, Int((middle + reach + size / 2) / spacing) + 1)
            }
            for row in range(-bell.place.y, height, rows) {
                for column in range(bell.place.x, width, columns) {
                    let x = Double(column) * spacing - width / 2 - bell.place.x, y = height / 2 - Double(row) * spacing - bell.place.y
                    guard let hit = ray.hit(x, y), hit.depth + bell.place.z > depth[row * columns + column] else { continue }
                    depth[row * columns + column] = hit.depth + bell.place.z
                    light[row * columns + column] = hit.light
                }
            }
        }
        return depth.indices.compactMap { index in
            guard depth[index] > -.infinity else { return nil }
            return Dot(x: Double(index % columns) * spacing - width / 2, y: Double(index / columns) * spacing - height / 2, light: light[index])
        }
    }

    /// Looks at one dumbbell from the front and a little above. All of it is in
    /// the dumbbell's own space, where the handle lies along x.
    private struct Ray {
        /// One step right, up and toward the viewer.
        let right: Vector, up: Vector, view: Vector
        /// How much each side of a head faces the viewer.
        let facing: [Double]

        init(_ bell: Bell, turn: Double) {
            let axis = bell.axis, above = abs(axis.y) < 0.9 ? Vector(0, 1, 0) : Vector(0, 0, 1)
            var a = above - axis * dot(above, axis)
            a /= dot(a, a).squareRoot()
            let b = Vector(axis.y * a.z - axis.z * a.y, axis.z * a.x - axis.x * a.z, axis.x * a.y - axis.y * a.x)
            let (sinTurn, cosTurn) = (sin(turn + bell.spin), cos(turn + bell.spin)), (sinLook, cosLook) = (sin(0.593), cos(0.593))
            let y = a * cosTurn + b * sinTurn, z = b * cosTurn - a * sinTurn
            func own(_ v: Vector) -> Vector { Vector(dot(axis, v), dot(y, v), dot(z, v)) }
            right = own(Vector(1, 0, 0))
            up = own(Vector(0, cosLook, -sinLook))
            view = own(Vector(0, sinLook, cosLook))
            facing = sides.map { [view] in dot($0, view) }
        }

        /// The nearest surface at this place on the screen.
        func hit(_ x: Double, _ y: Double) -> (depth: Double, light: Double)? {
            let start = right * x + up * y
            var best = -Double.infinity, light = 0.0
            for end in [-1.0, 1.0] {
                var enter = -Double.infinity, leave = Double.infinity, face = 0
                func cut(_ distance: Double, _ speed: Double, _ index: Int) {
                    if abs(speed) < 1e-9 {
                        if distance <= 0 { leave = -.infinity }
                    } else if speed > 0 {
                        if distance / speed < leave { (leave, face) = (distance / speed, index) }
                    } else {
                        enter = max(enter, distance / speed)
                    }
                }
                for side in 0..<6 { cut(head - dot(sides[side], start), facing[side], side) }
                cut(half - end * start.x, end * view.x, 6)
                cut(end * start.x - inner, -end * view.x, 7)
                guard leave > enter, leave > best else { continue }
                best = leave
                light = headLight(start + view * leave, end: end, face: face)
            }
            // The handle, and the wider ring where it meets a head.
            let a = view.y * view.y + view.z * view.z, b = start.y * view.y + start.z * view.z
            guard a > 1e-9 else { return best > -.infinity ? (best, light) : nil }
            for (radius, from, to, base) in [(handle, 0, inner, 0.62), (cap * 0.8, inner - 0.022, inner, 0.7)] {
                let root = b * b - a * (start.y * start.y + start.z * start.z - radius * radius)
                guard root > 0 else { continue }
                let leave = (root.squareRoot() - b) / a, point = start + view * leave
                guard leave > best, abs(point.x) >= from, abs(point.x) < to else { continue }
                let facing = (point.y * view.y + point.z * view.z) / radius
                best = leave
                light = base + 0.36 * facing * facing
            }
            return best > -.infinity ? (best, light) : nil
        }

        /// Dark rubber with bright edges, and a steel cap in the middle of each end.
        private func headLight(_ point: Vector, end: Double, face: Int) -> Double {
            var most = 0.0, next = 0.0
            for side in sides {
                let part = dot(side, point) / head
                if part > most { (most, next) = (part, most) } else if part > next { next = part }
            }
            guard face > 5 else {
                let rim = min(abs(point.x * end - half), abs(point.x * end - inner)) / head
                return rim < 0.075 ? 0.62 : next > 0.91 ? 0.42 : 0.17 + 0.2 * min(1, facing[face])
            }
            let steel = cap / head
            if most < steel { return 0.95 }
            if most < steel + 0.07 { return 0.05 }
            return most > 0.9 ? 0.66 : most > 0.8 ? 0.34 : 0.16 + 0.1 * abs(view.x)
        }
    }
}
