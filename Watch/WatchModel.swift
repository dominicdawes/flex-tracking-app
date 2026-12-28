import FlexCore
import FlexStore
import Foundation
import Observation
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
    /// Stops stray turns of the Digital Crown. Done still works.
    var isLocked = false
    var error: String?
    private(set) var isStarting = false
    private let store: FlexStore
    private let sensor: any WorkoutSensor
    private let files = HeartFiles()

    /// Read away from the main thread.
    struct Plan: Sendable {
        var today: LocalDay
        var week: WeekAhead
        var workouts: [UUID: Workout]
        var recent: [Workout]
        var doneToday: Set<UUID>
        /// Only the exercises in these workouts.
        var exercises: [UUID: Exercise]

        nonisolated init(from store: FlexStore) throws {
            today = LocalDay(.now, in: .current)
            let all = try store.workouts()
            workouts = Dictionary(all.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
            week = WeekAhead(from: today, routine: try store.routines().first(where: \.isActive), workouts: all)
            let known = workouts
            recent = try store.recentWorkouts().compactMap { known[$0] }
            doneToday = Set(try store.sessions(from: today, through: today).filter { $0.end != nil }.compactMap(\.workoutId))
            exercises = [:]
            for id in Set(all.flatMap(\.blocks).flatMap(\.exercises).map(\.exerciseId)) { exercises[id] = try store.exercise(id) }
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
        // Demo data must never reach a real watch face.
        guard !LaunchOptions.current.usesDemoData else { return }
        let week = plan.week
        Task.detached { if Glance.write(week) { WidgetCenter.shared.reloadAllTimelines() } }
    }

    // MARK: The running workout

    func start(_ workoutId: UUID) async {
        guard live == nil, !isStarting else { return }
        isStarting = true
        defer { isStarting = false }
        let store = store
        do {
            let started = try await Task.detached {
                try store.startSession(workoutId: workoutId, at: .now, owner: .watch).map { try LiveModel.load($0, from: store) }
            }.value
            if let started { open(started) }
        } catch {
            self.error = error.localizedDescription
        }
    }

    private func open(_ workout: LiveWorkout) {
        isLocked = false
        pulse = nil
        heart = HeartLog(sessionId: workout.session.id)
        let sensor = sensor
        let alerts: any WorkoutAlerts = LaunchOptions.current.usesDemoData ? SilentAlerts() : WatchAlerts { [weak sensor] in sensor?.isRunning ?? false }
        live = LiveModel(workout, store: store, app: self, alerts: alerts)
        let session = workout.session
        Task { [weak self, files] in
            // A force-quit in the middle of a workout keeps the readings so far.
            if let saved = await files.load(session.id), self?.heart?.sessionId == session.id { self?.merge(saved) }
            await sensor.start(session)
            // The user may have paused while the sensor started.
            if let live = self?.live, live.session.id == session.id { sensor.setPaused(live.workout.isPaused) }
        }
    }

    /// Apple's workout session keeps timers running with the wrist down. Without
    /// it, watchOS stops FLEX, and notifications take over.
    func enterBackground() {
        if !sensor.isRunning { live?.enterBackground() }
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

    func didSave(_ workout: LiveWorkout) {
        sensor.setPaused(workout.isPaused)
        guard heart?.update(for: workout) == true, let heart else { return }
        Task { [files] in await files.save(heart) }
    }

    private var finished: Session?

    func didFinish(_ session: Session) { finished = session }

    func closeLive() {
        let closed = live?.session.id
        live = nil
        pulse = nil
        heart = nil
        isLocked = false
        let done = finished
        finished = nil
        Task { [weak self, sensor, files] in
            await self?.refresh()
            if let done {
                await sensor.finish(done)
            } else {
                sensor.discard()
                if let closed { await files.delete(closed) }
            }
        }
    }
}

/// The heart rates of each workout, one file each. They are Health data, so they
/// stay out of backups, exports and the database.
actor HeartFiles {
    private func file(_ id: UUID) throws -> URL {
        var folder = URL.applicationSupportDirectory.appending(path: "Heart", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try folder.setResourceValues(values)
        return folder.appending(path: "\(id.uuidString).json")
    }

    /// Losing one of these is not worth an alert in the middle of a set.
    func save(_ log: HeartLog) {
        try? JSONEncoder().encode(log).write(to: file(log.sessionId), options: .atomic)
    }

    func load(_ id: UUID) -> HeartLog? {
        (try? Data(contentsOf: file(id))).flatMap { try? JSONDecoder().decode(HeartLog.self, from: $0) }
    }

    func delete(_ id: UUID) {
        if let file = try? file(id) { try? FileManager.default.removeItem(at: file) }
    }
}
