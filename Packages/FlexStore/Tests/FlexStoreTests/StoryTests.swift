import FlexCore
import Foundation
import GRDB
import Testing
@testable import FlexStore

private let start = Date(milliseconds: 1_798_400_000_123)

private func workout(_ name: String, at date: Date) -> Session {
    var session = Session(name: name, start: date)
    session.end = date + 1_800
    return session
}

private func story(_ session: Session, _ byte: UInt8, at date: Date = start) -> StoryRecord {
    StoryRecord(id: session.id, date: date, thumbnail: Data([byte]), picture: Data([byte, byte]))
}

@Test func aSharedPictureIsKeptWithItsWorkout() throws {
    let store = try FlexStore.inMemory()
    var legs = workout("Legs", at: start)
    let arms = workout("Arms", at: start + 3_600), next = workout("Next week", at: start + 7 * 86_400)
    for session in [legs, arms, next] { try store.save(session) }
    let day = legs.localDay
    #expect(try store.save(story(legs, 1)) && store.save(story(next, 9)))
    #expect(try store.storyThumbnails(from: day - 3, through: day + 3) == [day: Data([1])], "Only the days asked for")

    // The newest of a day wins, also over a later workout.
    try store.save(story(arms, 2, at: start + 60))
    #expect(try store.storyThumbnails(from: day, through: day) == [day: Data([2])])
    try store.save(story(legs, 3, at: start + 120))
    #expect(try store.storyThumbnails(from: day, through: day) == [day: Data([3])])
    #expect(try store.story(legs.id) == story(legs, 3, at: start + 120), "A new picture replaces the old one")

    legs.notes = "Edited later"
    try store.save(legs)
    #expect(try store.story(legs.id) != nil, "Correcting the workout keeps it")
    try store.deleteSession(legs.id)
    #expect(try store.story(legs.id) == nil && store.storyThumbnails(from: day, through: day) == [day: Data([2])])
    try store.deleteStory(arms.id)
    #expect(try store.storyThumbnails(from: day, through: day).isEmpty && store.session(arms.id) != nil)
    #expect(try !store.save(story(workout("Never saved", at: start), 4)), "No workout, no picture")
}

@Test func sharedPicturesAreInTheExportAndGoWithAnErase() throws {
    let store = try FlexStore.inMemory(), legs = workout("Legs", at: start)
    #expect(try store.exportArchive().stories == nil)
    try store.save(legs)
    try store.save(story(legs, 5))
    let archive = try store.exportArchive()
    #expect(archive.stories == [story(legs, 5)])
    #expect(try store.exportArchive(withPictures: false).stories == nil)
    let phone = try FlexStore.inMemory()
    try phone.restore(Archive(data: archive.encoded()))
    #expect(try phone.exportArchive() == archive)
    try store.eraseAll()
    #expect(try store.writer.read { try Int.fetchOne($0, sql: "SELECT COUNT(*) FROM story") } == 0)
}

@Test func anExerciseKeepsItsBookmark() throws {
    let store = try FlexStore.inMemory()
    var rows = Exercise(name: "Grant Rows", bookmarkedAt: start)
    try store.save(rows)
    #expect(try store.exercise(rows.id) == rows)
    let phone = try FlexStore.inMemory()
    try phone.restore(Archive(data: store.exportArchive().encoded()))
    #expect(try phone.exercise(rows.id)?.bookmarkedAt == start)
    rows.bookmarkedAt = nil
    try store.save(rows)
    #expect(try store.exercise(rows.id)?.bookmarkedAt == nil)
}
