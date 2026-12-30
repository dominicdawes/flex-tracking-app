import Foundation
import Testing
@testable import FlexCore

private let noon = Date(timeIntervalSince1970: 1_798_000_000)

@Test func quickIntervalsRunByThemselvesAndEnd() {
    let timer = QuickIntervals(work: 20, rest: 10, rounds: 8)
    #expect(timer.seconds == 8 * 20 + 7 * 10)
    var run = timer.run(at: noon)
    #expect(run.current?.kind == .startDelay && run.rounds == 8 && run.round == 1)
    _ = run.advance(to: noon + 6)
    #expect(run.current?.kind == .work && run.remaining(at: noon + 6) == 19)
    _ = run.advance(to: noon + 26)
    #expect(run.current?.kind == .rest && run.round == 2)
    _ = run.advance(to: noon + 5 + Double(timer.seconds))
    #expect(run.isFinished)
    #expect(QuickIntervals(work: 30, rest: 0, rounds: 3).run(at: noon).phases.count == 4, "No rest, no phase")
    #expect(QuickIntervals(work: 0, rest: -5, rounds: 999) == QuickIntervals(work: 5, rest: 0, rounds: 50))
}

@Test func quickSprintsCountInAndKeepTheirTimes() {
    var sprints = QuickSprints()
    sprints.start(at: noon)
    sprints.stop(at: noon + 2)
    #expect(sprints.times.isEmpty && sprints.clock == nil, "Stopped before Go")
    sprints.start(at: noon)
    let running = sprints.clock
    sprints.start(at: noon + 4)
    #expect(sprints.clock == running, "A second Start does not start over")
    #expect(!sprints.isGo(at: noon + 2.9) && sprints.isGo(at: noon + 3) && !sprints.isGo(at: noon + 3.1))
    sprints.stop(at: noon + 3 + 5.24)
    sprints.stop(at: noon + 20)
    sprints.start(at: noon + 60)
    sprints.stop(at: noon + 63 + 4.9)
    #expect(sprints.times == [52, 49] && sprints.best == 49)
    sprints.start(at: noon + 100)
    sprints.stop(at: noon + 900_000)
    #expect(sprints.times.last == 216_000, "A forgotten one ends at 6 hours")
}

@Test func greetingsFitTheTimeOfDay() {
    #expect([4, 5, 11, 12, 16, 17, 20, 21, 0].map(Greeting.Part.init) == [.night, .morning, .morning, .afternoon, .afternoon, .evening, .evening, .night, .night])
    var random = SystemRandomNumberGenerator()
    for hour in 0..<24 {
        var last: Greeting?
        for _ in 0..<50 {
            let next = Greeting.pick(hour: hour, not: last, using: &random)
            #expect(next != last && Greeting.all(Greeting.Part(hour: hour)).contains(next))
            last = next
        }
    }
    #expect(Greeting.done.contains(Greeting.pick(hour: 14, isDone: true, using: &random)))
    for greeting in Greeting.Part.allCases.flatMap(Greeting.all) + Greeting.done {
        #expect((greeting.isOneWord ? 1...1 : 2...3).contains(greeting.text.split(separator: " ").count), "\(greeting)")
    }
}

@Test func greetingsSuitTheUser() {
    #expect(Greeting.maxxing.map(\.text) == ["Liftmaxxing", "Pilatesmaxxing", "Hybridmaxxing", "Recoverymaxxing"])
    let pilates = Greeting.maxxing[1], lift = Greeting.maxxing[0]
    let her = Profile(goals: [.pilates], sex: .female), him = Profile(goals: [.buildMuscle], sex: .male)
    #expect(pilates.weight(for: her) == 8 && pilates.weight(for: him) == 1 && lift.weight(for: him) == 6 && lift.weight(for: her) == 1)
    #expect(pilates.weight(for: Profile(goals: [.pilates], sex: .male)) == 4, "The goal counts, whoever picks it")
    #expect(pilates.weight(for: Profile(sex: .female)) == 2 && pilates.weight(for: Profile()) == 1)
    #expect(Greeting.maxxing[2].weight(for: Profile(goals: [.hybrid])) == 4 && Greeting.maxxing[3].weight(for: Profile(goals: [.recovery])) == 4)
    var random = SystemRandomNumberGenerator()
    func count(_ profile: Profile) -> Int { (0..<4_000).count { _ in Greeting.pick(hour: 9, for: profile, using: &random) == pilates } }
    let (hers, his) = (count(her), count(him))
    #expect(his > 0 && hers > his * 4, "\(hers) and \(his) of 4,000")
}
