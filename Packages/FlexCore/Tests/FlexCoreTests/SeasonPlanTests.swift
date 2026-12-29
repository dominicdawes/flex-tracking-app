import Foundation
import Testing
@testable import FlexCore

private let calendar: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = .gmt
    return calendar
}()

/// Saturday, April 17, 2027.
private let event = calendar.date(from: DateComponents(year: 2027, month: 4, day: 17, hour: 12))!

@Test func phasesAreFilledFromTheEventBackward() {
    func text(_ weeks: Int) -> String { SeasonPlan.phases(weeks: weeks).map { String($0.phase.rawValue.first ?? "-") }.joined() }
    #expect(text(4) == "bbpt" && SeasonPlan.phases(weeks: 4)[0].phase == .build, "A short plan has no base")
    #expect(SeasonPlan.phases(weeks: 12).map(\.phase) == [.base, .base, .base, .base, .recovery, .build, .build, .build, .build, .peak, .peak, .taper])
    for weeks in SeasonPlan.fewestWeeks...SeasonPlan.mostWeeks {
        let phases = SeasonPlan.phases(weeks: weeks).map(\.phase)
        #expect(phases.count == weeks && phases.last == .taper && phases.contains(.build) && phases.contains(.peak), "\(weeks)")
        #expect(phases.count { $0 == .build } >= phases.count { $0 == .base }, "The base is the first to go")
    }
}

@Test func aPlanNeedsFourWeeks() {
    let today = LocalDay(number: 20_000)
    #expect(SeasonPlan.fit(until: LocalDay(number: 20_026), from: today) == .tooSoon)
    #expect(SeasonPlan.fit(until: LocalDay(number: 20_027), from: today) == .fits(weeks: 4))
    #expect(SeasonPlan.fit(until: LocalDay(number: 20_400), from: today) == .fits(weeks: 16))
    #expect(SeasonPlan.fit(until: LocalDay(number: 19_000), from: today) == .tooSoon)
}

@Test(arguments: SeasonPlan.all.map(\.id))
func seasonPlansAreReadyToSave(id: String) throws {
    let plan = try #require(SeasonPlan.all.first { $0.id == id })
    let ids = Dictionary(uniqueKeysWithValues: plan.exerciseNames.map { ($0, UUID()) })
    let made = plan.made(weeks: 12, event: event, ids: ids, takenRoutines: ["\(plan.name) base"], calendar: calendar)
    let weeks = made.program.phases.flatMap(\.weeks), workouts = Dictionary(uniqueKeysWithValues: made.workouts.map { ($0.id, $0) })
    #expect(weeks.count == 12 && made.program.phases.map(\.type) == [.base, .recovery, .build, .peak, .taper] && made.routines.count == 5)
    #expect(made.routines.contains { $0.name == "\(plan.name) base 2" } && made.routines.allSatisfy { $0.isReadyMade && $0.isSeasonPart })
    #expect(weeks.allSatisfy { week in made.routines.contains { $0.id == week.routineId } })
    #expect(made.workouts.allSatisfy { $0.problem == nil }, "\(made.workouts.compactMap(\.problem))")
    #expect(made.routines.allSatisfy { !$0.days.isEmpty && $0.workoutIds.allSatisfy { workouts[$0] != nil } })
    for block in made.workouts.flatMap(\.blocks) where block.type.usesRounds {
        #expect(block.exercises.allSatisfy { $0.targets.count == block.rounds }, "One target a round")
    }
    // The last week ends on the event, after two free days.
    // Both are saved at noon in this device's time zone, so count in that one.
    let start = try #require(made.program.startDate), target = try #require(made.program.targetDate)
    #expect(Calendar.current.dateComponents([.day], from: start, to: target).day == 83)
    let taper = try #require(made.routines.last), peak = made.routines[made.routines.count - 2]
    #expect(taper.days.allSatisfy { ![5, 6, 7].contains($0.weekday) })
    func sets(_ routine: Routine) -> Int { routine.days.compactMap { $0.workoutId.flatMap { workouts[$0] } }.flatMap(\.blocks).flatMap(\.exercises).reduce(0) { $0 + $1.targets.count } }
    #expect(sets(taper) * 10 <= sets(peak) * 7, "The taper cuts at least 30%")
    // Another copy never shares ids.
    #expect(Set(plan.made(weeks: 12, event: event, ids: ids, calendar: calendar).workouts.map(\.id)).isDisjoint(with: workouts.keys))
}
