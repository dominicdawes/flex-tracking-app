import Foundation

/// How far the rest screen of the Watch has scrolled down to the effort of the set.
/// 0 is the rest, 1 is the effort. The Crown and a finger move the same number.
public struct PageScroll: Equatable, Sendable {
    /// How far one click of the Crown goes. A quarter turn is just under one click,
    /// and must be enough to get to the other page.
    public static let perClick = 0.5
    /// Less than this goes back, so a sleeve cannot open the other page.
    public static let least = 0.2

    public private(set) var place = 0.0
    /// The page it last stood still on.
    private var home = 0.0

    public init() {}

    public var isAtEnd: Bool { place == 1 }

    /// Follows the Crown.
    public mutating func turn(by clicks: Double) { move(to: place + clicks * Self.perClick) }

    /// Follows a finger.
    public mutating func move(to place: Double) { self.place = min(max(place, 0), 1) }

    /// Stands still on one of the two pages. `aim` is where a fast swipe would have ended.
    public mutating func settle(aim: Double? = nil) {
        let aim = aim ?? place
        go(toEnd: home == 0 ? aim >= Self.least : aim > 1 - Self.least)
    }

    public mutating func go(toEnd isEnd: Bool) {
        home = isEnd ? 1 : 0
        place = home
    }
}
