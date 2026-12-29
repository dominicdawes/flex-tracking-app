import Foundation

/// A program while the user builds it (S53): a start, a number of weeks, and a
/// saved routine for each.
public struct ProgramDraft: Equatable, Identifiable, Sendable {
    public static let longest = 52

    public struct Week: Equatable, Identifiable, Sendable {
        public var id: UUID
        public var routineId: UUID?
        public var phase: PhaseType

        public init(id: UUID = UUID(), routineId: UUID? = nil, phase: PhaseType = .general) {
            self.id = id
            self.routineId = routineId
            self.phase = phase
        }
    }

    public var name: String
    public var details: String
    public var start: Date
    public var target: Date?
    public var isActive: Bool
    public private(set) var weeks: [Week]
    private let original: Program?
    public let id: UUID

    public var isNew: Bool { original == nil }

    /// Eight empty weeks.
    public init(start: Date, weeks: Int = 8) {
        (id, name, details, self.start, isActive, original) = (UUID(), "", "", start, true, nil)
        self.weeks = (0..<weeks).map { _ in Week() }
    }

    public init(editing program: Program, now: Date) {
        (id, name, details, start, target) = (program.id, program.name, program.details, program.startDate ?? now, program.targetDate)
        (original, isActive) = (program, program.isActive)
        weeks = program.phases.flatMap { phase in phase.weeks.map { Week(id: $0.id, routineId: $0.routineId, phase: phase.type) } }
    }

    /// New weeks repeat the last one.
    public mutating func setCount(_ count: Int) {
        let count = min(max(count, 1), Self.longest)
        while weeks.count > count { weeks.removeLast() }
        while weeks.count < count { weeks.append(Week(routineId: weeks.last?.routineId, phase: weeks.last?.phase ?? .general)) }
    }

    /// Fills several weeks at once. Numbers start at 1. Nil is a week off.
    public mutating func plan(_ numbers: some Collection<Int>, routineId: UUID?) {
        for index in weeks.indices where numbers.contains(index + 1) { weeks[index].routineId = routineId }
    }

    public mutating func plan(_ numbers: some Collection<Int>, phase: PhaseType) {
        for index in weeks.indices where numbers.contains(index + 1) { weeks[index].phase = phase }
    }

    /// The first day of a week. Numbers start at 1.
    public func start(ofWeek number: Int, calendar: Calendar = .current) -> Date { calendar.date(byAdding: .day, value: (number - 1) * 7, to: start) ?? start }

    /// Noon, so the day stays the same after a flight to another time zone.
    private static func noon(_ date: Date) -> Date { Calendar.current.date(bySettingHour: 12, minute: 0, second: 0, of: date) ?? date }

    /// The last day of the last week.
    public func end(calendar: Calendar = .current) -> Date { calendar.date(byAdding: .day, value: weeks.count * 7 - 1, to: start) ?? start }

    public var problem: String? {
        if name.allSatisfy(\.isWhitespace) { return "Give the program a name." }
        if weeks.allSatisfy({ $0.routineId == nil }) { return "Pick a routine for at least one week." }
        if let target, Calendar.current.startOfDay(for: target) < Calendar.current.startOfDay(for: start) { return "The target date is before the start." }
        return nil
    }

    /// Weeks in a row with the same phase become one phase.
    public var program: Program {
        var phases: [ProgramPhase] = []
        for (index, week) in weeks.enumerated() {
            let made = ProgramWeek(id: week.id, number: index + 1, routineId: week.routineId)
            if phases.last?.type == week.phase { phases[phases.count - 1].weeks.append(made) } else { phases.append(ProgramPhase(type: week.phase, weeks: [made])) }
        }
        var program = original ?? Program(id: id, name: name)
        program.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        (program.details, program.startDate, program.targetDate, program.phases) = (details, Self.noon(start), target.map(Self.noon), phases)
        program.isActive = isActive
        return program
    }
}

extension PhaseType {
    /// Nil when the user picked none.
    public var title: String? { self == .general ? nil : rawValue.capitalized }
}
