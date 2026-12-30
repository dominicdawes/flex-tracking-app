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
    let sticker = ShareSticker(.stats), far = sticker.changed(x: 9_000, y: 9_000), near = sticker.changed(x: -9_000, y: -9_000)
    #expect((far.x, far.y) == (336, 616) && (near.x, near.y) == (24, 24))
    // A drag divided by a size of zero, before the screen has its layout
    for bad in [Double.nan, .infinity] {
        #expect(sticker.changed(x: bad) == sticker && sticker.changed(y: bad) == sticker)
        #expect(sticker.changed(zoom: bad) == sticker && sticker.changed(turn: bad) == sticker)
    }
    #expect(sticker.changed(zoom: 0) == sticker && sticker.changed(zoom: -1) == sticker)
}

@Test func aStickerGrowsAndTurnsWithinLimits() {
    let sticker = ShareSticker(.stats)
    #expect(sticker.changed(zoom: 1.5).scale == 1.5 && sticker.changed(zoom: 99).scale == 2.5 && sticker.changed(zoom: 0.01).scale == 0.4)
    #expect(sticker.changed(turn: 30).turn == 30 && sticker.changed(turn: 170).changed(turn: 20).turn == -170)
    #expect(sticker.changed(turn: 3).turn == 0, "Almost level becomes level")
    #expect(sticker.changed(turn: 30).changed(x: 1).turn == 30)
}

@Test func theFrontStickerUnderAFingerIsPicked() {
    var board = ShareBoard([.name, .stats, .lifts, .muscles])
    #expect(board.stickers.map(\.overlay) == [.name, .stats] && board.selected == .stats)
    let sizes: [ShareOverlay: (width: Double, height: Double)] = [.name: (120, 30), .stats: (200, 150), .lifts: (200, 260)]
    #expect(board.sticker(atX: 180, y: 550, sizes: sizes) == .stats && board.sticker(atX: 180, y: 300, sizes: sizes) == nil)
    #expect(board.sticker(atX: 180, y: 84 + 28, sizes: sizes) == .name, "A thin one has room for a finger")

    board.toggle(.lifts)
    #expect(board.selected == .lifts && board.has(.lifts))
    #expect(board.sticker(atX: 180, y: 485, sizes: sizes) == .lifts)
    board.select(.stats)
    #expect(board.stickers.last?.overlay == .stats && board.sticker(atX: 180, y: 485, sizes: sizes) == .stats)

    // Turned upright, it is tall and narrow.
    board.put(board[.stats]!.changed(turn: 90))
    #expect(board.sticker(atX: 180, y: 640, sizes: sizes) == .stats && board.sticker(atX: 260, y: 550, sizes: sizes) == nil)

    for overlay in [ShareOverlay.stats, .lifts, .name] { board.toggle(overlay) }
    #expect(board.stickers.isEmpty && board.selected == nil)
    board.toggle(.name)
    #expect(board[.name] == ShareSticker(.name))
}

@Test func audioAppsAreSavedAsText() {
    #expect(AudioApp.read("overcast,spotify,winamp") == [.spotify, .overcast])
    #expect(AudioApp.read(AudioApp.text(AudioApp.usual)) == AudioApp.usual && AudioApp.read("").isEmpty)
    for app in AudioApp.allCases { #expect(URL(string: app.link)?.scheme != nil) }
}

@Test func aCardOffersOnlyLooksWithSomethingToShow() {
    let card = ShareCard(session([(.warmUp, 45, 10), (.working, 185, 8), (.working, 200, 3)], exerciseId: UUID()))
    #expect(card.looks == [.volume, .lifts, .sets, .muscles, .glance, .name])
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
