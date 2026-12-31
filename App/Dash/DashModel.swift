import FlexCore
import FlexStore
import Foundation

/// Everything on Dash, worked out away from the main thread.
struct DashData: Equatable, Sendable {
    let today: LocalDay
    let streak: Streak
    let last: SessionSummary?
    let muscles: MuscleStats
    /// The total session load of each day.
    let loads: [LocalDay: Double]
    let load: TrainingLoad
    let workouts: Int
    let kilograms: Double
    let lifts: [LiftBest]
    let weights: [BodyWeight]

    /// Nil when nothing is too much.
    var warning: LoadWarning? { LoadWarning(muscles: muscles.overloads, load: load) }

    /// The past 28 days, oldest first.
    var recentLoads: [ProgressPoint] { (0..<28).reversed().map { ProgressPoint(day: today - $0, value: loads[today - $0] ?? 0) } }
}

private extension DashData {
    /// Only with demo data. The speed test asks for it with `-FLEXOverload YES`, so that it sees the red muscle too.
    nonisolated static var showsTooMuch: Bool {
        let options = LaunchOptions.current
        return options.usesDemoData && ([.loadWarning, .loadAdvice].contains(options.detail) || UserDefaults.standard.bool(forKey: "FLEXOverload"))
    }

    /// For screenshots: three days with far too much for the chest.
    nonisolated static func tooManySets(_ today: LocalDay) -> [DatedSet] {
        (0..<18).map { index in
            let set = WorkingSet(completedAt: .now - Double(index % 3) * 86_400 - 3600, kilograms: 80, reps: 8, rpe: 9, muscles: [MuscleUse(.chest, .primary), MuscleUse(.triceps, .secondary)])
            return DatedSet(day: today - index % 3, set: set)
        }
    }
}

extension AppModel {
    static let weeklySessionsKey = "weeklySessions"

    /// How many sessions the user aims for in a week. Today's routine decides,
    /// or the number the user picked on the streak page.
    var weeklySessions: Int {
        let planned = routineToday?.trainingDays ?? 0
        return planned > 0 ? planned : max(1, UserDefaults.standard.object(forKey: Self.weeklySessionsKey) as? Int ?? 3)
    }

    private var weekStart: WeekStart { UserDefaults.standard.string(forKey: "weekStart").flatMap(WeekStart.init) ?? .local }

    /// Remembers this week's goal, so past weeks keep theirs. Losing it is not worth an alert.
    func keepWeeklyGoal() {
        let week = LocalDay(.now, in: .current).weekStart(firstWeekday: weekStart.weekday)
        guard let goals = (profile.weeklyGoals ?? []).following(weeklySessions, week: week) else { return }
        var changed = profile
        changed.weeklyGoals = goals
        try? save(changed)
    }

    func setWeeklySessions(_ count: Int) {
        UserDefaults.standard.set(count, forKey: Self.weeklySessionsKey)
        keepWeeklyGoal()
    }

    func streak() async -> Streak {
        let store = store, goals = profile.weeklyGoals ?? [], planned = weeklySessions, start = weekStart
        return await Task.detached { Self.streak(store, goals, planned, start) }.value
    }

    private nonisolated static func streak(_ store: FlexStore, _ goals: [WeeklyGoal], _ planned: Int, _ start: WeekStart) -> Streak {
        let days = ((try? store.trainedDays()) ?? [:]).flatMap { Array(repeating: $0.key, count: $0.value) }
        return Streak(sessionDays: days, goals: goals, planned: planned, start: start, today: LocalDay(.now, in: .current))
    }

    func dash() async -> DashData {
        let store = store, goals = profile.weeklyGoals ?? [], planned = weeklySessions, start = weekStart
        return await Task.detached {
            let today = LocalDay(.now, in: .current), loads = (try? store.dailyLoads()) ?? [:]
            var sets = (try? store.datedSets(from: today - MuscleStats.weeks * 7)) ?? []
            if DashData.showsTooMuch { sets += DashData.tooManySets(today) }
            return DashData(
                today: today, streak: Self.streak(store, goals, planned, start), last: (try? store.sessionSummaries(limit: 1))?.first,
                muscles: MuscleStats(
                    sets, lastTrained: (try? store.lastTrained()) ?? [:], today: today, now: .now
                ),
                loads: loads, load: TrainingLoad(loads: loads, today: today), workouts: ((try? store.trainedDays()) ?? [:]).values.reduce(0, +),
                kilograms: (try? store.totalKilograms()) ?? 0, lifts: (try? store.bestLifts()) ?? [], weights: (try? store.bodyWeights()) ?? []
            )
        }.value
    }

    func exerciseSets(_ id: UUID) async -> [ExerciseSet] {
        let store = store
        return await Task.detached { (try? store.exerciseSets(id)) ?? [] }.value
    }
}

extension LocalDay {
    /// Noon where the user is, so a chart never shows the day before.
    var chartDate: Date { Date(timeIntervalSince1970: Double(number) * 86_400 + 43_200 - Double(TimeZone.current.secondsFromGMT())) }
}

extension WeightUnit {
    /// "1.2M lb", "8,400 lb" or "185 lb"
    func text(kilograms: Double) -> String { "\(number(kilograms: kilograms)) \(rawValue)" }

    func number(kilograms: Double) -> String {
        let value = value(ofKilograms: kilograms)
        return value >= 100_000 ? value.formatted(.number.notation(.compactName).precision(.significantDigits(1...3))) : Int(value.rounded()).formatted()
    }
}
