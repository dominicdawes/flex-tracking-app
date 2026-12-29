import FlexCore
import FlexStore
import Foundation
import Synchronization
@preconcurrency import WatchConnectivity

/// Apple's connection between the iPhone and the Watch. iOS and watchOS call it
/// on a background thread, also when FLEX was started only to take a message.
nonisolated final class AppleLink: NSObject, DeviceLink, WCSessionDelegate {
    /// What to do with data from the other device. Returns the answer, if any.
    typealias Receive = @Sendable (Data) -> Data?

    private struct Handlers {
        var receive: Receive
        var change: @Sendable () -> Void
    }

    private static let plan = "plan", message = "message", id = "id"
    private let handlers = Mutex<Handlers?>(nil)
    private var session: WCSession { .default }

    /// `change` runs once the connection is ready, and when the other device comes near.
    func connect(receive: @escaping Receive, change: @escaping @Sendable () -> Void) {
        guard WCSession.isSupported() else { return }
        handlers.withLock { $0 = Handlers(receive: receive, change: change) }
        session.delegate = self
        session.activate()
    }

    // MARK: Sending

    var isPaired: Bool {
        guard WCSession.isSupported(), session.activationState == .activated else { return false }
        #if os(iOS)
        return session.isPaired
        #else
        return true
        #endif
    }

    var lastPlan: Data? { (session.applicationContext[Self.plan] as? Data).flatMap(Self.unpacked) }

    func send(plan: Data) throws {
        do {
            try session.updateApplicationContext([Self.plan: Self.packed(plan)])
        } catch let error as WCError where error.code == .payloadTooLarge {
            throw LinkError.tooLarge
        }
    }

    func ask(_ message: Data) async -> Data? {
        guard isPaired, session.isReachable else { return nil }
        return await withCheckedContinuation { waiting in
            let answer = Answer(waiting)
            session.sendMessageData(Self.packed(message)) {
                answer.give($0)
            } errorHandler: {
                NSLog("FLEX sync: no answer, %@", $0.localizedDescription)
                answer.give(nil)
            }
            // A lost answer must not hold up the next workout.
            Task {
                try? await Task.sleep(for: .seconds(30))
                answer.give(nil)
            }
        }
    }

    func queue(_ message: Data, id: UUID) {
        guard isPaired, !session.outstandingUserInfoTransfers.contains(where: { $0.userInfo[Self.id] as? String == id.uuidString }) else { return }
        session.transferUserInfo([Self.message: Self.packed(message), Self.id: id.uuidString])
    }

    /// Whether something arrived that FLEX has not seen yet.
    var hasContentPending: Bool { session.activationState != .activated || session.hasContentPending }

    /// Gives one answer, whoever comes first.
    private final class Answer: Sendable {
        private let waiting: Mutex<CheckedContinuation<Data?, Never>?>

        init(_ continuation: CheckedContinuation<Data?, Never>) { waiting = Mutex(continuation) }

        func give(_ data: Data?) {
            let continuation = waiting.withLock { state in
                defer { state = nil }
                return state
            }
            continuation?.resume(returning: data)
        }
    }

    // MARK: Receiving

    private func receive(_ data: Data?) -> Data? {
        guard let data = data.flatMap(Self.unpacked) else { return nil }
        return handlers.withLock { $0?.receive }?(data)
    }

    private func changed() {
        #if os(iOS)
        // scripts/sync-check.sh waits for this line. It names no user data.
        NSLog("FLEX sync: paired %@, installed %@, reachable %@", "\(session.isPaired)", "\(session.isWatchAppInstalled)", "\(session.isReachable)")
        #endif
        handlers.withLock { $0?.change }?()
    }

    func session(_ session: WCSession, activationDidCompleteWith state: WCSessionActivationState, error: (any Error)?) {
        if let error { NSLog("FLEX sync: not connected, %@", error.localizedDescription) }
        guard state == .activated else { return }
        // It may have come while FLEX was closed.
        _ = receive(session.receivedApplicationContext[Self.plan] as? Data)
        changed()
    }

    func session(_ session: WCSession, didReceiveApplicationContext context: [String: Any]) {
        _ = receive(context[Self.plan] as? Data)
    }

    func session(_ session: WCSession, didReceiveUserInfo info: [String: Any] = [:]) {
        _ = receive(info[Self.message] as? Data)
    }

    func session(_ session: WCSession, didReceiveMessageData data: Data, replyHandler: @escaping (Data) -> Void) {
        // Empty means "not saved". The Watch then tries again later.
        replyHandler(receive(data) ?? Data())
    }

    func sessionReachabilityDidChange(_ session: WCSession) { changed() }

    #if os(iOS)
    func sessionDidBecomeInactive(_ session: WCSession) {}
    /// The user switched to another Watch.
    func sessionDidDeactivate(_ session: WCSession) { session.activate() }
    func sessionWatchStateDidChange(_ session: WCSession) { changed() }
    #endif

    // MARK: Size

    private static func packed(_ data: Data) -> Data {
        (try? (data as NSData).compressed(using: .lzfse)).map { $0 as Data } ?? data
    }

    private static func unpacked(_ data: Data) -> Data? {
        try? (data as NSData).decompressed(using: .lzfse) as Data
    }
}
