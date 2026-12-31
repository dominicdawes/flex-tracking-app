import FlexCore
import SwiftUI
#if os(watchOS)
import WatchKit
#endif

/// Runs the two timers on the Start tab, and the ones on the Watch. Like a workout's clocks they hold dates,
/// so they are right after a locked phone or a force-quit. Nothing is logged.
@MainActor
@Observable
final class QuickTimer {
    enum Tool: String, Identifiable, CaseIterable {
        case intervals, sprints
        var id: Self { self }
        var title: String { self == .intervals ? "Interval timer" : "Sprint timer" }
        var symbol: String { self == .intervals ? "timer" : "stopwatch" }
    }

    private(set) var run: IntervalRun?
    private(set) var sprints = QuickSprints()
    /// The last intervals ran to their end.
    private(set) var isDone = false
    var isMuted = false { didSet { if isMuted != oldValue { schedule() } } }

    @ObservationIgnored private lazy var alerts: any WorkoutAlerts = LaunchOptions.current.usesDemoData ? SilentAlerts() : QuickTimer.systemAlerts()
    @ObservationIgnored private var wake: Task<Void, Never>?

    private struct Saved: Codable { var run: IntervalRun?, sprints: QuickSprints }
    private static let key = "quickTimer"

    init() {
        guard !LaunchOptions.current.usesDemoData, let data = UserDefaults.standard.data(forKey: Self.key),
              let saved = try? JSONDecoder().decode(Saved.self, from: data) else { return }
        run = saved.run
        sprints = saved.sprints
        _ = run?.advance(to: .now)
        if run?.isFinished == true { run = nil }
        if running != nil { schedule() }
    }

    private static func systemAlerts() -> any WorkoutAlerts {
        #if os(watchOS)
        // No workout session runs, so watchOS stops FLEX with the wrist down. Notifications tap then.
        WatchAlerts { false }
        #else
        SystemAlerts()
        #endif
    }

    var running: Tool? { run != nil ? .intervals : sprints.clock != nil ? .sprints : nil }

    // MARK: Intervals

    func start(_ timer: QuickIntervals, at now: Date = .now) {
        guard running == nil else { return }
        isDone = false
        run = timer.run(at: now)
        changed()
    }

    func togglePause() {
        guard let isPaused = run?.isPaused else { return }
        if isPaused { run?.resume(at: .now) } else { run?.pause(at: .now) }
        changed()
    }

    func skip() {
        guard var next = run else { return }
        tell(next.skip(at: .now), next)
    }

    // MARK: Sprints

    func startSprint(at now: Date = .now) {
        guard running == nil else { return }
        sprints.start(at: now)
        changed()
    }

    func stopSprint(at now: Date) {
        guard sprints.clock != nil else { return }
        sprints.stop(at: now)
        changed()
    }

    func clearTimes() {
        sprints.clear()
        changed()
    }

    // MARK: Clocks

    /// Ends whatever runs. A workout has clocks of its own.
    func stop() {
        guard running != nil || isDone else { return }
        run = nil
        isDone = false
        if sprints.clock != nil { sprints.stop(at: .distantPast) } // counts as cancelled
        changed()
    }

    func catchUp() {
        if var next = run { tell(next.advance(to: .now), next) }
        if sprints.isGo(at: .now) {
            if let start = sprints.clock?.start, start.timeIntervalSinceNow > -1 { alerts.go(isMuted: isMuted) }
            changed()
        } else {
            schedule()
        }
    }

    func enterBackground() { wake?.cancel() }

    private func tell(_ ended: [IntervalRun.Ended], _ next: IntervalRun) {
        guard let last = ended.last else { return }
        run = next.isFinished ? nil : next
        isDone = next.isFinished
        if last.date.timeIntervalSinceNow > -3 { alerts.change(spoken: next.current?.kind.title ?? "Done", isMuted: isMuted) }
        changed()
    }

    private func changed() {
        if !LaunchOptions.current.usesDemoData {
            let data = try? JSONEncoder().encode(Saved(run: run, sprints: sprints))
            UserDefaults.standard.set(data, forKey: Self.key)
        }
        schedule()
    }

    private func schedule() {
        wake?.cancel()
        #if os(iOS)
        UIApplication.shared.isIdleTimerDisabled = running != nil && run?.isPaused != true
        #endif
        let waiting = run?.upcoming() ?? []
        alerts.schedule(waiting.map { TimerAlert(date: $0.date, title: $0.phase?.kind.title ?? "Done", body: Tool.intervals.title) }, isMuted: isMuted)
        guard let next = waiting.first?.date ?? sprints.clock?.upcoming(after: .now).first else { return }
        let warns = UserDefaults.standard.bool(forKey: AlertSetting.warning)
        let beeps = warns ? Countdown.beeps(before: next, after: .now) : []
        wake = Task { [weak self] in
            for beep in beeps {
                try? await Task.sleep(for: .seconds(max(0, beep.timeIntervalSinceNow)))
                guard !Task.isCancelled, let self else { return }
                if beep.timeIntervalSinceNow > -0.5 { alerts.beep(isMuted: isMuted) }
            }
            try? await Task.sleep(for: .seconds(max(0, next.timeIntervalSinceNow)))
            if !Task.isCancelled { self?.catchUp() }
        }
    }
}
