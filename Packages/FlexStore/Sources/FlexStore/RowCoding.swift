import FlexCore
import Foundation
import GRDB

extension Database {
    func insert(_ table: String, _ values: KeyValuePairs<String, (any DatabaseValueConvertible)?>) throws {
        let columns = values.map(\.key).joined(separator: ", ")
        let marks = values.map { _ in "?" }.joined(separator: ", ")
        try cachedStatement(sql: "INSERT INTO \(table) (\(columns)) VALUES (\(marks))")
            .execute(arguments: StatementArguments(values.map(\.value)))
    }

    /// Inserts or updates in place, so rows that point here are left alone.
    func upsert(_ table: String, _ values: KeyValuePairs<String, (any DatabaseValueConvertible)?>) throws {
        let columns = values.map(\.key)
        let marks = columns.map { _ in "?" }.joined(separator: ", ")
        let updates = columns.filter { $0 != "id" }.map { "\($0) = excluded.\($0)" }.joined(separator: ", ")
        try cachedStatement(sql: """
            INSERT INTO \(table) (\(columns.joined(separator: ", "))) VALUES (\(marks))
            ON CONFLICT(id) DO UPDATE SET \(updates)
            """).execute(arguments: StatementArguments(values.map(\.value)))
    }

    /// Reads child rows and groups them by the UUID of their parent.
    func children<Child>(
        _ sql: String, _ arguments: StatementArguments = [], of parent: String, _ make: (Row) throws -> Child
    ) throws -> [UUID: [Child]] {
        var groups: [UUID: [Child]] = [:]
        let rows = try Row.fetchCursor(self, sql: sql, arguments: arguments)
        while let row = try rows.next() {
            groups[row[parent] as UUID, default: []].append(try make(row))
        }
        return groups
    }
}

/// Leaves room between neighbors, so a drag changes one row.
func position(_ index: Int) -> Int { (index + 1) * 1024 }

struct UnknownValue: Error {
    var column: String
    var value: String
}

extension Row {
    /// Reads a stored case. An unknown one is an error, never a silent default.
    func value<T: RawRepresentable>(_ column: String, as type: T.Type = T.self) throws -> T where T.RawValue == String {
        let raw: String = self[column]
        guard let value = T(rawValue: raw) else { throw UnknownValue(column: column, value: raw) }
        return value
    }

    func optional<T: RawRepresentable>(_ column: String, as type: T.Type = T.self) throws -> T? where T.RawValue == String {
        (self[column] as String?) == nil ? nil : try value(column)
    }

    func date(_ column: String) -> Date? {
        (self[column] as Int64?).map(Date.init(milliseconds:))
    }

    func weight(_ column: String) throws -> Weight? {
        guard let hundredths = self[column] as Int? else { return nil }
        return Weight(hundredths: hundredths, unit: try value("unit"))
    }
}

/// Small lists that are only ever read whole are stored as JSON in one column.
enum JSONColumn {
    static func text(_ value: some Encodable) throws -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        encoder.dateEncodingStrategy = .custom { date, encoder in
            var container = encoder.singleValueContainer()
            try container.encode(date.milliseconds)
        }
        return String(decoding: try encoder.encode(value), as: UTF8.self)
    }

    static func value<T: Decodable>(_ text: String, as type: T.Type = T.self) throws -> T {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            Date(milliseconds: try decoder.singleValueContainer().decode(Int64.self))
        }
        return try decoder.decode(T.self, from: Data(text.utf8))
    }

    /// `[]` is by far the most common value, so skip the decoder for it.
    static func list<T: Codable>(_ text: String) throws -> [T] {
        text == "[]" ? [] : try value(text)
    }

    static func optionsText(_ options: BlockOptions) throws -> String? {
        options == BlockOptions() ? nil : try text(options)
    }

    static func options(_ text: String?) throws -> BlockOptions {
        try text.map { try value($0) } ?? BlockOptions()
    }

    static func listText<T: Codable>(_ list: [T]) throws -> String {
        list.isEmpty ? "[]" : try text(list)
    }
}
