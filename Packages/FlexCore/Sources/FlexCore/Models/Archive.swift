import Foundation

/// Everything FLEX stores, in one JSON file.
public struct Archive: Codable, Equatable, Sendable {
    public static let currentVersion = 1

    public var formatVersion = Archive.currentVersion
    public var exercises: [Exercise] = []
    public var equipment: [Equipment] = []
    public var workouts: [Workout] = []
    public var routines: [Routine] = []
    public var programs: [Program] = []
    public var sessions: [Session] = []
    public var bodyWeights: [BodyWeight] = []

    public init() {}

    public enum ReadError: Error, Equatable {
        case notAnArchive
        /// The file comes from a later version of FLEX.
        case tooNew(Int)
    }

    public func encoded() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        encoder.dateEncodingStrategy = .custom { date, encoder in
            var container = encoder.singleValueContainer()
            try container.encode(date.milliseconds)
        }
        return try encoder.encode(self)
    }

    public init(data: Data) throws {
        struct Header: Decodable { var formatVersion: Int }
        let decoder = JSONDecoder()
        guard let header = try? decoder.decode(Header.self, from: data), header.formatVersion >= 1 else {
            throw ReadError.notAnArchive
        }
        guard header.formatVersion <= Self.currentVersion else {
            throw ReadError.tooNew(header.formatVersion)
        }
        decoder.dateDecodingStrategy = .custom { decoder in
            Date(milliseconds: try decoder.singleValueContainer().decode(Int64.self))
        }
        self = try decoder.decode(Archive.self, from: data)
    }
}

/// Dates are stored and exported as whole milliseconds, so copies are exact.
extension Date {
    public var milliseconds: Int64 {
        Int64((timeIntervalSince1970 * 1000).rounded())
    }

    public init(milliseconds: Int64) {
        self.init(timeIntervalSince1970: Double(milliseconds) / 1000)
    }
}
