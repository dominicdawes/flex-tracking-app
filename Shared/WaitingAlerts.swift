import FlexCore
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
        guard !alerts.isEmpty else { return }
        if alerts.allSatisfy(\.isQuestion) {
            // Starting a workout is no moment to ask for permission. The first rest does that.
            guard await center.notificationSettings().authorizationStatus == .authorized else { return }
        } else {
            guard (try? await center.requestAuthorization(options: [.alert, .sound])) == true else { return }
        }
        for (index, alert) in alerts.enumerated() {
            let seconds = alert.date.timeIntervalSinceNow
            guard !Task.isCancelled else { return }
            guard seconds > 0.5 else { continue }
            let content = UNMutableNotificationContent()
            content.title = alert.title
            content.body = alert.body
            content.sound = isMuted ? nil : .default
            if alert.isQuestion { content.categoryIdentifier = QuietQuestion.category }
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: seconds, repeats: false)
            try? await center.add(UNNotificationRequest(identifier: "\(prefix)\(index)", content: content, trigger: trigger))
        }
    }
}

/// The buttons on the "Still training?" notification, on the iPhone and the Watch.
@MainActor
final class QuietQuestion: NSObject, UNUserNotificationCenterDelegate {
    static let shared = QuietQuestion()
    nonisolated static let category = "still-training"
    private var onAnswer: ((QuietAnswer) async -> Void)?

    /// Must run before the app has finished opening, or a tap that opened it is lost.
    func start(_ handle: @escaping (QuietAnswer) async -> Void) {
        onAnswer = handle
        let center = UNUserNotificationCenter.current()
        center.delegate = self
        let buttons = QuietAnswer.allCases.map { UNNotificationAction(identifier: $0.rawValue, title: $0.title) }
        center.setNotificationCategories([UNNotificationCategory(identifier: Self.category, actions: buttons, intentIdentifiers: [])])
    }

    /// A tap on the notification itself opens FLEX, which asks there.
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        guard let answer = QuietAnswer(rawValue: response.actionIdentifier) else { return }
        await handle(answer)
    }

    private func handle(_ answer: QuietAnswer) async { await onAnswer?(answer) }
}
