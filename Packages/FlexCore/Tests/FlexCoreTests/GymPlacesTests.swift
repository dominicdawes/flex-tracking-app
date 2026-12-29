import Foundation
import Testing
@testable import FlexCore

private let home = UUID(), college = UUID()
private func fix(_ latitude: Double, _ longitude: Double = -73.98, accuracy: Double = 20) -> PlaceFix {
    PlaceFix(latitude: latitude, longitude: longitude, accuracy: accuracy)
}

/// 0.001 degrees north is about 111 meters.
private var places: GymPlaces {
    var places = GymPlaces()
    places.save(home, at: fix(40.750))
    places.save(college, at: fix(40.752))
    return places
}

@Test func distancesAreInMeters() {
    let place = places.places[0]
    #expect(abs(place.meters(to: fix(40.760)) - 1_112) < 2)
    #expect(abs(place.meters(to: fix(40.750, -73.97)) - 842) < 3)
    #expect(place.meters(to: fix(40.750)) == 0)
}

@Test func theNearestGymWins() {
    let all: Set = [home, college]
    #expect(places.gym(at: fix(40.7508), among: all, before: nil) == home)
    #expect(places.gym(at: fix(40.7514), among: all, before: home) == college, "The user walked into the other one")
    #expect(places.gym(at: fix(40.770), among: all, before: home) == nil, "The user left")
    #expect(places.gym(at: fix(40.752), among: [], before: nil) == nil, "A removed gym is never picked")
}

@Test func aRoughFixChangesNothing() {
    #expect(places.gym(at: fix(40.770, accuracy: 3_000), among: [home], before: home) == home)
    #expect(places.gym(at: fix(40.750, accuracy: -1), among: [home], before: nil) == nil)
    var rough = places
    let saved = rough.save(home, at: fix(41, accuracy: 3_000))
    #expect(!saved && rough == places, "The old place stays")
}

@Test func savingAgainMovesTheGym() {
    var moved = places
    moved.save(home, at: fix(41))
    #expect(moved.places.count == 2 && moved.gym(at: fix(41), among: [home], before: nil) == home)
    moved.remove(home)
    #expect(!moved.has(home) && moved.has(college))
}

@Test func remindsOnceADayAndNeverAfterTraining() {
    let today = LocalDay(number: 20_000)
    #expect(StartReminder.isDue(today: today, last: nil, hasTrainedToday: false, isTraining: false))
    #expect(StartReminder.isDue(today: today, last: today - 1, hasTrainedToday: false, isTraining: false))
    #expect(!StartReminder.isDue(today: today, last: today, hasTrainedToday: false, isTraining: false))
    #expect(!StartReminder.isDue(today: today, last: nil, hasTrainedToday: true, isTraining: false))
    #expect(!StartReminder.isDue(today: today, last: nil, hasTrainedToday: false, isTraining: true))
}
