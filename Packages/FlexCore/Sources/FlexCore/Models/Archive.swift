import Foundation

/// Everything FLEX stores, in one JSON file.
public struct Archive: Codable, Equatable, Sendable {
    public static let currentVersion = 5

    public var formatVersion = Archive.currentVersion
    public var exercises: [Exercise] = []
    public var equipment: [Equipment] = []
    public var workouts: [Workout] = []
    public var routines: [Routine] = []
    public var programs: [Program] = []
    public var sessions: [Session] = []
    public var bodyWeights: [BodyWeight] = []
    public var bodyFats: [BodyFat] = []
    public var gyms: [Gym] = []
    public var gymMachines: [GymMachine] = []
    public var profile = Profile()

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
        var current = data
        if header.formatVersion < 2 { current = try Self.upgradedFromVersion1(current) }
        if header.formatVersion < 3 { current = try Self.upgradedFromVersion2(current) }
        // Versions 4 and 5 only added optional fields and new muscles, which older files leave out.
        self = try decoder.decode(Archive.self, from: current)
        formatVersion = Self.currentVersion
    }

    /// Fills in what version 1 files lack, the same way the database does.
    private static func upgradedFromVersion1(_ data: Data) throws -> Data {
        typealias Object = [String: Any]
        guard var file = try JSONSerialization.jsonObject(with: data) as? Object else { throw ReadError.notAnArchive }
        func fill(_ key: String, _ change: (inout Object) -> Void) {
            file[key] = (file[key] as? [Object] ?? []).map { item in
                var item = item
                change(&item)
                return item
            }
        }
        fill("exercises") { $0["createdBy"] = $0["isCustom"] as? Bool == false ? "flex" : "user" }
        for key in ["workouts", "routines", "programs"] {
            fill(key) { $0.merge(["createdBy": "user", "visibility": "private"]) { old, _ in old } }
        }
        fill("workouts") { $0["type"] = "lifting" }
        fill("routines") { $0["details"] = "" }
        fill("programs") { $0.merge(["details": "", "isActive": false]) { old, _ in old } }
        for key in ["bodyFats", "gyms", "gymMachines"] { file[key] = [Object]() }
        file["profile"] = ["name": "", "goals": [String]()] as Object
        file["formatVersion"] = 2
        return try JSONSerialization.data(withJSONObject: file)
    }

    /// Version 3 added block options and a target in words.
    private static func upgradedFromVersion2(_ data: Data) throws -> Data {
        typealias Object = [String: Any]
        guard var file = try JSONSerialization.jsonObject(with: data) as? Object else { throw ReadError.notAnArchive }
        func map(_ parent: Object, _ key: String, _ change: (Object) -> Object) -> Object {
            var parent = parent
            parent[key] = (parent[key] as? [Object] ?? []).map(change)
            return parent
        }
        for key in ["workouts", "sessions"] {
            file = map(file, key) { plan in
                map(plan, "blocks") { block in
                    var block = map(block, "exercises") { $0.merging(["goal": ""]) { old, _ in old } }
                    block["options"] = ["order": "rotating", "shuffle": "off"]
                    return block
                }
            }
        }
        file["formatVersion"] = 3
        return try JSONSerialization.data(withJSONObject: file)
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
