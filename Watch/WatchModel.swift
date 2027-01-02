import FlexCore
import FlexStore
import Foundation
import Observation
import WatchKit
import WidgetKit

/// What the Watch shows. It holds its own plan and database, so a whole workout
/// works with the iPhone out of reach.
@MainActor @Observable
final class WatchModel: LiveHost {
    private(set) var plan: Plan
    /// The running workout, or nil.
    private(set) var live: LiveModel?
    /// The newest heart rate. Nil without permission, or before the first one.
    private(set) var pulse: HeartReading?
    private(set) var heart: HeartLog?
    /// No touch counts now, because watchOS may cover the workout with a hint.
    private(set) var ignoresTouches = false
    private var touches = TouchGuard() { didSet { followTouches() } }
    private var touchWait: Task<Void, Never>?
    /// The effort of the last set fills the screen, and the clock of the rest is in the corner.
    var showsEffort = false
    /// Stops stray turns of the Digital Crown. Done still works.
    var isLocked = false
    var error: String?
    /// The timers that belong to no workout.
    let quick = QuickTimer()
    private(set) var isStarting = false
    /// "Ready", 3, 2, 1 in front of a workout that was just started. Nil after that.
    private(set) var startCount: StartCount?
    /// The first time, watchOS lays its hint over the count.
    private(set) var isFirstStart = false
    private var counting: Task<Void, Never>?
    private let store: FlexStore
    private let sensor: any WorkoutSensor
    private let files = HeartFiles.shared
    /// The open one, for the Action button.
    private(set) static weak var current: WatchModel?

    /// Read away from the main thread.
    struct Plan: Sendable {
        var today: LocalDay
        var week: WeekAhead
        var workouts: [UUID: Workout]
        var recent: [Workout]
        var doneToday: Set<UUID>
        /// Only the exercises in these workouts.
        var exercises: [UUID: Exercise]
        /// What each gym has, for the steps of the Digital Crown.
        var gyms: [UUID: Gym]
        var equipment: [UUID: Equipment]
        /// This week and the streak. Nil until the iPhone sent them.
        var training: TrainingWeek?
        /// The last time of each workout.
        var lastTimes: [UUID: DoneWorkout] = [:]
        /// Finished here, and not yet on the iPhone.
        var waiting: Int

