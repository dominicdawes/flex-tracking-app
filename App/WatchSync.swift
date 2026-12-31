import FlexCore
import FlexStore
import Foundation

/// Keeps the Watch's plan up to date, and takes its finished workouts (M15).
/// It starts with FLEX, not with a screen, because the Watch can wake FLEX in
/// the background.
@MainActor
final class WatchSync {
    /// Nil with demo data, which must never reach a real Watch.
    static let shared: WatchSync? = LaunchOptions.current.syncs ? WatchSync() : nil

    weak var model: AppModel?
    private let link = AppleLink()
    private let sync: PhoneSync
    private var pending: Task<Void, Never>?
    private var settings = WatchSync.currentSettings()

    private init() {
        sync = PhoneSync(link: link, open: { try SharedStore.shared.open() }, settings: { WatchSync.currentSettings() })
        let sync = sync
        link.connect { data in
            do {
                let result = try sync.receive(data)
                if let workout = result.new {
                    Task {
                        if let heart = workout.heart { await HeartFiles.shared.save(heart) }
                        await WatchSync.shared?.model?.didReceiveWorkout()
                    }
                }
                return result.answer
            } catch {
                NSLog("FLEX sync: message not saved, %@", String(describing: error))
                return nil
            }
        } change: {
            Task { await WatchSync.shared?.planChanged() }
        }
    }

    /// Call after anything the Watch shows has changed. Several changes in a row
    /// are sent as one, and nothing is sent when the plan stayed the same.
    func planChanged() {
        pending?.cancel()
        pending = Task { [sync] in
            try? await Task.sleep(for: .seconds(1))
            guard !Task.isCancelled else { return }
            await Task.detached(priority: .utility) {
                do { try sync.sendPlan() } catch { NSLog("FLEX sync: plan not sent, %@", String(describing: error)) }
            }.value
        }
    }

    /// iOS reports every change to any setting, so most calls end here.
    func settingsMayHaveChanged() {
        let now = Self.currentSettings()
        guard now != settings else { return }
        settings = now
        planChanged()
    }

    private nonisolated static func currentSettings() -> WatchSettings {
        let values = UserDefaults.standard
        return WatchSettings(
            weightUnit: values.string(forKey: "weightUnit").flatMap(WeightUnit.init),
            effortScale: values.string(forKey: "effortScale").flatMap(EffortScale.init),
            weekStart: values.string(forKey: "weekStart").flatMap(WeekStart.init) ?? .local
        )
    }
}
