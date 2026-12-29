import FlexCore
import Foundation
import Testing
@testable import FlexStore

/// Totals added up in SQL must match the same totals from whole sessions.
@Test func statsMatchTheSessions() throws {
    let store = try FlexStore.inMemory()
    let archive = try Sample.fill(store, sessions: 60)
    let sets = archive.sessions.flatMap(\.workingSets)
    let total = sets.reduce(0) { $0 + $1.volume }
    #expect(abs(try store.totalKilograms() - total) < 0.01)
    var best: [UUID: Double] = [:], last: [Muscle: LocalDay] = [:]
    for session in archive.sessions {
        for exercise in session.blocks.flatMap(\.exercises) {
            let working = exercise.sets.filter { $0.type != .warmUp }
            for use in exercise.muscles where use.role != .auxiliary && !working.isEmpty { last[use.muscle] = max(last[use.muscle] ?? session.localDay, session.localDay) }
            guard let id = exercise.exerciseId else { continue }
            for set in working {
                guard let load = set.load, let max = Training.oneRepMax(kilograms: load.total.kilograms, reps: set.reps ?? 0) else { continue }
                best[id] = Swift.max(best[id] ?? 0, max)
            }
        }
    }
    let lifts = try store.bestLifts()
    #expect(lifts.count == best.count && lifts.allSatisfy { abs($0.kilograms - (best[$0.id] ?? 0)) < 0.001 })
    #expect(zip(lifts, lifts.dropFirst()).allSatisfy { $0.kilograms >= $1.kilograms })
    #expect(try store.lastTrained() == last)
    let first = try #require(lifts.first), history = try store.exerciseSets(first.id)
    #expect(history.compactMap { set in set.kilograms.flatMap { Training.oneRepMax(kilograms: $0, reps: set.reps ?? 0) } }.max().map { abs($0 - first.kilograms) < 0.001 } == true)
    #expect(try store.datedSets(from: LocalDay(number: 0)).count == sets.count)
}

/// The PRD's ten years: 2,500 sessions and 60,000 sets.
@Test func statsStayFastWithTenYears() throws {
    let store = try FlexStore.inMemory()
    let archive = try Sample.fill(store, sessions: 2_500)
    let today = try #require(archive.sessions.last?.localDay)
    let id = try #require(try store.bestLifts().first?.id)
    let clock = ContinuousClock()
    var times: [String: Duration] = [:]
    times["totals"] = try clock.measure { _ = try store.totalKilograms() }
    times["best"] = try clock.measure { _ = try store.bestLifts() }
    times["last"] = try clock.measure { _ = try store.lastTrained() }
    times["exercise"] = try clock.measure { _ = try store.exerciseSets(id) }
    times["muscles"] = try clock.measure {
        _ = MuscleStats(try store.datedSets(from: today - 84), lastTrained: [:], today: today, now: .now)
    }
    print("speed: \(times.sorted { $0.key < $1.key }.map { "\($0.key) \($0.value)" }.joined(separator: ", "))")
    #expect(times.values.allSatisfy { $0 < .seconds(1) })
}

/// The list, the calendar and each exercise's history show the same sets (N4).
@Test func everyViewOfHistoryAgrees() throws {
    let store = try FlexStore.inMemory()
    let archive = try Sample.fill(store, sessions: 40)
    let list = try store.sessionSummaries(limit: 1_000)
    let first = try #require(list.last?.day), last = try #require(list.first?.day)
    let calendar = PlanCalendar(routines: archive.routines, workouts: archive.workouts, done: try store.sessionSummaries(from: first, through: last), today: last + 1)
    let shown = (0...(last - first)).flatMap { calendar.day(first + $0).items }.compactMap { item in
        if case .session(let id) = item.kind { id } else { nil }
    }
    #expect(shown.count == list.count && Set(shown) == Set(list.map(\.id)))
    #expect(try store.trainedDays().values.reduce(0, +) == list.count)
    let ids = Set(archive.sessions.flatMap(\.blocks).flatMap(\.exercises).compactMap(\.exerciseId))
    var sets = 0
    for id in ids {
        let visits = try store.exerciseHistory(id, limit: 1_000)
        #expect(zip(visits, visits.dropFirst()).allSatisfy { $0.day >= $1.day })
        #expect(visits.flatMap(\.sets).filter { $0.type != .warmUp }.count == (try store.exerciseSets(id).count))
        sets += visits.reduce(0) { $0 + $1.sets.count }
    }
    #expect(sets == list.reduce(0) { $0 + $1.sets })
    let id = try #require(ids.first)
    #expect(try store.exerciseHistory(id, skip: 2, limit: 3) == Array(try store.exerciseHistory(id, limit: 5).dropFirst(2)))
}

/// Correcting an old workout changes every total (N3).
@Test func aCorrectedWorkoutRecalculatesEverything() throws {
    let store = try FlexStore.inMemory()
    let archive = try Sample.fill(store, sessions: 12)
    let old = try #require(archive.sessions.dropLast(3).last { !$0.workingSets.isEmpty })
    let set = try #require(old.blocks.flatMap(\.exercises).filter { $0.exerciseId != nil }.flatMap(\.sets).first { $0.type == .working && $0.load != nil })
    let before = try store.totalKilograms()
    var edit = SessionEdit(old)
    edit.start = old.start - 400 * 86_400
    edit.change(set.id) { ($0.load, $0.reps, $0.rightReps) = (Load(Weight(hundredths: 50_000, unit: .kg)), 1, nil) }
    let fixed = edit.result
    try store.save(fixed)
    #expect(try store.session(old.id) == fixed)
    #expect(try store.bestLifts().first?.kilograms == 500)
    let was = (set.load?.total.kilograms ?? 0) * Double(set.reps ?? 0)
    #expect(abs(try store.totalKilograms() - (before - was + 500)) < 0.01)
    #expect(try store.trainedDays()[fixed.localDay] == 1)
    #expect(try store.sessionSummaries(limit: 100).last?.id == old.id, "It is now the oldest")
    try store.deleteSession(old.id)
    #expect(try store.sessionSummaries(limit: 100).count == 11 && store.bestLifts().first?.kilograms != 500)
}
