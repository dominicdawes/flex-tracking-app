import Foundation

/// One line of a plan's split: "Mon  Upper heavy", or a day of rest (S67).
public struct SplitDay: Hashable, Identifiable, Sendable {
    public let id: Int
    /// "Mon", or "Day 1" in a routine without fixed days.
    public let day: String
    /// Said by VoiceOver: "Monday".
    public let spokenDay: String
    /// Nil on a day of full rest.
    public let plan: String?
    public var isNext = false
}

extension Routine {
    /// The whole week with its rest days, or the order when no day is fixed.
    public func split(_ names: [UUID: String], from start: WeekStart = .sunday, next: UUID? = nil) -> [SplitDay] {
        func name(_ day: RoutineDay) -> String { day.workoutId.map { names[$0] ?? "Pick a workout" } ?? "Active rest" }
        guard !isRotation else {
            let place = next.flatMap { next in days.firstIndex { $0.workoutId == next } }
            return days.enumerated().map { SplitDay(id: $0, day: "Day \($0 + 1)", spokenDay: "Day \($0 + 1)", plan: name($1), isNext: $0 == place) }
        }
        return week(from: start).enumerated().map { index, slot in
            let day = Weekday.name(slot.weekday)
            return SplitDay(id: index, day: String(day.prefix(3)), spokenDay: day, plan: slot.isFullRest ? nil : slot.days.map(name).joined(separator: ", "))
        }
    }
}

/// Weeks in a row with the same phase and routine (S67).
public struct PhaseSpan: Hashable, Identifiable, Sendable {
    public let type: PhaseType
    public let routineId: UUID?
    public let first: Int
    public var last: Int

    public var id: Int { first }
    /// "Week 4" or "Weeks 1 to 3"
    public var weeks: String { first == last ? "Week \(first)" : "Weeks \(first) to \(last)" }
}

extension Program {
    public var spans: [PhaseSpan] {
        var spans: [PhaseSpan] = [], number = 0
        for phase in phases {
            for week in phase.weeks {
                number += 1
                if let last = spans.last, last.type == phase.type, last.routineId == week.routineId {
                    spans[spans.count - 1].last = number
                } else {
                    spans.append(PhaseSpan(type: phase.type, routineId: week.routineId, first: number, last: number))
                }
            }
        }
        return spans
    }
}
