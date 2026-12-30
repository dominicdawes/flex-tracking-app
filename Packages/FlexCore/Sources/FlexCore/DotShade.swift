/// How large and how strong a dot is on iPhone. Dots stay close to one size, and
/// mostly their brightness follows light and shadow, so the eye sees skin instead of a pattern (S58).
/// `scripts/build-dot-art.py` has the same numbers for the exercise pictures.
public struct DotShade: Equatable, Sendable {
    /// Half the dot's width, as a share of the distance between dots.
    public let radius: Double
    public let opacity: Double

    /// - Parameters:
    ///   - light: 0 in the deepest shadow, 1 in full light.
    ///   - isLit: Whether the dot is on a muscle in use. Those never fade as far as plain skin.
    ///   - isOnDark: On a light page the dots are dark, so the strong ones are the shadow, as in a newspaper.
    public init(light: Double, isLit: Bool, isOnDark: Bool) {
        let share = isOnDark ? light : 1 - light
        radius = isLit ? 0.30 + 0.18 * share : 0.24 + 0.22 * share
        opacity = isLit ? 0.40 + 0.60 * share : 0.24 + 0.68 * share
    }
}
