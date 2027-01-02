import FlexCore
import SwiftUI
#if os(iOS)
import UIKit
#endif

/// The colors in docs/DESIGN.md. Each follows light and dark mode. The Watch is always dark.
enum Theme {
    static let background = color(Palette.background)
    static let backgroundEnd = color(Palette.backgroundEnd)
    static let surface = color(Palette.surface)
    static let surfaceEnd = color(Palette.surfaceEnd)
    static let surfaceRaised = color(Palette.surfaceRaised)
    static let surfaceSelected = color(Palette.surfaceSelected)
    static let border = color(Palette.border)
    static let text = color(Palette.text)
    static let textSecondary = color(Palette.textSecondary)
    static let accent = color(Palette.accent)
    static let onAccent = color(Palette.onAccent)
    static let accentText = color(Palette.accentText)
    static let musclePrimary = color(Palette.musclePrimary)
    static let muscleSecondary = color(Palette.muscleSecondary)
    static let muscleAuxiliary = color(Palette.muscleAuxiliary)
    static let strainHigh = color(Palette.strainHigh)
    static let strainOver = color(Palette.strainOver)
    static let muscleUnused = color(Palette.muscleUnused)
    static let muscleSkin = color(Palette.muscleSkin)
    static let muscleBody = color(Palette.muscleBody)
    static let dotOff = color(Palette.dotOff)
    static let infoText = color(Palette.infoText)
    static let warningText = color(Palette.warningText)
    static let error = color(Palette.error)
    static let errorText = color(Palette.errorText)
    static let effort = Palette.effort.map(color)

    static func plate(_ look: PlateLook) -> Color { color(Palette.plate(look)) }

    private static func color(_ pair: Palette.Pair) -> Color {
        #if os(iOS)
        Color(uiColor: UIColor { traits in
            let hex = traits.userInterfaceStyle == .dark ? pair.dark : pair.light
            return UIColor(
                red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
                blue: CGFloat(hex & 0xFF) / 255, alpha: 1
            )
        })
        #else
        Color(
            red: Double((pair.dark >> 16) & 0xFF) / 255, green: Double((pair.dark >> 8) & 0xFF) / 255, blue: Double(pair.dark & 0xFF) / 255
        )
        #endif
    }
}

enum Appearance: String, CaseIterable {
    case system, light, dark

    var title: String { rawValue.capitalized }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
}
