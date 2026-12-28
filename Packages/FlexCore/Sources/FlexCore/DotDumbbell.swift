import Foundation

/// A turning dumbbell drawn from dots (S55), in FLEX's own shape: a round
/// handle between two six-sided heads.
public enum DotDumbbell {
    public struct Dot: Hashable, Sendable {
        /// From the middle, right and down. The dumbbell is about 1 wide.
        public var x: Double, y: Double
        /// 0 is far away and turned aside, and 1 is close and facing the viewer.
        public var light: Double
    }

    private struct Vector: Sendable {
        var x: Double, y: Double, z: Double

        static func * (v: Vector, k: Double) -> Vector { Vector(x: v.x * k, y: v.y * k, z: v.z * k) }
        static func + (a: Vector, b: Vector) -> Vector { Vector(x: a.x + b.x, y: a.y + b.y, z: a.z + b.z) }
        func dot(_ v: Vector) -> Double { x * v.x + y * v.y + z * v.z }
    }

    private struct Point: Sendable { var place: Vector, normal: Vector }

    private static let spacing = 0.026
    private static let headRadius = 0.2, handleRadius = 0.045
    private static let headStart = 0.2, headEnd = 0.46

    /// The six flat sides of a head, as directions away from the handle.
    private static let sides: [Vector] = (0..<6).map { side in
        let angle = Double(side) * .pi / 3
        return Vector(x: 0, y: cos(angle), z: sin(angle))
    }

    private static let points: [Point] = {
        var points: [Point] = []
        func steps(_ from: Double, _ to: Double) -> [Double] {
            let count = max(1, Int(((to - from) / spacing).rounded()))
            return (0...count).map { from + (to - from) * Double($0) / Double(count) }
        }
        for along in steps(-headStart + spacing, headStart - spacing) {
            for turn in 0..<11 {
                let angle = Double(turn) * 2 * .pi / 11
                let out = Vector(x: 0, y: cos(angle), z: sin(angle))
                points.append(Point(place: out * handleRadius + Vector(x: along, y: 0, z: 0), normal: out))
            }
        }
        let half = headRadius / 3.0.squareRoot() // half the length of one side
        for end in [-1.0, 1.0] {
            for side in sides {
                let across = Vector(x: 0, y: -side.z, z: side.y)
                for along in steps(headStart, headEnd) {
                    for place in steps(-half, half - spacing) {
                        points.append(Point(place: side * headRadius + across * place + Vector(x: along * end, y: 0, z: 0), normal: side))
                    }
                }
            }
            for (x, normal) in [(headStart, -end), (headEnd, end)] {
                for y in steps(-headRadius, headRadius) {
                    for z in steps(-headRadius, headRadius) {
                        let place = Vector(x: x * end, y: y, z: z)
                        guard sides.allSatisfy({ $0.dot(place) < headRadius - spacing / 2 }) else { continue }
                        points.append(Point(place: place, normal: Vector(x: normal, y: 0, z: 0)))
                    }
                }
            }
        }
        return points
    }()

    /// The dots that face the viewer, after a turn around the upright axis, in radians.
    public static func dots(turn: Double) -> [Dot] {
        let (sinTurn, cosTurn) = (sin(turn), cos(turn)), tilt = 0.42, lean = -0.3
        func turned(_ v: Vector) -> Vector {
            // Lean the handle, turn it, then look at it from a little above.
            let a = Vector(x: v.x * cos(lean) - v.y * sin(lean), y: v.x * sin(lean) + v.y * cos(lean), z: v.z)
            let b = Vector(x: a.x * cosTurn + a.z * sinTurn, y: a.y, z: a.z * cosTurn - a.x * sinTurn)
            return Vector(x: b.x, y: b.y * cos(tilt) - b.z * sin(tilt), z: b.y * sin(tilt) + b.z * cos(tilt))
        }
        // Turning is linear, so the direction to the viewer in the dumbbell's own space is one row of it.
        let view = Vector(x: turned(Vector(x: 1, y: 0, z: 0)).z, y: turned(Vector(x: 0, y: 1, z: 0)).z, z: turned(Vector(x: 0, y: 0, z: 1)).z)
        return points.compactMap { point in
            let facing = point.normal.dot(view)
            guard facing > 0.05, !isHidden(point.place, toward: view) else { return nil }
            let place = turned(point.place)
            let depth = (place.z + 0.5) // about 0 to 1
            let size = 1 + place.z * 0.25
            return Dot(x: place.x * size, y: -place.y * size, light: min(1, max(0, 0.7 * depth + 0.35 * facing - 0.1)))
        }
    }

    /// Whether a head or the handle stands between a point and the viewer.
    private static func isHidden(_ point: Vector, toward view: Vector) -> Bool {
        // The handle is a tube along x, so look for where the line enters it.
        let a = view.y * view.y + view.z * view.z, b = point.y * view.y + point.z * view.z
        let c = point.y * point.y + point.z * point.z - handleRadius * handleRadius, root = b * b - a * c
        if a > 1e-9, root > 0 {
            let exit = (root.squareRoot() - b) / a
            if exit > 0.01, abs(point.x + view.x * exit) < headStart { return true }
        }
        return [-1.0, 1.0].contains { end in
            // The part of the line that is inside every face of the head.
            var enter = 0.001, leave = Double.infinity
            func cut(_ normal: Vector, _ limit: Double) {
                let distance = limit - normal.dot(point), speed = normal.dot(view)
                if abs(speed) < 1e-9 { if distance <= 0 { leave = -1 } } else if speed > 0 { leave = min(leave, distance / speed) } else { enter = max(enter, distance / speed) }
            }
            for side in sides { cut(side, headRadius) }
            cut(Vector(x: end, y: 0, z: 0), headEnd)
            cut(Vector(x: -end, y: 0, z: 0), -headStart)
            return leave - enter > 0.004
        }
    }
}