        nonisolated init(from store: FlexStore) throws {
            today = LocalDay(.now, in: .current)
            let all = try store.workouts()
            workouts = Dictionary(all.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
            week = try store.weekAhead(from: today, workouts: all)
            let known = workouts
            recent = try store.recentWorkouts().compactMap { known[$0] }
            doneToday = Set(try store.sessions(from: today, through: today).filter { $0.end != nil }.compactMap(\.workoutId))
            gyms = Dictionary(try store.gyms().map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
            equipment = Dictionary(try store.equipment().map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
            waiting = try store.waitingSessions().count
            training = try store.trainingWeek(on: today)
            // Demo data comes from no iPhone.
            if LaunchOptions.current.usesDemoData {
                training = try store.watchPlan(settings: WatchSettings(weekStart: .local)).training
                // Whatever day it is, some of the week is done.
                let past = try recent.prefix(2).compactMap { try store.lastSession(of: $0.id, before: .now).flatMap(DoneWorkout.init) }
                let day = today
                training = training?.adding(past.enumerated().map { index, workout in
                    var moved = workout
                    (moved.id, moved.day, moved.rpe) = (UUID(), day - (index * 2 + 1), 8 - Double(index))
                    return moved
                })
            }
            for workout in all { lastTimes[workout.id] = try store.lastSession(of: workout.id, before: .now).flatMap(DoneWorkout.init) }
            exercises = [:]
            // The iPhone may have deleted the plan of the running workout.
            let running = try store.unfinishedSession()?.blocks.flatMap(\.exercises).compactMap(\.exerciseId) ?? []
            for id in Set(all.flatMap(\.blocks).flatMap(\.exercises).map(\.exerciseId) + running) { exercises[id] = try store.exercise(id) }
        }
    }

    struct Loaded: Sendable {
        let store: FlexStore
        let plan: Plan
        let live: LiveWorkout?

        nonisolated init(store: FlexStore) throws {
            self.store = store
            plan = try Plan(from: store)
            live = try store.unfinishedSession().map { try LiveModel.load($0, from: store) }
        }
    }

    init(_ loaded: Loaded, sensor: any WorkoutSensor) {
        store = loaded.store
        plan = loaded.plan
        self.sensor = sensor
        sensor.onReading = { [weak self] in self?.receive($0) }
        shareWithWatchFace()
        Self.current = self
        if let running = loaded.live { open(running) }
    }

    /// A new day, or a workout that was finished.
    func refresh() async {
        let store = store
        guard let new = await Task.detached(operation: { try? Plan(from: store) }).value else { return }
        plan = new
        shareWithWatchFace()
    }

    private func shareWithWatchFace() {
        let week = plan.week
        Task.detached { Self.shareWithWatchFace(week) }
    }

    nonisolated static func shareWithWatchFace(_ week: WeekAhead) {
        // Demo data must never reach a real watch face.
        guard !LaunchOptions.current.usesDemoData else { return }
        if Glance.write(week) { WidgetCenter.shared.reloadAllTimelines() }
    }

    // MARK: The running workout

    func start(_ workoutId: UUID, countsIn: Bool = true) async {
        guard live == nil, !isStarting else { return }
        isStarting = true
        defer { isStarting = false }
        let store = store
        do {
            let started = try await Task.detached {
                try store.startSession(workoutId: workoutId, at: .now, owner: .watch).map { try LiveModel.load($0, from: store) }
            }.value
            if let started {
                open(started)
                if countsIn { countIn() }
            }
        } catch {
            self.error = error.localizedDescription
        }
    }

    private func open(_ workout: LiveWorkout) {
        quick.stop() // one clock at a time
        isLocked = false
        pulse = nil
        heart = HeartLog(sessionId: workout.session.id)
        let sensor = sensor
        let alerts: any WorkoutAlerts = LaunchOptions.current.usesDemoData ? SilentAlerts() : WatchAlerts { [weak sensor] in sensor?.isRunning ?? false }
        live = LiveModel(workout, store: store, app: self, alerts: alerts)
        let session = workout.session
        let isDemo = LaunchOptions.current.usesDemoData
        // Demo data has no hint, and tests tap at once. The one for this waits longer, for slow simulators.
        isFirstStart = setsActionButton()
        let wait = isFirstStart ? TouchGuard.afterFirstStart : isDemo ? 8 : TouchGuard.afterStart
        let isGuarded = !isDemo || LaunchOptions.current.watchScreen == .covered
        if isGuarded { touches.hold(for: wait, from: .now) }
        Task { [weak self, files] in
            // A force-quit in the middle of a workout keeps the readings so far.
            if let saved = await files.load(session.id), self?.heart?.sessionId == session.id { self?.merge(saved) }
            // Only now, so that a forgotten workout ends with its readings.
            guard let live = self?.live, live.session.id == session.id else { return }
            live.opened()
            guard self?.live != nil else { return }
            await sensor.start(session)
            // The hint comes with Apple's workout session, which may have waited for a permission.
            if isGuarded { self?.touches.hold(for: wait, from: .now) }
            // The user may have paused while the sensor started.
            if let live = self?.live, live.session.id == session.id { sensor.setPaused(live.workout.isPaused) }
        }
    }

    /// The workout runs already. Only its screen waits, so a wrist that drops now loses nothing.
    private func countIn() {
        let count = StartCount(at: .now)
        startCount = count
        counting?.cancel()
        // Held still for the screenshot.
        if LaunchOptions.current.watchScreen == .starting { return }
        counting = Task { [weak self] in
            for tap in count.taps(after: .now) {
                try? await Task.sleep(for: .seconds(max(0, tap.timeIntervalSinceNow)))
                guard !Task.isCancelled else { return }
                WKInterfaceDevice.current().play(tap < count.end ? .click : .start)
            }
            self?.startCount = nil
        }
    }

    /// A tap on the count. The end of a double tap must not finish the first set.
    func skipCount() {
        guard startCount != nil else { return }
        counting?.cancel()
        touches.hold(for: TouchGuard.afterReturn, from: .now)
        WKInterfaceDevice.current().play(.start)
        startCount = nil
    }

    /// Apple's workout session keeps timers running with the wrist down. Without
    /// it, watchOS stops FLEX, and notifications take over.
    func enterBackground() {
        if !sensor.isRunning { live?.enterBackground() }
        quick.enterBackground()
    }

    /// Another screen of watchOS is in front, or the wrist is down.
    func isCovered(_ isCovered: Bool) {
        if isCovered { touches.cover() } else { touches.uncover(at: .now) }
    }

    private func followTouches() {
        touchWait?.cancel()
        let isBlocked = touches.blocks(at: .now)
        if ignoresTouches != isBlocked { ignoresTouches = isBlocked }
        guard isBlocked, let end = touches.end, end > .now else { return }
        touchWait = Task { [weak self] in
            try? await Task.sleep(for: .seconds(end.timeIntervalSinceNow + 0.01))
            if !Task.isCancelled { self?.followTouches() }
        }
    }

    private func merge(_ saved: HeartLog) {
        var merged = saved
        for reading in heart?.readings ?? [] { merged.add(reading) }
        heart = merged
    }

    private func receive(_ reading: HeartReading) {
        guard live != nil else { return }
        pulse = reading
        heart?.add(reading)
    }

    func exercise(_ id: UUID) -> Exercise? { plan.exercises[id] }
    func gym(_ id: UUID?) -> Gym? { id.flatMap { plan.gyms[$0] } }
    func machine(_ id: UUID?) -> Equipment? { id.flatMap { plan.equipment[$0] } }

    func didSave(_ workout: LiveWorkout) {
        sensor.setPaused(workout.isPaused)
        guard heart?.update(for: workout) == true, let heart else { return }
        Task { [files] in await files.save(heart) }
    }

    private var finished: Session?

    func didFinish(_ session: Session) { finished = session }

    /// Shown when FLEX ended a forgotten workout.
    var notice: String?

    func didForget(_ name: String, endedAt end: Date) {
        heart?.endAtLastSet()
        notice = "\(name) is saved up to your last set, at \(end.formatted(date: .omitted, time: .shortened))."
    }

    /// A button on the "Still training?" notification.
    func answer(_ answer: QuietAnswer) async {
        live?.catchUp()
        guard let live else { return }
        if answer == .end { live.endForgotten() } else { live.answer(answer) }
        await live.alertsSettled()
    }

    func closeLive() {
        let closed = live?.session.id, log = heart
        counting?.cancel()
        startCount = nil
        live = nil
        pulse = nil
        heart = nil
        isLocked = false
        let done = finished
        finished = nil
        Task { [weak self, sensor, files] in
            if done != nil, let log { await files.save(log) }
            await self?.refresh()
            if let done {
                Task { await WatchSync.shared?.sendWaiting() }
                await sensor.finish(done)
            } else {
                sensor.discard()
                if let closed { await files.delete(closed) }
            }
        }
    }
}
