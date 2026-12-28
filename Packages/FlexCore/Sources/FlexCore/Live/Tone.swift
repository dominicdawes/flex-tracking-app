import Foundation

/// FLEX's own timer sounds, worked out in code, so there is no audio file to license.
public enum Tone: CaseIterable, Sendable {
    /// Before a change.
    case beep
    /// At a change. It rings like a small bell.
    case ding

    static let rate = 44_100

    var seconds: Double { self == .beep ? 0.14 : 1.1 }

    /// The sound at one moment, from -1 to 1.
    private func level(at time: Double) -> Double {
        func wave(_ hertz: Double) -> Double { sin(2 * .pi * hertz * time) }
        // A few milliseconds up and down, because a sudden edge clicks.
        let edge = min(1, time / 0.004, (seconds - time) / 0.02)
        switch self {
        case .beep:
            return 0.7 * edge * wave(1_000)
        case .ding:
            // Higher parts of a bell are quieter and fade sooner.
            let bell = wave(1_318.5) * exp(-4 * time) + 0.45 * wave(2_637) * exp(-6 * time) + 0.2 * wave(3_955.5) * exp(-10 * time)
            return 0.5 * edge * bell
        }
    }

    /// A 16-bit mono WAV file.
    public func wav() -> Data {
        let count = Int(seconds * Double(Self.rate))
        var file = Data(capacity: 44 + count * 2)
        func add<T: FixedWidthInteger>(_ number: T) { withUnsafeBytes(of: number.littleEndian) { file.append(contentsOf: $0) } }
        file.append(contentsOf: "RIFF".utf8)
        add(UInt32(36 + count * 2))
        file.append(contentsOf: "WAVEfmt ".utf8)
        add(UInt32(16)) // the length of this part
        add(UInt16(1)) // plain samples
        add(UInt16(1)) // mono
        add(UInt32(Self.rate))
        add(UInt32(Self.rate * 2)) // bytes a second
        add(UInt16(2)) // bytes a sample
        add(UInt16(16)) // bits a sample
        file.append(contentsOf: "data".utf8)
        add(UInt32(count * 2))
        for place in 0..<count {
            let level = level(at: Double(place) / Double(Self.rate))
            add(Int16(max(-1, min(1, level)) * Double(Int16.max)))
        }
        return file
    }
}
