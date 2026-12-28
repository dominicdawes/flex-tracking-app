import FlexCore
import Foundation
import GRDB
import Synchronization
import Testing
@testable import FlexStore

/// A connection that loses, repeats, delays and swaps messages on request.
private final class FakeLink: DeviceLink {
    struct State {
        var isPaired = true, isReachable = true, losesAnswers = false
        var limit = Int.max
        var plans: [Data] = []
        var queued: [(id: UUID, data: Data)] = []
        var asked = 0
        var toPhone: (@Sendable (Data) -> Data?)?
    }

    let state = Mutex(State())
    var isPaired: Bool { state.withLock(\.isPaired) }
    var lastPlan: Data? { state.withLock(\.plans.last) }

    func send(plan: Data) throws {
        try state.withLock {
            guard plan.count <= $0.limit else { throw LinkError.tooLarge }
            $0.plans.append(plan)
        }
    }

    func ask(_ message: Data) async -> Data? {
        let (deliver, loses) = state.withLock { state in
            state.asked += 1
            return (state.isReachable ? state.toPhone : nil, state.losesAnswers)
        }
        let answer = deliver?(message)
        return loses ? nil : answer
    }

    func queue(_ message: Data, id: UUID) {
        state.withLock { state in if !state.queued.contains(where: { $0.id == id }) { state.queued.append((id, message)) } }
    }
}

private final class World: Sendable {
    let link = FakeLink()
    let phone: FlexStore, watch: FlexStore
    let phoneSync: PhoneSync, outbox: WatchOutbox
    let arrived = Mutex<[WatchWorkout]>([])

    init() throws {
        let phone = try FlexStore.inMemory(), watch = try FlexStore(writer: DatabaseQueue(), addsLibrary: false)
        try phone.fillWithDemoData()
        (self.phone, self.watch) = (phone, watch)
        phoneSync = PhoneSync(link: link, open: { phone }, settings: { WatchSettings(weightUnit: .kg) })
        outbox = WatchOutbox(link: link, open: { watch }, heart: { id in
            var log = HeartLog(sessionId: id)
            log.add(HeartReading(date: .now, bpm: 120))
            return log
        })
        link.state.withLock { $0.toPhone = { [weak self] in self?.deliver($0) } }
    }

    @discardableResult
    func deliver(_ message: Data) -> Data? {
        guard let result = try? phoneSync.receive(message) else { return nil }
        if let new = result.new { arrived.withLock { $0.append(new) } }
        return result.answer
    }

    /// The Watch gets the newest plan.
    @discardableResult
    func deliverPlan() throws -> WatchPlan? { try link.lastPlan.flatMap(outbox.receive) }

    func train() throws -> Session {
        let id = try #require(try watch.workouts().first).id
        var session = try #require(try watch.startSession(workoutId: id, at: Date(milliseconds: Date.now.milliseconds), owner: .watch))
        session.end = session.start + 60
        try watch.save(session)
        return session
    }

    var watchSessions: Int {
        get throws { try phone.exportArchive().sessions.filter { $0.owner == .watch }.count }
    }
}

@Test func aNewWatchAsksForItsPlan() async throws {
    let world = try World()
    try await world.outbox.sendWaiting()
    #expect(try world.deliverPlan()?.settings.weightUnit == .kg)
    #expect(try !world.watch.workouts().isEmpty)
    let asked = world.link.state.withLock(\.asked)
    try await world.outbox.sendWaiting()
    #expect(world.link.state.withLock(\.asked) == asked, "It has one now, so it asks no more")
}

@Test func onlyChangesAreSent() throws {
    let world = try World()
    #expect(try world.phoneSync.sendPlan())
    #expect(try !world.phoneSync.sendPlan())
    var gym = try #require(try world.phone.gyms().first)
    gym.name = "Moved"
    try world.phone.save(gym)
    #expect(try world.phoneSync.sendPlan())
    #expect(try !world.phoneSync.sendPlan())
    #expect(try world.phoneSync.sendPlan(isForced: true))
    world.link.state.withLock { $0.isPaired = false }
    #expect(try !world.phoneSync.sendPlan(isForced: true), "No Watch, no work")
}

