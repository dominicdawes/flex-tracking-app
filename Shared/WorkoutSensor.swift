import FlexCore
import Foundation
@preconcurrency import HealthKit

/// Reads the heart rate, and keeps FLEX running with the wrist down. Demo data
/// uses a fake one, so a permission question never covers the screen.
@MainActor
protocol WorkoutSensor: AnyObject {
    var onReading: ((HeartReading) -> Void)? { get set }
    /// While this is true, timers run on even when the screen is off.
    var isRunning: Bool { get }
    func start(_ session: Session) async
    func setPaused(_ isPaused: Bool)
    /// Saves the one workout in Apple Health.
    func finish(_ session: Session) async
    func discard()
}

/// Apple's workout session. FLEX works without it, only with no heart rate and
/// with notifications for timers. On the iPhone it needs a sensor that Apple
/// Health knows, such as AirPods Pro 3 or a chest strap (S45).
final class HealthSensor: NSObject, WorkoutSensor {
    var onReading: ((HeartReading) -> Void)?
    private(set) var isRunning = false
    private let health = HKHealthStore()
    private var session: HKWorkoutSession?
    private var builder: HKLiveWorkoutBuilder?
    private var isPaused = false
    /// The workout that should be measured now. Nil once it is finished.
    private var wanted: UUID?

    private nonisolated static let beats = HKQuantityType(.heartRate)

    func start(_ workout: Session) async {
        wanted = workout.id
        guard HKHealthStore.isHealthDataAvailable() else { return }
        // Refusing is fine: FLEX then runs without a heart rate.
        try? await health.requestAuthorization(toShare: [HKObjectType.workoutType()], read: [Self.beats])
        // The user may have finished while the question was on the screen.
        guard wanted == workout.id, session == nil else { return }
        do {
            let session: HKWorkoutSession, isNew: Bool
            // After a crash, the system still has the session. One of another workout
            // must not end up in this one.
            let old = try? await health.recoverActiveWorkoutSession()
            if let old, let start = old.startDate, abs(start.timeIntervalSince(workout.start)) < 1 {
                (session, isNew) = (old, false)
            } else {
                old?.end()
                old?.associatedWorkoutBuilder().discardWorkout()
                let setup = HKWorkoutConfiguration()
                setup.activityType = workout.activity.healthType
                setup.locationType = .indoor
                (session, isNew) = (try HKWorkoutSession(healthStore: health, configuration: setup), true)
            }
            guard wanted == workout.id else { return session.end() }
            let builder = session.associatedWorkoutBuilder()
            builder.dataSource = HKLiveWorkoutDataSource(healthStore: health, workoutConfiguration: session.workoutConfiguration)
            session.delegate = self
            builder.delegate = self
            self.session = session
            self.builder = builder
            if isNew {
                session.startActivity(with: workout.start)
                try await builder.beginCollection(at: workout.start)
            }
            isRunning = true
            if isPaused { session.pause() }
        } catch {
            discard()
        }
    }

    func setPaused(_ isPaused: Bool) {
        guard isPaused != self.isPaused else { return }
        self.isPaused = isPaused
        if isPaused { session?.pause() } else { session?.resume() }
    }

