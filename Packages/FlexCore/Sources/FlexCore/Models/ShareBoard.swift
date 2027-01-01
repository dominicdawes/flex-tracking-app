import Foundation

/// A drawn gym sticker (S13): what it is, and the style it is drawn in.
public struct StickerArt: Hashable, Sendable {
    public enum Style: String, CaseIterable, Sendable {
        case pixel, glass, ore, dots

        public var title: String {
            switch self {
            case .pixel: "Pixel"
            case .glass: "Glass"
            case .ore: "Metal"
            case .dots: "Dots"
            }
        }

        /// What there is in this style, in the order of the row.
        public var all: [StickerArt] {
            let weights = ["dumbbell", "kettlebell", "plate", "ankle-weight"]
            let gear = ["gym-bag", "stopwatch", "jump-rope", "punching-bag", "water-bottle", "supplement-tub", "energy-drink", "hand-gripper", "body-scale", "phone", "calendar"]
            let names = switch self {
            case .pixel: ["kettlebell"] + gear
            case .glass, .ore: weights + gear
            case .dots: weights + ["hex-dumbbell", "tilted-kettlebell"] + gear // the last thirteen are Dominic's mesh art
            }
            return names.map { StickerArt(name: $0, style: self) }
        }
    }

    /// As in the file names, such as "ankle-weight".
    public let name: String
    public let style: Style

    /// The name of its picture in the app.
    public var image: String { "sticker-\(style.rawValue)-\(name)" }

    public var title: String { "\(style == .dots ? "Dotted" : style.title) \(name.replacing("-", with: " "))" }
}

/// What a sticker shows: something from the workout, or a drawing.
public enum StickerKind: Hashable, Sendable {
    case overlay(ShareOverlay), art(StickerArt)

    /// Dots alone, with the photo between them.
    public var isDots: Bool { if case .art(let art) = self { art.style == .dots } else { false } }

    public var title: String {
        switch self {
        case .overlay(let overlay): overlay.title
        case .art(let art): art.title
        }
    }
}

/// One thing on a shared picture: where it is, how large, and how far it is turned.
/// Places are in points of a picture of `ShareBoard.width` by `ShareBoard.height`.
public struct ShareSticker: Equatable, Identifiable, Sendable {
    public let kind: StickerKind
    public private(set) var x: Double
    public private(set) var y: Double
    public private(set) var scale: Double
    /// Degrees, clockwise, from -180 to 180.
    public private(set) var turn: Double
    public var id: StickerKind { kind }

    public static let scales = 0.4...2.5
    /// The middle stays this far inside the edge, so a finger can always reach it.
    static let margin = 24.0
    /// Above the look, which keeps the bottom. Each new one goes to the next place.
    static let places = [(180.0, 200.0), (92.0, 120.0), (268.0, 310.0), (92.0, 310.0), (268.0, 120.0)]
    /// Words are wide, so they start in the middle.
    static let rows = [200.0, 330.0, 265.0]

    public init(_ kind: StickerKind, place: Int = 0) {
        self.kind = kind
        let place = max(0, place)
        (x, y) = switch kind {
        case .overlay: (ShareBoard.width / 2, Self.rows[place % Self.rows.count])
        case .art: Self.places[place % Self.places.count]
        }
        scale = switch kind {
        case .overlay(.muscles): 0.6
        case .overlay: 0.8
        case .art: 1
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
    public private(set) var selected: StickerKind?

    public init() { stickers = [] }

    public func has(_ kind: StickerKind) -> Bool { stickers.contains { $0.kind == kind } }

    public subscript(_ kind: StickerKind) -> ShareSticker? { stickers.first { $0.kind == kind } }

    /// Adds it in front, or takes it away.
    public mutating func toggle(_ kind: StickerKind) {
        if has(kind) {
            stickers.removeAll { $0.kind == kind }
            if selected == kind { selected = stickers.last?.kind }
        } else {
            stickers.append(ShareSticker(kind, place: stickers.count))
            selected = kind
        }
    }

    public mutating func select(_ kind: StickerKind) {
        guard let place = stickers.firstIndex(where: { $0.kind == kind }) else { return }
        stickers.append(stickers.remove(at: place))
        selected = kind
    }

    public mutating func put(_ sticker: ShareSticker) {
        guard let place = stickers.firstIndex(where: { $0.id == sticker.id }) else { return }
        stickers[place] = sticker
    }

    /// The front one under a finger. Sizes are before scaling.
    public func sticker(atX x: Double, y: Double, sizes: [StickerKind: (width: Double, height: Double)]) -> StickerKind? {
        stickers.last { sticker in
            guard let size = sizes[sticker.kind] else { return false }
            return sticker.holds(x: x, y: y, width: size.width, height: size.height)
        }?.kind
    }
}
