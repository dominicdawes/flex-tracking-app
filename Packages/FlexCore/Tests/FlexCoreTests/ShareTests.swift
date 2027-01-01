import Foundation
import Testing
@testable import FlexCore

private func session(_ sets: [(SetType, Int, Int)], exerciseId: UUID, notes: String = "") -> Session {
    let start = Date(timeIntervalSince1970: 1_798_000_000)
    let logs = sets.enumerated().map { index, set in
        SetLog(
            type: set.0, load: Load(Weight(hundredths: set.1 * 100, unit: .lb)),
            reps: set.2, completedAt: start + Double(index * 60)
        )
    }
    let exercise = SessionExercise(exerciseId: exerciseId, name: "Bench", muscles: [MuscleUse(.chest, .primary)], sets: logs)
    var session = Session(name: "Push day", start: start, blocks: [SessionBlock(type: .straight, exercises: [exercise])])
    session.end = start + 2_700
    session.notes = notes
    return session
}

@Test func aShareCardShowsTheBestSetWithoutWarmUps() throws {
    let id = UUID()
    let card = ShareCard(session([(.warmUp, 300, 1), (.working, 185, 8), (.working, 200, 3)], exerciseId: id, notes: "secret"))
    #expect(card.lifts.map(\.text) == ["185 lb × 8 reps"] && card.exercises == 1 && card.sets == 3)
    #expect(card.records.isEmpty && !card.overlays.contains(.record), "The first time is not a record")
    #expect(card.volume(in: .lb) == 185 * 8 + 600)
    #expect(card.caption(in: .lb) == "Push day\n45 min · 3 sets · 2,080 lb" && !card.caption(in: .lb).contains("secret"))
}

@Test func aRecordBeatsEveryEarlierWorkout() {
    let id = UUID(), today = session([(.working, 185, 8)], exerciseId: id)
    let max = Weight(hundredths: 18_500, unit: .lb).kilograms * (1 + 8.0 / 30)
    #expect(ShareCard(today, before: [id: max - 1]).records.count == 1)
    #expect(ShareCard(today, before: [id: max]).records.isEmpty, "The same again is not a record")
    #expect(ShareCard(today, before: [id: max - 1]).caption(in: .lb).hasSuffix("New best: Bench, 185 lb × 8 reps"))
}

@Test func aStickerStaysInsideThePicture() {
    let sticker = ShareSticker(.overlay(.stats)), far = sticker.changed(x: 9_000, y: 9_000), near = sticker.changed(x: -9_000, y: -9_000)
    #expect((far.x, far.y) == (336, 616) && (near.x, near.y) == (24, 24))
    // A drag divided by a size of zero, before the screen has its layout
    for bad in [Double.nan, .infinity] {
        #expect(sticker.changed(x: bad) == sticker && sticker.changed(y: bad) == sticker)
        #expect(sticker.changed(zoom: bad) == sticker && sticker.changed(turn: bad) == sticker)
    }
    #expect(sticker.changed(zoom: 0) == sticker && sticker.changed(zoom: -1) == sticker)
}

@Test func aStickerGrowsAndTurnsWithinLimits() {
    let sticker = ShareSticker(.art(StickerArt(name: "plate", style: .glass)))
    #expect(sticker.changed(zoom: 1.5).scale == 1.5 && sticker.changed(zoom: 99).scale == 2.5 && sticker.changed(zoom: 0.01).scale == 0.4)
    #expect(sticker.changed(turn: 30).turn == 30 && sticker.changed(turn: 170).changed(turn: 20).turn == -170)
    #expect(sticker.changed(turn: 3).turn == 0, "Almost level becomes level")
    #expect(sticker.changed(turn: 30).changed(x: 1).turn == 30)
}

@Test func theFrontStickerUnderAFingerIsPicked() {
    let plate = StickerKind.art(StickerArt(name: "plate", style: .glass)), stats = StickerKind.overlay(.stats), lifts = StickerKind.overlay(.lifts)
    let sizes: [StickerKind: (width: Double, height: Double)] = [plate: (150, 150), stats: (200, 150), lifts: (120, 20)]
    var board = ShareBoard()
    #expect(board.stickers.isEmpty && board.selected == nil)
    board.toggle(plate)
    #expect(board.selected == plate && board.sticker(atX: 180, y: 200, sizes: sizes) == plate && board.sticker(atX: 180, y: 300, sizes: sizes) == nil)

    board.toggle(stats)
    #expect(board[stats]?.y != board[plate]?.y && board[stats]?.x == 180, "A new one does not hide the last one, and words start in the middle")
    board.put(board[stats]!.changed(y: -130))
    #expect(board.sticker(atX: 180, y: 200, sizes: sizes) == stats)
    board.select(plate)
    #expect(board.stickers.last?.kind == plate && board.sticker(atX: 180, y: 200, sizes: sizes) == plate)

    board.toggle(lifts)
    let at = board[lifts]!
    #expect(board.sticker(atX: at.x, y: at.y + 28, sizes: sizes) == lifts, "A thin one has room for a finger")
    // Turned upright, it is tall and narrow.
    board.put(at.changed(turn: 90))
    #expect(board.sticker(atX: at.x, y: at.y + 45, sizes: sizes) == lifts && board.sticker(atX: at.x + 45, y: at.y, sizes: sizes) != lifts)

    for kind in [plate, stats, lifts] { board.toggle(kind) }
    #expect(board.stickers.isEmpty && board.selected == nil)
}

