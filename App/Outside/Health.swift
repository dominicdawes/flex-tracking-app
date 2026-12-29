import FlexCore
import Foundation
@preconcurrency import HealthKit

/// What FLEX reads from Apple Health (M8). Nothing here is saved. Demo data uses
/// a fake one, so a permission question never covers the screen.
protocol HealthReader: Sendable {
    /// Asks iOS once for everything FLEX uses. iOS never tells whether reading was refused.
    func askPermission() async throws
    func summary() async -> HealthSummary
    func heartRates(from start: Date, to end: Date) async -> [HeartReading]
}

struct AppleHealth: HealthReader {
    private let health = HKHealthStore()
    private static let beats = HKQuantityType(.heartRate), weight = HKQuantityType(.bodyMass), steps = HKQuantityType(.stepCount)

    struct Missing: LocalizedError {
        var errorDescription: String? { "Apple Health is not available on this iPhone." }
    }

    func askPermission() async throws {
        guard HKHealthStore.isHealthDataAvailable() else { throw Missing() }
        try await health.requestAuthorization(toShare: [HKObjectType.workoutType()], read: [Self.beats, Self.weight, Self.steps, HKObjectType.workoutType()])
    }

    func summary() async -> HealthSummary {
        async let weighing = newestWeight(), steps = stepsToday(), workouts = otherWorkouts()
        return await HealthSummary(weighing: weighing, stepsToday: steps, workouts: workouts)
    }

    func heartRates(from start: Date, to end: Date) async -> [HeartReading] {
        let inside = HKQuery.predicateForSamples(withStart: start, end: end)
        let query = HKSampleQueryDescriptor(
            predicates: [.quantitySample(type: Self.beats, predicate: inside)], sortDescriptors: [SortDescriptor(\.startDate)], limit: 20_000
        )
        let unit = HKUnit.count().unitDivided(by: .minute())
        return ((try? await query.result(for: health)) ?? []).map { HeartReading(date: $0.endDate, bpm: $0.quantity.doubleValue(for: unit)) }
    }

    private func newestWeight() async -> HealthSummary.Weighing? {
        let query = HKSampleQueryDescriptor(
            predicates: [.quantitySample(type: Self.weight)], sortDescriptors: [SortDescriptor(\.startDate, order: .reverse)], limit: 1
        )
        return (try? await query.result(for: health))?.first.map {
            HealthSummary.Weighing(date: $0.startDate, kilograms: $0.quantity.doubleValue(for: .gramUnit(with: .kilo)))
        }
    }

    private func stepsToday() async -> Int? {
        let today = HKQuery.predicateForSamples(withStart: Calendar.current.startOfDay(for: .now), end: nil)
        let query = HKStatisticsQueryDescriptor(predicate: .quantitySample(type: Self.steps, predicate: today), options: .cumulativeSum)
        return (try? await query.result(for: health))?.sumQuantity().map { Int($0.doubleValue(for: .count())) }
    }

    /// From other apps only. FLEX has its own, and the Watch app's ids start the same.
    private func otherWorkouts() async -> [HealthSummary.OtherWorkout] {
        let query = HKSampleQueryDescriptor(predicates: [.workout()], sortDescriptors: [SortDescriptor(\.startDate, order: .reverse)], limit: 100)
        let mine = Bundle.main.bundleIdentifier ?? "com.dominicdawes.flex"
        return ((try? await query.result(for: health)) ?? []).filter { !$0.sourceRevision.source.bundleIdentifier.hasPrefix(mine) }.prefix(20).map {
            HealthSummary.OtherWorkout(
                id: $0.uuid, name: Self.name($0.workoutActivityType), source: $0.sourceRevision.source.name, start: $0.startDate, seconds: Int($0.duration)
            )
        }
    }

    private static func name(_ type: HKWorkoutActivityType) -> String {
        switch type {
        case .running: "Running"
        case .walking: "Walking"
        case .hiking: "Hiking"
        case .cycling: "Cycling"
        case .swimming: "Swimming"
        case .rowing: "Rowing"
        case .elliptical: "Elliptical"
        case .stairClimbing, .stairs: "Stairs"
        case .yoga: "Yoga"
        case .pilates: "Pilates"
        case .traditionalStrengthTraining, .functionalStrengthTraining: "Strength"
        case .coreTraining: "Core"
        case .highIntensityIntervalTraining: "Intervals"
        default: "Workout"
        }
    }
}

struct FakeHealth: HealthReader {
    func askPermission() async throws {}

    func summary() async -> HealthSummary {
        let morning = Calendar.current.startOfDay(for: .now)
        return HealthSummary(
            weighing: .init(date: morning - 86_400 + 27_000, kilograms: 81.6), stepsToday: 6_482,
            workouts: [
                .init(id: UUID(), name: "Running", source: "Apple Watch", start: morning - 3 * 86_400 + 64_800, seconds: 1_934),
                .init(id: UUID(), name: "Yoga", source: "Fitness", start: morning - 6 * 86_400 + 25_200, seconds: 1_500),
            ]
        )
    }

    /// Goes up and down like a workout does.
    func heartRates(from start: Date, to end: Date) async -> [HeartReading] {
        stride(from: 0, to: max(0, min(end.timeIntervalSince(start), 14_400)), by: 10).map {
            HeartReading(date: start + $0, bpm: (122 + 22 * sin($0 / 55)).rounded())
        }
    }
}
