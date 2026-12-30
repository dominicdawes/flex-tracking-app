import Foundation

/// Turns clicks of the Digital Crown, or the way a finger moved, into steps of a
/// number. Slow turns count one by one. Fast ones count more, up to eight times,
/// so 45 lb to 225 lb is one quick turn.
public struct TurnSpeed: Sendable {
    /// Clicks a second that still count one by one.
    static let slow = 10.0
    static let most = 8.0
    /// Points a finger moves for one click.
    public static let pointsPerClick = 10.0

    private var last: TimeInterval?
    private var rate = 0.0
    private var isUp = true

    public init() {}

    /// `clicks` since the last call. The result has the same sign, and is never zero for a click.
    public mutating func steps(_ clicks: Int, at now: TimeInterval) -> Int {
        guard clicks != 0 else { return 0 }
        defer { (last, isUp) = (now, clicks > 0) }
        // A pause or a change of direction means that the user is aiming.
        guard let last, now - last < 0.25, now >= last, isUp == (clicks > 0) else {
            rate = 0
            return clicks
        }
        let current = Double(abs(clicks)) / max(now - last, 1.0 / 60)
        // Part of the old speed stays, so that one uneven report does not make a jump.
        rate = rate * 0.6 + current * 0.4
        let times = min(max(1, rate / Self.slow), Self.most)
        return Int((Double(clicks) * times).rounded(.toNearestOrAwayFromZero))
    }
}
