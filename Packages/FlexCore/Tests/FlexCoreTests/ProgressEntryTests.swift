import Foundation
import Testing
@testable import FlexCore

@Test func readsSprintTimes() {
    typealias Sprint = ProgressEntry.Sprint
    #expect(["4.52", "4,5", " 11 ", "1:02.3", "0:09.80", "75.25"].map(Sprint.time) == [452, 450, 1_100, 6_230, 980, 7_525])
    for bad in ["", ".", "4.", ".5", "0", "0.00", "4.523", "abc", "-4", "1:75", "1:2:3", "10:00", ":30", "700", "٤"] {
        #expect(Sprint.time(from: bad) == nil, "\(bad)")
    }
    #expect([452, 1_005, 6_230, 6_980].map { Sprint(distance: .yards40, time: $0).timeText } == ["4.52 s", "10.05 s", "1:02.30", "1:09.80"])
    for time in [1, 452, 5_999, 6_000, 59_999] {
        let text = Sprint(distance: .meters400, time: time).timeText.replacingOccurrences(of: " s", with: "")
        #expect(Sprint.time(from: text) == time, "What FLEX shows can be typed back")
    }
    #expect(ProgressEntry.Distance.yards40.title == "40 yd" && ProgressEntry.Distance.meters100.title == "100 m")
}

@Test func theFastestTimeAtEachDistanceIsMarked() {
    func run(_ distance: ProgressEntry.Distance, _ time: Int, day: Double) -> ProgressEntry {
        ProgressEntry(date: Date(timeIntervalSince1970: day * 86_400), kind: .sprint, sprint: .init(distance: distance, time: time))
    }
    let runs = [run(.yards40, 470, day: 1), run(.yards40, 452, day: 9), run(.yards40, 452, day: 5), run(.meters100, 1_100, day: 2)]
    #expect(ProgressEntry.fastest(in: runs) == [runs[2].id, runs[3].id])
    #expect(ProgressEntry.fastest(in: [ProgressEntry(date: .now, kind: .dunk)]).isEmpty)
}

@Test func saysHowFarApartTwoPicturesAre() {
    let day = Date(timeIntervalSince1970: 1_780_000_000)
    let texts = [0, 1, 13, 14, 85].map { ProgressEntry.timeApart(day, day - Double($0) * 86_400, timeZone: .gmt) }
    #expect(texts == ["Same day", "1 day apart", "13 days apart", "2 weeks apart", "12 weeks apart"])
}

@Test func readsWhenAPhotoWasTaken() {
    #expect(ProgressEntry.dateTaken("2026:06:08 20:13:05", timeZone: .gmt) == Date(timeIntervalSince1970: 1_780_949_585))
    for bad in ["", "0000:00:00 00:00:00", "    :  :     :  :  ", "2026-06-08"] { #expect(ProgressEntry.dateTaken(bad, timeZone: .gmt) == nil) }
}
