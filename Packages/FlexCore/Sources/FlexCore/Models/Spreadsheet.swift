import Foundation

/// Workouts and body data as CSV files, for a spreadsheet (S44).
public enum Spreadsheet {
    /// One row for each set, oldest first.
    public static func sets(_ sessions: [Session]) -> String {
        var rows = [[
            "Date", "Start", "Workout", "Minutes", "Gym", "Block", "Exercise", "Equipment", "Set", "Set type",
            "Weight", "Weight unit", "Reps", "Left reps", "Seconds", "Meters", "RPE", "Rest seconds", "Set note", "Workout RPE", "Workout note",
            "Calories", "Watts",
        ]]
        for session in sessions.sorted(by: { $0.start < $1.start }) {
            let clock = Clock(session.timeZone)
            let minutes = session.activeSeconds.map { String(Int(($0 / 60).rounded())) } ?? ""
            for block in session.blocks {
                for exercise in block.exercises {
                    for (index, set) in exercise.sets.enumerated() {
                        rows.append([
                            clock.day(session.start), clock.time(session.start), session.name, minutes, session.gymName ?? "", block.type.title,
                            exercise.name, exercise.equipmentName ?? "", String(index + 1), set.type.title,
                            set.load?.total.text ?? "", set.load?.total.unit.rawValue ?? "", text(set.reps), text(set.leftReps), number(set.exactSeconds),
                            number(set.meters), number(set.rpe), text(set.restSeconds), set.note, number(session.rpe), session.notes,
                            text(set.calories), text(set.watts),
                        ])
                    }
                }
            }
        }
        return csv(rows)
    }

    /// Body weight and body fat, oldest first.
    public static func body(_ weights: [BodyWeight], _ fats: [BodyFat], timeZone: TimeZone) -> String {
        let clock = Clock(timeZone.identifier)
        let rows = weights.map { ($0.date, [clock.day($0.date), "Body weight", $0.weight.text, $0.weight.unit.rawValue]) }
            + fats.map { ($0.date, [clock.day($0.date), "Body fat", number($0.percent), "%"]) }
        return csv([["Date", "Measure", "Value", "Unit"]] + rows.sorted { $0.0 < $1.0 }.map(\.1))
    }

    private static func text(_ value: Int?) -> String { value.map(String.init) ?? "" }

    /// "8.5" or "400"
    private static func number(_ value: Double?) -> String {
        guard let value else { return "" }
        return value == value.rounded() ? String(Int(value)) : String(value)
    }

    /// Rows end as the CSV standard (RFC 4180) asks. The mark at the start makes Excel read accents correctly.
    private static func csv(_ rows: [[String]]) -> String {
        "\u{FEFF}" + rows.map { $0.map(cell).joined(separator: ",") }.joined(separator: "\r\n") + "\r\n"
    }

    static func cell(_ text: String) -> String {
        // A spreadsheet would run a note that starts like a formula.
        let safe = text.first.map { "=@+-\t\r".contains($0) } == true && Double(text) == nil ? "'" + text : text
        return safe.contains(where: { ",\"\r\n".contains($0) || $0.isNewline }) ? "\"" + safe.replacingOccurrences(of: "\"", with: "\"\"") + "\"" : safe
    }

    /// The date and time where the workout happened.
    private struct Clock {
        private var calendar = Calendar(identifier: .gregorian)

        init(_ timeZone: String) { calendar.timeZone = TimeZone(identifier: timeZone) ?? .gmt }

        func day(_ date: Date) -> String {
            let parts = calendar.dateComponents([.year, .month, .day], from: date)
            return "\(parts.year ?? 0)-\(two(parts.month))-\(two(parts.day))"
        }

        func time(_ date: Date) -> String {
            let parts = calendar.dateComponents([.hour, .minute], from: date)
            return "\(two(parts.hour)):\(two(parts.minute))"
        }

        private func two(_ value: Int?) -> String { (value ?? 0) < 10 ? "0\(value ?? 0)" : "\(value ?? 0)" }
    }
}
