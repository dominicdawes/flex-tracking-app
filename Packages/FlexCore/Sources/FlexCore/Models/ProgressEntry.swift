import Foundation

/// A progress picture, or a sprint time with or without one (C7).
public struct ProgressEntry: Codable, Equatable, Identifiable, Sendable {
    public enum Kind: String, Codable, CaseIterable, Sendable {
        case physique, dunk, sprint

        public var title: String {
            switch self {
            case .physique: "Physique"
            case .dunk: "Dunk"
            case .sprint: "Sprint"
            }
        }
    }

    /// Distances that athletes are timed over.
    public enum Distance: String, Codable, CaseIterable, Sendable {
        case yards10 = "10yd", yards20 = "20yd", yards40 = "40yd", yards60 = "60yd", yards100 = "100yd"
        case meters30 = "30m", meters60 = "60m", meters100 = "100m", meters200 = "200m", meters400 = "400m"

        /// "40 yd"
        public var title: String {
            let digits = rawValue.prefix(while: \.isNumber)
            return "\(digits) \(rawValue.dropFirst(digits.count))"
        }
    }

    public struct Sprint: Codable, Equatable, Sendable {
        public var distance: Distance
        /// Hundredths of a second.
        public var time: Int

        public init(distance: Distance, time: Int) {
            self.distance = distance
            self.time = time
        }

        /// "4.52 s" or "1:02.30"
        public var timeText: String {
            let (minutes, rest) = (time / 6_000, time % 6_000)
            let seconds = "\(rest / 100).\(rest % 100 < 10 ? "0" : "")\(rest % 100)"
            return minutes == 0 ? "\(seconds) s" : "\(minutes):\(rest < 1_000 ? "0" : "")\(seconds)"
        }

        /// Reads "4.52", "4,5" or "1:02.3". Nil for anything else, and for ten minutes or more.
        public static func time(from text: String) -> Int? {
            let parts = text.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".").split(separator: ":", omittingEmptySubsequences: false)
            guard parts.count <= 2, let last = parts.last, let seconds = hundredths(last) else { return nil }
            guard parts.count == 2 else { return (1..<60_000).contains(seconds) ? seconds : nil }
            guard let minutes = Int(parts[0]), (0..<10).contains(minutes), seconds < 6_000 else { return nil }
            let time = minutes * 6_000 + seconds
            return time > 0 ? time : nil
        }

        private static func hundredths(_ text: Substring) -> Int? {
            let parts = text.split(separator: ".", omittingEmptySubsequences: false)
            guard parts.count <= 2, parts.allSatisfy({ $0.allSatisfy { ("0"..."9").contains($0) } }),
                  !parts[0].isEmpty, parts[0].count <= 3, let whole = Int(parts[0]) else { return nil }
            guard parts.count == 2 else { return whole * 100 }
            guard (1...2).contains(parts[1].count), let rest = Int(parts[1]) else { return nil }
            return whole * 100 + (parts[1].count == 1 ? rest * 10 : rest)
        }
    }

    public var id: UUID
    public var date: Date
    public var kind: Kind
    public var note: String
    /// Only for a sprint.
    public var sprint: Sprint?
    /// A small JPEG for lists. Nil when there is no picture.
    public var thumbnail: Data?

    public init(id: UUID = UUID(), date: Date, kind: Kind, note: String = "", sprint: Sprint? = nil, thumbnail: Data? = nil) {
        self.id = id
        self.date = date
        self.kind = kind
        self.note = note
        self.sprint = sprint
        self.thumbnail = thumbnail
    }

    /// The fastest time at each distance. The first one keeps the record in a tie.
    public static func fastest(in entries: [ProgressEntry]) -> Set<UUID> {
        var best: [Distance: (time: Int, date: Date, id: UUID)] = [:]
        for entry in entries {
            guard let sprint = entry.sprint else { continue }
            if let old = best[sprint.distance], (old.time, old.date) <= (sprint.time, entry.date) { continue }
            best[sprint.distance] = (sprint.time, entry.date, entry.id)
        }
        return Set(best.values.map(\.id))
    }

    /// "12 weeks apart", between two pictures.
    public static func timeApart(_ a: Date, _ b: Date, timeZone: TimeZone) -> String {
        let days = abs(LocalDay(a, in: timeZone) - LocalDay(b, in: timeZone))
        switch days {
        case 0: return "Same day"
        case 1: return "1 day apart"
        case ..<14: return "\(days) days apart"
        default: return "\(days / 7) weeks apart"
        }
    }

    /// When a photo was taken, from its own data, such as "2026:06:08 20:13:05".
    public static func dateTaken(_ text: String, timeZone: TimeZone) -> Date? {
        let parts = text.split(whereSeparator: { $0 == ":" || $0 == " " }).compactMap { Int($0) }
        guard parts.count == 6, parts[0] > 1900, (1...12).contains(parts[1]), (1...31).contains(parts[2]) else { return nil }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2], hour: parts[3], minute: parts[4], second: parts[5]))
    }
}

/// An entry with its full picture, for one export file.
public struct ProgressRecord: Codable, Equatable, Sendable {
    public var entry: ProgressEntry
    public var picture: Data?

    public init(entry: ProgressEntry, picture: Data? = nil) {
        self.entry = entry
        self.picture = picture
    }
}
