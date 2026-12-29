import Foundation

/// A CSV or TSV file, read by the CSV standard (RFC 4180). A damaged file is
/// refused as a whole, never read in part.
struct OldTable {
    let header: [String]
    /// With the line of the file that each row starts on, for messages.
    let rows: [(line: Int, cells: [String])]

    init(_ data: Data) throws {
        guard let text = Self.text(data) else { throw HistoryImport.ReadError.notATable }
        let first = text.prefix { !$0.isNewline }
        let separator = [Character(","), ";", "\t"].max { a, b in first.count { $0 == a } < first.count { $0 == b } } ?? ","
        guard first.contains(separator) else { throw HistoryImport.ReadError.notATable }
        var all = try Self.read(text, separator)
        guard !all.isEmpty else { throw HistoryImport.ReadError.notATable }
        header = all.removeFirst().cells
        let width = header.count
        rows = try all.compactMap { row in
            if row.cells.allSatisfy({ $0.allSatisfy(\.isWhitespace) }) { return nil }
            // Some apps leave out empty cells at the end, or add one.
            let cells = row.cells.count > width && row.cells[width...].allSatisfy(\.isEmpty) ? Array(row.cells.prefix(width)) : row.cells
            guard cells.count <= width else { throw HistoryImport.ReadError.badRow(row.line) }
            return (row.line, cells + Array(repeating: "", count: width - cells.count))
        }
    }

    private static func text(_ data: Data) -> String? {
        let mark = data.prefix(2)
        let isWide = mark == Data([0xFF, 0xFE]) || mark == Data([0xFE, 0xFF])
        guard var text = isWide ? String(data: data, encoding: .utf16) : String(data: data, encoding: .utf8) ?? String(data: data, encoding: .isoLatin1),
              !text.contains("\0")
        else { return nil }
        if text.first == "\u{FEFF}" { text.removeFirst() }
        return text
    }

    private static func read(_ text: String, _ separator: Character) throws -> [(line: Int, cells: [String])] {
        var rows: [(line: Int, cells: [String])] = [], cells: [String] = [], cell = ""
        var line = 1, start = 1, isQuoted = false, wasQuoted = false
        var place = text.startIndex
        func endCell() {
            cells.append(cell)
            (cell, wasQuoted) = ("", false)
        }
        while place < text.endIndex {
            let character = text[place]
            let next = text.index(after: place)
            if isQuoted {
                if character != "\"" {
                    cell.append(character)
                    if character.isNewline { line += 1 }
                } else if next < text.endIndex, text[next] == "\"" {
                    cell.append("\"")
                    place = text.index(after: next)
                    continue
                } else {
                    (isQuoted, wasQuoted) = (false, true)
                }
            } else if character == "\"", cell.allSatisfy(\.isWhitespace), !wasQuoted {
                (cell, isQuoted) = ("", true)
            } else if character == separator {
                endCell()
            } else if character.isNewline {
                endCell()
                rows.append((start, cells))
                cells = []
                line += 1
                start = line
            } else {
                cell.append(character)
            }
            place = next
        }
        guard !isQuoted else { throw HistoryImport.ReadError.badRow(start) } // cut off in the middle
        if !cell.isEmpty || !cells.isEmpty || wasQuoted {
            endCell()
            rows.append((start, cells))
        }
        return rows
    }
}

/// Reads the dates of other apps. Rows repeat theirs, so each text is read once.
struct OldDates {
    private let calendar: Calendar
    private let isDayFirst: Bool
    private var known: [String: (date: Date, hasTime: Bool)] = [:]
    private static let months = ["jan", "feb", "mar", "apr", "may", "jun", "jul", "aug", "sep", "oct", "nov", "dec"]

