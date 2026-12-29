import FlexCore
import FlexStore
import Foundation

/// Takes the plan from the iPhone, and sends finished workouts until the iPhone
/// has them (M15). It starts with FLEX, not with a screen, because watchOS can
/// start FLEX in the background to hand over a plan.
@MainActor
final class WatchSync {
    /// Nil with demo data, which must never reach a real iPhone.
    static let shared: WatchSync? = LaunchOptions.current.syncs ? WatchSync() : nil

    weak var model: WatchModel?
    private let link = AppleLink()
    private let outbox: WatchOutbox

    private init() {
        outbox = WatchOutbox(link: link, open: { try SharedStore.shared.open() }, heart: { await HeartFiles.shared.load($0) })
        let outbox = outbox
        link.connect { data in
            do {
                if let plan = try outbox.receive(data) { Task { await WatchSync.shared?.didApply(plan) } }
            } catch {
                NSLog("FLEX sync: plan not saved, %@", String(describing: error))
            }
            return nil
        } change: {
            Task { await WatchSync.shared?.sendWaiting() }
        }
    }

    private func didApply(_ plan: WatchPlan) async {
        let settings = UserDefaults.standard
        if let unit = plan.settings.weightUnit { settings.set(unit.rawValue, forKey: "weightUnit") }
        if let scale = plan.settings.effortScale { settings.set(scale.rawValue, forKey: "effortScale") }
        if let model {
            await model.refresh()
        } else {
            // No screen is open, but the watch face shows today's workout.
            await Task.detached {
                if let plan = try? WatchModel.Plan(from: SharedStore.shared.open()) { WatchModel.shareWithWatchFace(plan.week) }
            }.value
        }
        await HeartFiles.shared.clean { try SharedStore.shared.open().sessionIds() }
        await sendWaiting()
    }

    /// Safe to call often: it only sends what the iPhone has not confirmed.
    func sendWaiting() async {
        do {
            let outbox = outbox
            if try await outbox.sendWaiting() { await model?.refresh() }
        } catch {
            NSLog("FLEX sync: workouts not sent, %@", String(describing: error))
        }
    }

    /// Keeps FLEX awake in the background until a plan that arrived is saved.
    func finishPending() async {
        for _ in 0..<50 where link.hasContentPending { try? await Task.sleep(for: .milliseconds(200)) }
        // The last one was handed over, and is being written.
        try? await Task.sleep(for: .seconds(1))
    }
}
