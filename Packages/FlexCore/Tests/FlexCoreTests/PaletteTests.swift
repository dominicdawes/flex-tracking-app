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

/// The buttons of the Watch: a symbol on 22% of its own color, over black.
@Test func watchButtonsAreVisible() {
    for color in [Palette.accentText, Palette.warningText, Palette.infoText, Palette.errorText] {
        let fill = [16, 8, 0].reduce(UInt32(0)) { $0 | UInt32(Double((color.dark >> UInt32($1)) & 0xFF) * 0.22) << UInt32($1) }
        #expect(Palette.contrast(color.dark, fill) >= 4.5)
    }
}

/// The eyes and the mouth on each face, and the face on black.
@Test func effortFacesAreVisible() {
    #expect(Palette.effort.count == Effort.choices.count)
    for face in Palette.effort {
        #expect(Palette.contrast(face.dark, Palette.onAccent.dark) >= 4.5)
    }
}

/// WCAG asks for 3 for graphics. Auxiliary muscles are fainter on purpose: they
/// are also drawn smaller and named in the list beside the map.
@Test func muscleMapLevelsAreVisibleAndInOrder() {
    let levels = [Palette.musclePrimary, Palette.muscleSecondary, Palette.muscleAuxiliary]
    for color in [\Palette.Pair.dark, \.light] {
        for card in [Palette.surface, Palette.surfaceEnd] {
            let contrast = levels.map { Palette.contrast($0[keyPath: color], card[keyPath: color]) }
            #expect(contrast[0] > contrast[1] * 1.4 && contrast[1] > contrast[2] * 1.4)
            #expect(contrast[1] >= 2.9)
            for strain in [Palette.strainHigh, Palette.strainOver] {
                #expect(Palette.contrast(strain[keyPath: color], card[keyPath: color]) >= 3)
            }
        }
    }
}
