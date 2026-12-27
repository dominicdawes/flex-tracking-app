import Foundation

public enum TrainingState: String, CaseIterable, Sendable {
    case buildingBaseline, overtrained, overtrainingRisk, detrained, peaking, rising, building
}

/// The past 7 days compared with the past 28, both as daily averages.
public struct TrainingLoad: Equatable, Sendable {
    public var state: TrainingState
    /// Nil when the past 28 days have no load.
    public var ratio: Double?

    /// `loads` holds the total session load of each day that had a session.
    public init(loads: [LocalDay: Double], today: LocalDay, settings: TrainingSettings = .init()) {
        let past = loads.filter { $0.key <= today }

        func total(_ window: Int, endingOn day: LocalDay) -> Double {
            (0..<window).reduce(0) { $0 + (past[day - $1] ?? 0) }
        }
        func ratio(on day: LocalDay) -> Double? {
            let long = total(settings.longWindow, endingOn: day)
            guard long > 0 else { return nil }
            let scale = Double(settings.longWindow) / Double(settings.shortWindow)
            return scale * total(settings.shortWindow, endingOn: day) / long
        }

        let current = ratio(on: today)
        self.ratio = current

        guard let first = past.keys.min(), let last = past.keys.max(),
              today - first + 1 >= settings.longWindow
        else {
            state = .buildingBaseline
            return
        }
        let isOvertrained = (0..<settings.overtrainedDays).allSatisfy {
            (ratio(on: today - $0) ?? 0) > settings.overtrainedRatio
        }
        // The PRD's rows, from top to bottom. The first match wins.
        if isOvertrained {
            state = .overtrained
        } else if let current, current > settings.riskRatio {
            state = .overtrainingRisk
        } else if (current ?? 0) < settings.detrainedRatio || today - last >= settings.detrainedDays {
            state = .detrained
        } else if let current, current < settings.peakingRatio,
                  total(settings.longWindow, endingOn: today) >= settings.peakingShareOfHigh
                    * (0..<settings.highWindow).map({ total(settings.longWindow, endingOn: today - $0) }).max()! {
            state = .peaking
        } else if let current, current >= settings.risingRatio {
            state = .rising
        } else {
            state = .building
        }
    }
}

extension Training {
    /// Weeks in a row with at least the planned number of sessions. The current
    /// week counts once it is met, and does not break the streak before it ends.
    public static func weeklyStreak(
        sessionDays: [LocalDay], plannedPerWeek: Int, today: LocalDay, firstWeekday: Int
    ) -> Int {
        guard plannedPerWeek > 0 else { return 0 }
        var counts: [LocalDay: Int] = [:]
        for day in sessionDays where day <= today {
            counts[day.weekStart(firstWeekday: firstWeekday), default: 0] += 1
        }
        var week = today.weekStart(firstWeekday: firstWeekday)
        var streak = 0
        if counts[week, default: 0] >= plannedPerWeek { streak = 1 }
        week = week - 7
        while counts[week, default: 0] >= plannedPerWeek {
            streak += 1
            week = week - 7
        }
        return streak
    }
}