    /// "3/4/2026" can be March or April. A day above 12 anywhere in the file decides, or else the region.
    init(_ texts: some Sequence<String>, timeZone: TimeZone, isDayFirst usual: Bool) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        self.calendar = calendar
        var first = false, second = false
        for text in Set(texts) {
            let numbers = Self.numbers(text.prefix { !$0.isWhitespace && $0 != "," })
            guard numbers.count == 3, numbers[0] <= 31 else { continue }
            if numbers[0] > 12 { first = true }
            if numbers[1] > 12 { second = true }
        }
        isDayFirst = first == second ? usual : first
    }

    private static func numbers(_ text: Substring) -> [Int] {
        text.split(whereSeparator: { "/.-".contains($0) }).compactMap { Int($0) }
    }

    mutating func read(_ text: String) -> (date: Date, hasTime: Bool)? {
        if let date = known[text] { return date }
        guard let date = parse(text.trimmingCharacters(in: .whitespaces)) else { return nil }
        known[text] = date
        return date
    }

    private func parse(_ text: String) -> (date: Date, hasTime: Bool)? {
        // "2026-12-28T17:10:00Z" and "2026-12-28 17:10:00 +0000" become words.
        var words = text.replacingOccurrences(of: ",", with: " ").split(whereSeparator: \.isWhitespace).map(String.init)
        if let first = words.first, let mark = first.firstIndex(of: "T"), first.first?.isNumber == true, first.contains("-") {
            words[0] = String(first[..<mark])
            words.insert(String(first[first.index(after: mark)...]), at: 1)
        }
        var parts = DateComponents(), offset: Int?, isAfternoon: Bool?, plain: [Int] = []
        for var word in words {
            if ["am", "pm", "a.m.", "p.m."].contains(word.lowercased()) { isAfternoon = word.lowercased().hasPrefix("p"); continue }
            if word.contains(":") && !"+-".contains(word.first ?? "+") {
                for (ending, value) in [("am", false), ("pm", true)] where word.lowercased().hasSuffix(ending) {
                    isAfternoon = value
                    word.removeLast(2)
                }
                if word.hasSuffix("Z") { offset = 0; word.removeLast() }
                if let sign = word.lastIndex(where: { "+-".contains($0) }) {
                    offset = Self.offset(word[sign...])
                    word = String(word[..<sign])
                }
                let clock = word.split(separator: ":").map { Int($0.prefix { $0 != "." }) }
                guard clock.count >= 2, clock.allSatisfy({ $0 != nil }), let hour = clock[0], let minute = clock[1], hour < 24, minute < 60 else { return nil }
                (parts.hour, parts.minute, parts.second) = (hour, minute, clock.count > 2 ? clock[2] : 0)
            } else if parts.hour != nil, "+-".contains(word.first ?? " ") {
                offset = Self.offset(word[...])
            } else if let month = Self.months.firstIndex(where: { word.lowercased().hasPrefix($0) }) {
                parts.month = month + 1
            } else if let number = Int(word) {
                plain.append(number)
            } else {
                let numbers = Self.numbers(word[...])
                guard numbers.count == 3 else { continue } // a weekday
                if numbers[0] > 31 { (parts.year, parts.month, parts.day) = (numbers[0], numbers[1], numbers[2]) } else {
                    (parts.day, parts.month) = isDayFirst ? (numbers[0], numbers[1]) : (numbers[1], numbers[0])
                    parts.year = numbers[2] < 100 ? 2000 + numbers[2] : numbers[2]
                }
            }
        }
        // "28 Dec 2026" or "Dec 28 2026"
        if parts.month != nil, parts.year == nil, plain.count == 2 { (parts.day, parts.year) = (plain.min(), plain.max()) }
        guard let year = parts.year, (1970...2100).contains(year), let month = parts.month, (1...12).contains(month), let day = parts.day, (1...31).contains(day) else { return nil }
        if let isAfternoon, let hour = parts.hour { parts.hour = hour % 12 + (isAfternoon ? 12 : 0) }
        let hasTime = parts.hour != nil
        if !hasTime { parts.hour = 12 }
        var calendar = calendar
        if let offset, let zone = TimeZone(secondsFromGMT: offset) { calendar.timeZone = zone }
        guard let date = calendar.date(from: parts), calendar.component(.day, from: date) == day else { return nil } // no February 31
        return (date, hasTime)
    }

    private static func offset(_ text: Substring) -> Int? {
        let digits = text.dropFirst().filter(\.isNumber)
        guard digits.count == 4 || digits.count == 2, let hours = Int(digits.prefix(2)) else { return nil }
        let seconds = hours * 3_600 + (Int(digits.dropFirst(2)) ?? 0) * 60
        return text.first == "-" ? -seconds : seconds
    }
}
