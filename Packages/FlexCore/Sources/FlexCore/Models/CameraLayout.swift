import Foundation

/// The quick zooms of a camera, as people know them: 0.5, 1, 2 and so on.
public enum CameraZoom {
    /// `lenses` are the zooms where another lens takes over, or where the picture is as
    /// sharp as from a lens. Only what lies between `least` and `most` is offered.
    public static func steps(least: Double, most: Double, lenses: [Double]) -> [Double] {
        let wanted = [least, 1, 2] + lenses
        let rounded = Set(wanted.filter { $0 >= least - 0.01 && $0 <= most + 0.01 }.map { ($0 * 10).rounded() / 10 })
        // A lens wider than 1 that is not a real other lens would be a button that does nothing.
        return Array(rounded.filter { $0 <= 0.7 || $0 >= 1 }.sorted().prefix(5))
    }

    /// "0.5" or "2". The unit follows it on the screen.
    public static func text(_ zoom: Double) -> String { zoom.formatted(.number.precision(.fractionLength(0...1))) }
}

/// Where the small picture is. It always ends flush with one side, and the controls go to the other.
public struct SmallPicturePlace: Equatable, Sendable {
    public private(set) var isLeft = true
    /// 0 at the top of its range, 1 at the bottom.
    public private(set) var height = 0.0

    public init() {}

    /// Let go at these places, each from 0 to 1 of the room there is for its middle.
    public mutating func settle(x: Double, y: Double) {
        isLeft = x < 0.5
        height = min(max(y.isFinite ? y : 0, 0), 1)
    }

    /// For VoiceOver, which cannot drag.
    public mutating func changeSide() { isLeft.toggle() }
}