@Test func aPlanThatIsTooLargeLosesItsOldestHistory() throws {
    let world = try World()
    let full = try FlexJSON.encode(world.phone.watchPlan(settings: .init())).count
    world.link.state.withLock { $0.limit = full * 3 / 4 }
    #expect(try world.phoneSync.sendPlan())
    let all = try world.phone.watchPlan(settings: .init()).history.map(\.id)
    let sent = try #require(try world.deliverPlan()).history.map(\.id)
    #expect(!sent.isEmpty && sent.count < all.count && sent == Array(all.prefix(sent.count)))
    #expect(try !world.phoneSync.sendPlan(), "And it is not sent over and over")
    #expect(try !world.watch.workouts().isEmpty)
}

@Test func aFinishedWorkoutIsConfirmedAtOnce() async throws {
    let world = try World()
    try world.phoneSync.sendPlan()
    try world.deliverPlan()
    let session = try world.train()
    #expect(try await world.outbox.sendWaiting())
    #expect(try world.phone.session(session.id) == session)
    #expect(try world.watch.waitingSessions().isEmpty)
    let heart = world.arrived.withLock(\.first?.heart)
    #expect(heart?.sessionId == session.id && heart?.readings.isEmpty == true)
    #expect(try await !world.outbox.sendWaiting(), "Nothing is left")
}

@Test func twoDevicesNeverLoseOrDoubleAWorkout() async throws {
    let world = try World()
    try world.phoneSync.sendPlan()
    try world.deliverPlan()
    let late = try #require(world.link.lastPlan)

    // Out of reach: both wait in the queue, once each.
    world.link.state.withLock { $0.isReachable = false }
    let first = try world.train()
    try await world.outbox.sendWaiting()
    let second = try world.train()
    try await world.outbox.sendWaiting()
    let queued = world.link.state.withLock { $0.queued.map(\.data) }
    #expect(queued.count == 2)
    #expect(try world.watchSessions == 0)

    // The queue arrives twice, and in the wrong order.
    for message in queued.reversed() + queued { world.deliver(message) }
    #expect(try world.watchSessions == 2)
    #expect(world.arrived.withLock { $0.map(\.session.id) } == [second.id, first.id])

    // An answer gets lost, so the Watch sends again until the plan confirms them.
    world.link.state.withLock { ($0.isReachable, $0.losesAnswers) = (true, true) }
    try await world.outbox.sendWaiting()
    #expect(try world.watch.waitingSessions().count == 2 && world.watchSessions == 2)
    try world.deliverPlan()
    #expect(try world.watch.waitingSessions().isEmpty)
    #expect(try world.outbox.receive(late) == nil, "A plan that got stuck changes nothing")
    #expect(try world.watch.waitingSessions().isEmpty)
    #expect(try world.watchSessions == 2)
}

@Test func messagesAtTheSameTimeSaveOneWorkout() async throws {
    let world = try World()
    try world.phoneSync.sendPlan()
    try world.deliverPlan()
    _ = try world.train()
    let message = try FlexJSON.encode(WatchMessage.workout(WatchWorkout(session: try #require(try world.watch.waitingSessions().first))))
    await withTaskGroup(of: Void.self) { group in
        for _ in 0..<20 {
            group.addTask { world.deliver(message) }
            group.addTask { _ = try? await world.outbox.sendWaiting() }
        }
    }
    #expect(try world.watchSessions == 1 && world.watch.waitingSessions().isEmpty)
    #expect(world.arrived.withLock(\.count) == 1)
}

@Test func nonsenseIsNotConfirmed() throws {
    let world = try World()
    #expect(throws: (any Error).self) { try world.phoneSync.receive(Data("?".utf8)) }
    #expect(throws: (any Error).self) { try world.outbox.receive(Data()) }
    var workout = WatchWorkout(session: Session(name: "New", start: .now, end: .now + 1, timeZone: "UTC", owner: .watch))
    workout.formatVersion += 1
    let message = try FlexJSON.encode(WatchMessage.workout(workout))
    #expect(throws: (any Error).self) { try world.phoneSync.receive(message) }
}