@Test func everyDrawnStickerHasANameAndAPicture() throws {
    let all = StickerArt.Style.allCases.flatMap(\.all)
    #expect(all.count == 59 && Set(all.map(\.image)).count == 59 && Set(all.map(\.title)).count == 59)
    #expect(StickerArt.Style.allCases.map(\.all.count) == [12, 15, 15, 17])
    #expect(all.contains { $0.title == "Metal ankle weight" && $0.image == "sticker-ore-ankle-weight" })
    // A name without a picture would show as nothing.
    let assets = URL(filePath: #filePath).appending(path: "../../../../../assets/Stickers.xcassets").standardized
    try #require(FileManager.default.fileExists(atPath: assets.path), "The tests run from the repository")
    for art in all {
        for file in [art.image, art.image + "-small"] {
            #expect(FileManager.default.fileExists(atPath: assets.appending(path: "\(file).imageset/Contents.json").path), "\(file)")
        }
    }
}

@Test func stickersDoNotRepeatTheLook() {
    let card = ShareCard(session([(.working, 185, 8)], exerciseId: UUID()))
    #expect(card.stickers(on: .volume) == [.stats, .lifts, .muscles])
    #expect(card.stickers(on: .lifts) == [.stats, .muscles] && card.stickers(on: .glance) == [.lifts, .muscles])
}

@Test func audioAppsAreSavedAsText() {
    #expect(AudioApp.read("overcast,spotify,winamp") == [.spotify, .overcast])
    #expect(AudioApp.read(AudioApp.text(AudioApp.usual)) == AudioApp.usual && AudioApp.read("").isEmpty)
    for app in AudioApp.allCases { #expect(URL(string: app.link)?.scheme != nil) }
}

@Test func aCardOffersOnlyLooksWithSomethingToShow() {
    let card = ShareCard(session([(.warmUp, 45, 10), (.working, 185, 8), (.working, 200, 3)], exerciseId: UUID()))
    #expect(card.looks == [.volume, .lifts, .sets, .muscles, .glance, .name, .plain])
    #expect(card.setDots == (1, 2))
    #expect(card.spoken(.volume, in: .lb) == "Volume: 2,080 lb" && card.spoken(.sets, in: .lb) == "Sets: 3 sets")
    let split = ShareCard(Routine(name: "PPL"), workouts: [:], muscles: [], weekdays: [], firstWeekday: 1)
    #expect(!split.looks.contains(.glance) && !split.looks.contains(.volume))
}

@Test func aStoryShowsWhereTheWorkoutWas() {
    let end = Date(timeIntervalSince1970: 1_800_000_000), soon = end + 600, later = end + 3 * 86_400
    let gym = Gym(name: "Planet Fitness"), here = PlaceFix(latitude: 14.7222, longitude: -17.4950, accuracy: 20)
    var session = Session(name: "Legs", start: end - 3_600, gymId: gym.id, gymName: gym.name)
    session.end = end
    var card = ShareCard(session)
    #expect(!card.looks.contains(.place), "Nobody's place shows by itself")

    // Without a saved place, the phone's own one counts only soon after.
    let place = card.whereabouts(places: GymPlaces(), fix: here, at: soon)
    #expect(place?.name == "Planet Fitness" && place?.coordinates == "14.72° N, 17.50° W")
    #expect(card.whereabouts(places: GymPlaces(), fix: here, at: later) == nil, "Days later the phone may be at home")
    #expect(card.whereabouts(places: GymPlaces(), fix: nil, at: soon) == nil)
    #expect(card.whereabouts(places: GymPlaces(), fix: PlaceFix(latitude: 1, longitude: 1, accuracy: 5_000), at: soon) == nil)

    // A saved gym is right at any time, wherever the phone is.
    var places = GymPlaces()
    places.save(gym.id, at: PlaceFix(latitude: -33.8, longitude: 151.054, accuracy: 10))
    #expect(card.whereabouts(places: places, fix: here, at: later)?.coordinates == "33.80° S, 151.05° E")

    card.place = place
    #expect(card.looks.contains(.place) && card.spoken(.place, in: .lb) == "Location: Planet Fitness, 14.72° N, 17.50° W")
}
