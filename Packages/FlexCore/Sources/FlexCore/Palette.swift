import Foundation

/// The colors in docs/DESIGN.md. Change them there and here together.
public enum Palette {
    public struct Pair: Hashable, Sendable {
        public var dark: UInt32
        public var light: UInt32
    }

    public static let background = Pair(dark: 0x0B0A0C, light: 0xF7F6F8)
    public static let backgroundEnd = Pair(dark: 0x2D2528, light: 0xECEAEE)
    public static let surface = Pair(dark: 0x1C1A1E, light: 0xFFFFFF)
    public static let surfaceEnd = Pair(dark: 0x26232A, light: 0xF7F6F8)
    public static let surfaceRaised = Pair(dark: 0x2C2A2E, light: 0xECEAEE)
    public static let surfaceSelected = Pair(dark: 0x504F52, light: 0xD9D6DC)
    public static let border = Pair(dark: 0x3B393E, light: 0xD9D6DC)

    public static let text = Pair(dark: 0xFFFFFF, light: 0x0B0A0C)
    public static let textSecondary = Pair(dark: 0xA9A7AC, light: 0x5C5A5E)

    /// Fills only. Lime is too pale to read on white.
    public static let accent = Pair(dark: 0xC5EC5D, light: 0xC5EC5D)
    public static let onAccent = Pair(dark: 0x0B0A0C, light: 0x0B0A0C)
    /// Accent text, icons, chart lines and tracker marks.
    public static let accentText = Pair(dark: 0xC5EC5D, light: 0x4B6600)

    /// Muscle map: how much an exercise uses each muscle, brightest first.
    public static let musclePrimary = Pair(dark: 0xC5EC5D, light: 0x4B6600)
    public static let muscleSecondary = Pair(dark: 0x8FB03A, light: 0x67851C)
    public static let muscleAuxiliary = Pair(dark: 0x5C7326, light: 0x87A83A)
    /// Muscles that are not used, and the body around them, such as the head and hands.
    public static let muscleUnused = Pair(dark: 0x8C8992, light: 0xA9A6AE)
    public static let muscleSkin = Pair(dark: 0xDEDBE2, light: 0x47444D)
    public static let muscleBody = Pair(dark: 0x6E6B73, light: 0xA9A6AE)
    /// Dots and bars that are off, on charts and streaks.
    public static let dotOff = Pair(dark: 0x504F52, light: 0xA9A6AE)
    /// Machines, cables and weights drawn beside the body: the fill, then its thin outline.
    public static let equipment = Pair(dark: 0xD9D6DC, light: 0xECEAEE)
    /// In dark mode, draw the fill at 14% and the outline at 42%.
    public static let equipmentEdge = Pair(dark: 0xA9A7AC, light: 0x5C5A5E)
    /// Strain map: muscles that need rest. Fresh ones use the limes above.
    public static let strainHigh = Pair(dark: 0xFF9F43, light: 0xC25700)
    public static let strainOver = Pair(dark: 0xFF4D3D, light: 0xC81E1E)

    public static let warning = Pair(dark: 0xFFB340, light: 0xFFB340)
    public static let onWarning = Pair(dark: 0x0B0A0C, light: 0x0B0A0C)
    public static let warningText = Pair(dark: 0xFFB340, light: 0x8A5300)
    public static let error = Pair(dark: 0xDF2626, light: 0xDF2626)
    public static let onError = Pair(dark: 0xFFFFFF, light: 0xFFFFFF)
    public static let errorText = Pair(dark: 0xFF7A7A, light: 0xB91C1C)
    public static let infoText = Pair(dark: 0x8AB4FF, light: 0x1F5FBF)

    /// The faces of the effort on the Watch, one for each step from RPE 1 to 10.
    public static let effort = [0x7DB0FF, 0x3CCBFF, 0x30DFCB, 0x6DE88C, 0xB4F04E, 0xFFD73F, 0xFFAF1F, 0xFF8248, 0xFF6459, 0xFF64A0].map { Pair(dark: $0, light: $0) }

    /// The ring beside the size of a plate. Decoration: the size is always written too.
    public static func plate(_ look: PlateLook) -> Pair {
        switch look {
        case .red: Pair(dark: 0xD9736B, light: 0xB5443C)
        case .blue: Pair(dark: 0x95ACC0, light: 0x4F6B84)
        case .gold: Pair(dark: 0xD4B86D, light: 0x97772A)
        case .lime: Pair(dark: 0xB4DF60, light: 0x67851C)
        case .violet: Pair(dark: 0x9BAECF, light: 0x56709E)
        case .silver: Pair(dark: 0xB8B9BD, light: 0x7C7D82)
        case .gray: Pair(dark: 0x96969B, light: 0x5C5A5E)
        }
    }

    /// The WCAG contrast ratio, from 1 to 21.
    public static func contrast(_ a: UInt32, _ b: UInt32) -> Double {
        func luminance(_ hex: UInt32) -> Double {
            func channel(_ shift: UInt32) -> Double {
                let value = Double((hex >> shift) & 0xFF) / 255
                return value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
            }
            return 0.2126 * channel(16) + 0.7152 * channel(8) + 0.0722 * channel(0)
        }
        let (high, low) = (max(luminance(a), luminance(b)), min(luminance(a), luminance(b)))
        return (high + 0.05) / (low + 0.05)
    }
}
