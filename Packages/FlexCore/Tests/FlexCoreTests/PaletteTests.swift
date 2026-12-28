import Testing
@testable import FlexCore

@Test func contrastMatchesKnownValues() {
    #expect(Palette.contrast(0xFFFFFF, 0x000000) == 21)
    #expect(Palette.contrast(0x777777, 0x777777) == 1)
}

/// WCAG AA asks for 4.5 for normal text.
@Test func textIsReadableOnEveryBackground() {
    let backgrounds = [
        Palette.background, Palette.backgroundEnd, Palette.surface, Palette.surfaceEnd, Palette.surfaceRaised,
    ]
    let texts = [
        Palette.text, Palette.textSecondary, Palette.accentText,
        Palette.warningText, Palette.errorText, Palette.infoText,
    ]
    for background in backgrounds {
        for text in texts {
            #expect(Palette.contrast(text.dark, background.dark) >= 4.5, "\(text) on \(background), dark")
            #expect(Palette.contrast(text.light, background.light) >= 4.5, "\(text) on \(background), light")
        }
    }
    for (fill, text) in [
        (Palette.accent, Palette.onAccent), (Palette.warning, Palette.onWarning), (Palette.error, Palette.onError),
        (Palette.surfaceSelected, Palette.text),
    ] {
        #expect(Palette.contrast(text.dark, fill.dark) >= 4.5)
        #expect(Palette.contrast(text.light, fill.light) >= 4.5)
    }
}
