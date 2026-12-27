import GRDB

/// Milestone 0 only proves that GRDB builds and links everywhere.
/// The database and its migrations arrive in Milestone 1.
public enum FlexStore {
    public static func sqliteVersion() throws -> String {
        try DatabaseQueue().read { db in
            try String.fetchOne(db, sql: "SELECT sqlite_version()") ?? ""
        }
    }
}
