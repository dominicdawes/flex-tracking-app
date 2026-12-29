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

@Test func theOverlayStaysInsideThePicture() {
    #expect(ShareSpot().moved(x: 9, y: 9) == ShareSpot(x: 0.8, y: 0.86))
    #expect(ShareSpot().moved(x: -9, y: -9) == ShareSpot(x: 0.2, y: 0.2))
    // A drag divided by a size of zero, before the screen has its layout
    #expect(ShareSpot().moved(x: .nan, y: .nan) == ShareSpot())
}

@Test func audioAppsAreSavedAsText() {
    #expect(AudioApp.read("overcast,spotify,winamp") == [.spotify, .overcast])
    #expect(AudioApp.read(AudioApp.text(AudioApp.usual)) == AudioApp.usual && AudioApp.read("").isEmpty)
    for app in AudioApp.allCases { #expect(URL(string: app.link)?.scheme != nil) }
}
