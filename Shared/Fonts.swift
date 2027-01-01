import SwiftUI
#if os(iOS)
import UIKit
#endif

/// The text styles in docs/DESIGN.md. All grow with Dynamic Type.
extension Font {
    /// Instrument Serif: screen titles, timers and large numbers only.
    static let flexDisplay = custom("InstrumentSerif-Regular", size: 42, relativeTo: .largeTitle)
    static let flexDisplayItalic = custom("InstrumentSerif-Italic", size: 42, relativeTo: .largeTitle)

    static let flexNumber = custom("InstrumentSerif-Regular", size: 72, relativeTo: .largeTitle)

    /// The weight of the set in progress, and its reps.
    static let flexSet = custom("InstrumentSerif-Regular", size: 60, relativeTo: .largeTitle)
    /// The number of a block: tall and thin beside its name.
    static let flexBlockNumber = custom("InstrumentSerif-Regular", size: 26, relativeTo: .title3)
    static let flexReps = custom("InstrumentSerif-Regular", size: 42, relativeTo: .largeTitle)

    /// Instrument Sans: everything else.
    static let flexTitle = custom(medium, size: 20, relativeTo: .title3)
    /// Words that lie over a dimmed page with no box behind them. On iPhone only.
    static let flexMenu = custom("InstrumentSans-SemiBold", size: 20, relativeTo: .title3)
    static let flexHeadline = custom(medium, size: 17, relativeTo: .headline)
    static let flexBody = custom(regular, size: 17, relativeTo: .body)
    static let flexSubheadline = custom(regular, size: 15, relativeTo: .subheadline)
    static let flexSubheadlineMedium = custom(medium, size: 15, relativeTo: .subheadline)
    static let flexFootnote = custom(regular, size: 13, relativeTo: .footnote)
    static let flexCaption = custom(regular, size: 12, relativeTo: .caption)
    static let flexTab = custom(medium, size: 11, relativeTo: .caption2)
    static let flexStart = custom(medium, size: 14, relativeTo: .footnote)

    private static let regular = "InstrumentSans-Regular"
    private static let medium = "InstrumentSans-Medium"
}

#if os(iOS)
/// Navigation bars are drawn by UIKit and need the font set separately.
@MainActor
func useFlexFontInNavigationBars() {
    if let font = UIFont(name: "InstrumentSans-Medium", size: 17) {
        UINavigationBar.appearance().titleTextAttributes = [.font: font]
    }
}
#endif

extension View {
    /// The font and tint for a whole screen. Sheets need it again.
    func flexStyle() -> some View {
        font(.flexBody).tint(Theme.accentText)
    }
}