    func finish(_ workout: Session) async {
        wanted = nil
        var session = session, measured = builder
        forget()
        if session == nil, let old = try? await health.recoverActiveWorkoutSession(), let start = old.startDate {
            // FLEX was closed, and the system still measures.
            if abs(start.timeIntervalSince(workout.start)) < 1 { (session, measured) = (old, old.associatedWorkoutBuilder()) }
        }
        session?.end()
        // Without a session, such as when Apple Health was turned on halfway, only the times are saved.
        let setup = HKWorkoutConfiguration()
        setup.activityType = workout.activity.healthType
        setup.locationType = .indoor
        let builder = measured ?? HKWorkoutBuilder(healthStore: health, configuration: setup, device: .local())
        do {
            if measured == nil {
                try await builder.beginCollection(at: workout.start)
                let pauses = workout.pauses.flatMap { pause in
                    [(HKWorkoutEventType.pause, pause.start), (.resume, pause.end ?? workout.end ?? .now)].map {
                        HKWorkoutEvent(type: $0.0, dateInterval: DateInterval(start: $0.1, duration: 0), metadata: nil)
                    }
                }
                if !pauses.isEmpty { try await builder.addWorkoutEvents(pauses) }
            }
            try await builder.endCollection(at: workout.end ?? .now)
            // The same ids in every copy, so Apple Health never shows it twice.
            try await builder.addMetadata([
                HKMetadataKeyExternalUUID: workout.id.uuidString, HKMetadataKeySyncIdentifier: workout.id.uuidString,
                HKMetadataKeySyncVersion: workout.revision, HKMetadataKeyWorkoutBrandName: workout.name,
            ])
            _ = try await builder.finishWorkout()
        } catch {
            // Without permission to save there is nothing to undo. FLEX has the workout.
            builder.discardWorkout()
        }
    }

    func discard() {
        wanted = nil
        session?.end()
        builder?.discardWorkout()
        forget()
    }

    private func forget() {
        session = nil
        builder = nil
        isRunning = false
        isPaused = false
    }
}

extension HealthSensor: HKWorkoutSessionDelegate, HKLiveWorkoutBuilderDelegate {
    nonisolated func workoutSession(
        _ session: HKWorkoutSession, didChangeTo toState: HKWorkoutSessionState, from fromState: HKWorkoutSessionState, date: Date
    ) {}

    nonisolated func workoutSession(_ session: HKWorkoutSession, didFailWithError error: any Error) {
        Task { @MainActor in self.isRunning = false }
    }

    nonisolated func workoutBuilderDidCollectEvent(_ builder: HKLiveWorkoutBuilder) {}

    nonisolated func workoutBuilder(_ builder: HKLiveWorkoutBuilder, didCollectDataOf types: Set<HKSampleType>) {
        guard types.contains(Self.beats), let beats = builder.statistics(for: Self.beats), let newest = beats.mostRecentQuantity() else { return }
        let reading = HeartReading(
            date: beats.mostRecentQuantityDateInterval()?.end ?? .now, bpm: newest.doubleValue(for: .count().unitDivided(by: .minute()))
        )
        Task { @MainActor in self.onReading?(reading) }
    }
}

/// A steady heart rate for demo data and tests.
final class FakeSensor: WorkoutSensor {
    var onReading: ((HeartReading) -> Void)?
    private(set) var isRunning = false
    private var beat: Task<Void, Never>?

    func start(_ session: Session) async {
        guard beat == nil else { return }
        isRunning = true
        beat = Task { [weak self] in
            while !Task.isCancelled {
                self?.onReading?(HeartReading(date: .now, bpm: 128))
                try? await Task.sleep(for: .seconds(2))
            }
        }
    }

    func setPaused(_ isPaused: Bool) {}
    func finish(_ session: Session) async { discard() }

    func discard() {
        beat?.cancel()
        beat = nil
        isRunning = false
    }
}

extension Activity? {
    /// What Apple Health calls it.
    var healthType: HKWorkoutActivityType {
        switch self {
        case .strength, nil: .traditionalStrengthTraining
        case .functionalStrength: .functionalStrengthTraining
        case .core: .coreTraining
        case .hiit: .highIntensityIntervalTraining
        case .mixedCardio: .mixedCardio
        case .crossTraining: .crossTraining
        case .running: .running
        case .cycling: .cycling
        case .rowing: .rowing
        case .stairClimbing: .stairClimbing
        case .jumpRope: .jumpRope
        case .elliptical: .elliptical
        case .flexibility: .flexibility
        case .pilates: .pilates
        case .recovery: .preparationAndRecovery
        }
    }
}
