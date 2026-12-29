import Foundation
@preconcurrency import UserNotifications

/// Notifications for timer changes that come while FLEX is asleep.
@MainActor
final class WaitingAlerts {
    private var work: Task<Void, Never>?
    private nonisolated static let prefix = "timer-"

    func replace(with alerts: [TimerAlert], isMuted: Bool) {
        let earlier = work
        earlier?.cancel()
        work = Task {
            // One at a time, so an old alert is never left behind.
            await earlier?.value
            await Self.replace(with: Array(alerts.prefix(Self.most)), isMuted: isMuted)
        }
    }

    func settled() async { await work?.value }

    /// iOS keeps at most 64 waiting alerts.
    private nonisolated static let most = 60

    private nonisolated static func replace(with alerts: [TimerAlert], isMuted: Bool) async {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: (0..<most).map { "\(prefix)\($0)" })
        guard !alerts.isEmpty, (try? await center.requestAuthorization(options: [.alert, .sound])) == true else { return }
        for (index, alert) in alerts.enumerated() {
            let seconds = alert.date.timeIntervalSinceNow
            guard !Task.isCancelled else { return }
            guard seconds > 0.5 else { continue }
            let content = UNMutableNotificationContent()
            content.title = alert.title
            content.body = alert.body
            content.sound = isMuted ? nil : .default
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: seconds, repeats: false)
            try? await center.add(UNNotificationRequest(identifier: "\(prefix)\(index)", content: content, trigger: trigger))
        }
    }
}
