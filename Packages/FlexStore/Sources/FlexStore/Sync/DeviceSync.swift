import FlexCore
import Foundation
import Synchronization

/// The connection to the other device. Apple's one is in Shared, a fake one in the tests.
public protocol DeviceLink: Sendable {
    /// Whether there is another device, near or far.
    var isPaired: Bool { get }
    /// The plan that was sent last, or nil.
    var lastPlan: Data? { get }
    /// Replaces the plan. A Watch that is away gets only the newest one.
    func send(plan: Data) throws
    /// Asks the iPhone now, and wakes FLEX there. Nil when there is no answer.
    func ask(_ message: Data) async -> Data?
    /// Arrives for sure, maybe much later. One that still waits is not queued again.
    func queue(_ message: Data, id: UUID)
}

public enum LinkError: Error { case tooLarge }

/// The iPhone's side: sends the plan, and saves workouts from the Watch.
public final class PhoneSync: Sendable {
    private let link: any DeviceLink
    private let open: @Sendable () throws -> FlexStore
    private let settings: @Sendable () -> WatchSettings
    /// One plan at a time, so that a higher number always means newer content.
    private let sending = Mutex(())

    public init(
        link: any DeviceLink, open: @escaping @Sendable () throws -> FlexStore, settings: @escaping @Sendable () -> WatchSettings
    ) {
        self.link = link
        self.open = open
        self.settings = settings
    }

    /// Sends the plan if it changed since the last one. Reads the database, so
    /// never call it on the main thread. Returns whether it was sent.
    @discardableResult
    public func sendPlan(isForced: Bool = false) throws -> Bool {
        guard link.isPaired else { return false }
        return try sending.withLock { _ in
            let store = try open()
            var plan = try store.watchPlan(settings: settings())
            if !isForced, let last = link.lastPlan.flatMap({ try? FlexJSON.decode(WatchPlan.self, from: $0) }) {
                // The last one may have lost some history to fit.
                let isShort = !last.history.isEmpty && last.history.count < plan.history.count
                if (isShort ? plan.shortened(to: last.history.count) : plan).matches(last) { return false }
            }
            plan = try store.numbered(plan)
            while true {
                do {
                    try link.send(plan: FlexJSON.encode(plan))
                    return true
                } catch LinkError.tooLarge where !plan.history.isEmpty {
                    plan = plan.shortened(to: plan.history.count / 2)
                }
            }
        }
    }

    /// Saves what the Watch sent. The answer goes back once it is on disk. No
    /// answer means the Watch keeps the workout and tries again.
    public func receive(_ data: Data) throws -> (answer: Data, new: WatchWorkout?) {
        switch try FlexJSON.decode(WatchMessage.self, from: data) {
        case .needsPlan:
            try sendPlan(isForced: true)
            return (Data(), nil)
        case .workout(let workout):
            guard workout.formatVersion <= WatchWorkout.currentVersion else { throw CocoaError(.coderReadCorrupt) }
            let isNew = try open().receive(workout.session)
            let answer = try FlexJSON.encode(Receipt(sessionId: workout.session.id, revision: workout.session.revision))
            // The new plan confirms it once more, in case the answer gets lost.
            _ = try? sendPlan()
            return (answer, isNew ? workout : nil)
        }
    }
}

/// The Watch's side: takes the plan, and sends its workouts until the iPhone has them.
public actor WatchOutbox {
    private let link: any DeviceLink
    private let open: @Sendable () throws -> FlexStore
    private let heart: @Sendable (UUID) async -> HeartLog?
    private var isSending = false
    private var isAskedAgain = false

    public init(
        link: any DeviceLink, open: @escaping @Sendable () throws -> FlexStore, heart: @escaping @Sendable (UUID) async -> HeartLog?
    ) {
        self.link = link
        self.open = open
        self.heart = heart
    }

    /// Returns the plan if it is newer than the one on the Watch.
    public nonisolated func receive(_ data: Data) throws -> WatchPlan? {
        let plan = try FlexJSON.decode(WatchPlan.self, from: data)
        return try open().apply(plan) ? plan : nil
    }

    /// Sends every workout that the iPhone has not confirmed. Safe to call at any
    /// time, and as often as needed. Returns whether one was confirmed.
    @discardableResult
    public func sendWaiting() async throws -> Bool {
        guard !isSending else {
            isAskedAgain = true
            return false
        }
        isSending = true
        defer { isSending = false }
        var isConfirmed = false
        repeat {
            isAskedAgain = false
            let store = try open()
            if try !store.hasPlan() { _ = await link.ask(try FlexJSON.encode(WatchMessage.needsPlan)) }
            for session in try store.waitingSessions() {
                let message = try FlexJSON.encode(WatchMessage.workout(WatchWorkout(session: session, heart: await heart(session.id))))
                if let answer = await link.ask(message), let receipt = try? FlexJSON.decode(Receipt.self, from: answer), receipt.sessionId == session.id {
                    try store.confirm(receipt)
                    isConfirmed = true
                } else {
                    link.queue(message, id: session.id)
                }
            }
        } while isAskedAgain
        return isConfirmed
    }
}

private extension WatchPlan {
    /// With only the newest workouts of its history.
    func shortened(to count: Int) -> WatchPlan {
        var copy = self
        copy.history = Array(history.prefix(count))
        return copy
    }
}
