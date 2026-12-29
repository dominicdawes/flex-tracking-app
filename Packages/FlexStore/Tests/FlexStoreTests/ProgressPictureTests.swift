import FlexCore
import Foundation
import GRDB
import Testing
@testable import FlexStore

private let start = Date(milliseconds: 1_798_400_000_123)
private let picture = Data([9, 8, 7]), thumbnail = Data([1, 2])

@Test func picturesSaveChangeAndDelete() throws {
    let store = try FlexStore.inMemory()
    var front = ProgressEntry(date: start, kind: .physique, note: "Front", thumbnail: thumbnail)
    let run = ProgressEntry(date: start + 60, kind: .sprint, sprint: .init(distance: .yards40, time: 452))
    try store.save(front, picture: picture)
    try store.save(run)
    #expect(try store.progressEntries() == [run, front], "Newest first")
    #expect(try store.progressPicture(front.id) == picture && store.progressPicture(run.id) == nil)

    front.note = "Front, morning"
    front.date = start + 120
    try store.save(front)
    #expect(try store.progressEntries() == [front, run])
    #expect(try store.progressPicture(front.id) == picture, "A new note keeps the picture")
    front.thumbnail = Data([3])
    try store.save(front, picture: Data([4]))
    #expect(try store.progressEntries()[0] == front && store.progressPicture(front.id) == Data([4]))

    try store.deleteProgress(front.id)
    #expect(try store.progressEntries() == [run] && store.progressPicture(front.id) == nil)
    #expect(try store.writer.read { try Int.fetchOne($0, sql: "SELECT COUNT(*) FROM progress_picture") } == 0)
    #expect(throws: DatabaseError.self) { try store.save(ProgressEntry(date: start, kind: .sprint, sprint: .init(distance: .meters100, time: 0))) }
}

@Test func picturesAreInTheExportAndGoWithAnErase() throws {
    let store = try FlexStore.inMemory(), empty = try store.exportArchive()
    #expect(empty.progress == nil)
    let entry = ProgressEntry(date: start, kind: .dunk, thumbnail: thumbnail)
    try store.save(entry, picture: picture)
    let archive = try store.exportArchive()
    #expect(archive.progress == [ProgressRecord(entry: entry, picture: picture)])
    #expect(try store.exportArchive(withPictures: false).progress == nil)

    let phone = try FlexStore.inMemory()
    try phone.save(ProgressEntry(date: start, kind: .physique, thumbnail: thumbnail), picture: picture)
    try phone.restore(Archive(data: archive.encoded()))
    #expect(try phone.exportArchive() == archive && phone.progressPicture(entry.id) == picture)

    try store.eraseAll()
    #expect(try store.progressEntries().isEmpty && store.progressPicture(entry.id) == nil)
}
