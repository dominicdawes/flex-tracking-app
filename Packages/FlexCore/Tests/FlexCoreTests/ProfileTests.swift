import Foundation
import Testing
@testable import FlexCore

@Test func heightsReadNaturally() {
    #expect(Height(tenths: 700, unit: .inches).text == "5 ft 10 in")
    #expect(Height(tenths: 705, unit: .inches).text == "5 ft 10.5 in")
    #expect(Height(tenths: 1_780, unit: .centimeters).text == "178 cm")
}

@Test func programsKnowTheirCurrentPhase() throws {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = try #require(TimeZone(identifier: "America/New_York"))
    let start = try #require(calendar.date(from: DateComponents(year: 2027, month: 3, day: 8, hour: 18)))
    func day(_ offset: Int) throws -> Date { try #require(calendar.date(byAdding: .day, value: offset, to: start)) }
    var program = Program(name: "Hyrox", startDate: start, phases: [
        ProgramPhase(type: .base, weeks: [ProgramWeek(number: 1), ProgramWeek(number: 2)]),
        ProgramPhase(type: .peak, weeks: [ProgramWeek(number: 3)]),
    ])
    #expect(try program.stage(on: day(-1), calendar: calendar) == nil)
    #expect(try program.stage(on: day(6), calendar: calendar)?.week.number == 1)
    // The clocks change on March 14, 2027, which must not shift the week.
    #expect(try program.stage(on: day(7), calendar: calendar)?.week.number == 2)
    #expect(try program.stage(on: day(14), calendar: calendar)?.phase.type == .peak)
    #expect(try program.stage(on: day(21), calendar: calendar) == nil)
    program.startDate = nil
    #expect(program.stage(on: start, calendar: calendar) == nil)
}
