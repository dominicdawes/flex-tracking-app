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
