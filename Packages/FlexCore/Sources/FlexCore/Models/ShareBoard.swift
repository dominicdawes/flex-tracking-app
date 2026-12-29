import Foundation

/// One thing on a shared picture: where it is, how large, and how far it is turned.
/// Places are in points of a picture of `ShareBoard.width` by `ShareBoard.height`.
public struct ShareSticker: Equatable, Identifiable, Sendable {
    public let overlay: ShareOverlay
    public private(set) var x: Double
    public private(set) var y: Double
    public private(set) var scale: Double
    /// Degrees, clockwise, from -180 to 180.
    public private(set) var turn: Double
    public var id: ShareOverlay { overlay }

    public static let scales = 0.4...2.5
    /// The middle stays this far inside the edge, so a finger can always reach it.
    static let margin = 24.0

    /// Name, muscles, lifts and stats fit above each other. A record takes the
    /// place of the muscles, and a split comes with only a name.
    public init(_ overlay: ShareOverlay) {
        self.overlay = overlay
        x = ShareBoard.width / 2
        (y, scale) = switch overlay {
        case .name: (84, 1)
        case .muscles: (200, 0.6)
        case .record: (200, 0.8)
        case .split: (360, 1)
        case .lifts: (385, 0.8)
        case .stats: (545, 1)
        }
        turn = 0
    }

    /// A drag, a pinch and a twist together. Anything that is not a number
    /// changes nothing, because iOS closes an app that draws at such a place.
    public func changed(x dx: Double = 0, y dy: Double = 0, zoom: Double = 1, turn degrees: Double = 0) -> ShareSticker {
        guard dx.isFinite, dy.isFinite, zoom.isFinite, zoom > 0, degrees.isFinite else { return self }
        var copy = self
        copy.x = min(max(x + dx, Self.margin), ShareBoard.width - Self.margin)
        copy.y = min(max(y + dy, Self.margin), ShareBoard.height - Self.margin)
        copy.scale = min(max(scale * zoom, Self.scales.lowerBound), Self.scales.upperBound)
        copy.turn = (turn + degrees).remainder(dividingBy: 360)
        // Level is easy to hit by hand, and hard to miss by eye.
        if degrees != 0, abs(copy.turn) < 4 { copy.turn = 0 }
        return copy
    }

    /// Whether a touch lands on it, given its size before scaling. Small ones get room for a finger.
    func holds(x touchX: Double, y touchY: Double, width: Double, height: Double) -> Bool {
        let angle = -turn * .pi / 180, dx = touchX - x, dy = touchY - y
        let across = dx * cos(angle) - dy * sin(angle), down = dx * sin(angle) + dy * cos(angle)
        return abs(across) <= max(width * scale / 2, 30) && abs(down) <= max(height * scale / 2, 30)
    }
}

/// Everything on a shared picture (S13), the front one last.
public struct ShareBoard: Equatable, Sendable {
    public static let width = 360.0
    public static let height = 640.0

    public private(set) var stickers: [ShareSticker]
    /// The one that a pinch, a twist and VoiceOver change.
    public private(set) var selected: ShareOverlay?

    /// Starts with the name and the first thing there is to show.
    public init(_ overlays: [ShareOverlay]) {
        stickers = ([.name].filter(overlays.contains) + overlays.filter { $0 != .name }.prefix(1)).map { ShareSticker($0) }
        selected = stickers.last?.overlay
    }

    public func has(_ overlay: ShareOverlay) -> Bool { stickers.contains { $0.overlay == overlay } }

    public subscript(_ overlay: ShareOverlay) -> ShareSticker? { stickers.first { $0.overlay == overlay } }

    /// Adds it in front, or takes it away.
    public mutating func toggle(_ overlay: ShareOverlay) {
        if has(overlay) {
            stickers.removeAll { $0.overlay == overlay }
            if selected == overlay { selected = stickers.last?.overlay }
        } else {
            stickers.append(ShareSticker(overlay))
            selected = overlay
        }
    }

    public mutating func select(_ overlay: ShareOverlay) {
        guard let place = stickers.firstIndex(where: { $0.overlay == overlay }) else { return }
        stickers.append(stickers.remove(at: place))
        selected = overlay
    }

    public mutating func put(_ sticker: ShareSticker) {
        guard let place = stickers.firstIndex(where: { $0.id == sticker.id }) else { return }
        stickers[place] = sticker
    }

    /// The front one under a finger. Sizes are before scaling.
    public func sticker(atX x: Double, y: Double, sizes: [ShareOverlay: (width: Double, height: Double)]) -> ShareOverlay? {
        stickers.last { sticker in
            guard let size = sizes[sticker.overlay] else { return false }
            return sticker.holds(x: x, y: y, width: size.width, height: size.height)
        }?.overlay
    }
}
