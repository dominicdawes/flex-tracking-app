import Foundation

public enum CameraSide: String, CaseIterable, Sendable {
    case front, back

    public var other: CameraSide { self == .front ? .back : .front }
}

/// What the camera for stories is set to (C12). It knows nothing of the camera itself.
public struct CameraSetup: Equatable, Sendable {
    public enum Mode: String, CaseIterable, Identifiable, Sendable {
        case front, back, both

        public var id: Self { self }
        public var title: String { rawValue.capitalized }
    }

    /// Only what this iPhone can do.
    public let modes: [Mode]
    public private(set) var mode: Mode
    /// The large picture.
    public private(set) var main: CameraSide
    public var usesFlash = false
    /// Seconds before the picture is taken.
    public private(set) var delay = 0

    public static let delays = [0, 3, 10]

    /// Nil without any camera. Both cameras at once needs an iPhone that supports it.
    public init?(sides: Set<CameraSide>, supportsBoth: Bool) {
        var modes = [Mode]()
        if sides.contains(.front) { modes.append(.front) }
        if sides.contains(.back) { modes.append(.back) }
        guard let last = modes.last else { return nil }
        if supportsBoth, modes.count == 2 { modes.append(.both) }
        self.modes = modes
        mode = supportsBoth && modes.count == 3 ? .both : last
        main = last == .front ? .front : .back
    }

    /// The small picture inside the large one.
    public var small: CameraSide? { mode == .both ? main.other : nil }

    /// The cameras that must run. Swapping two pictures does not change this.
    public var sides: Set<CameraSide> { Set([main, small].compactMap(\.self)) }

    public mutating func choose(_ mode: Mode) {
        guard modes.contains(mode) else { return }
        self.mode = mode
        switch mode {
        case .front: main = .front
        case .back: main = .back
        case .both: break // the camera that was on stays large
        }
    }

    public var canTurn: Bool { modes.contains(.front) && modes.contains(.back) }

    /// The other camera, or with both, the small picture becomes the large one.
    public mutating func turn() {
        guard canTurn else { return }
        main = main.other
        if mode != .both { mode = main == .front ? .front : .back }
    }

    /// Off, 3 and 10 seconds, then off again.
    public mutating func nextDelay() {
        let place = Self.delays.firstIndex(of: delay) ?? 0
        delay = Self.delays[(place + 1) % Self.delays.count]
    }
}
