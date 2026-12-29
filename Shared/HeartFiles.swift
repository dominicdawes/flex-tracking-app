import FlexCore
import Foundation

/// The heart rates of each workout, one file each. They are Health data, so they
/// stay out of backups, exports and the database.
actor HeartFiles {
    static let shared = HeartFiles()

    private func folder() throws -> URL {
        var folder = URL.applicationSupportDirectory.appending(path: "Heart", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try folder.setResourceValues(values)
        return folder
    }

    private func file(_ id: UUID) throws -> URL { try folder().appending(path: "\(id.uuidString).json") }

    /// Losing one of these is not worth an alert in the middle of a set.
    func save(_ log: HeartLog) {
        try? JSONEncoder().encode(log).write(to: file(log.sessionId), options: .atomic)
    }

    func load(_ id: UUID) -> HeartLog? {
        (try? Data(contentsOf: file(id))).flatMap { try? JSONDecoder().decode(HeartLog.self, from: $0) }
    }

    func delete(_ id: UUID) {
        if let file = try? file(id) { try? FileManager.default.removeItem(at: file) }
    }

    /// Deletes the files of workouts that are gone. The files are listed first,
    /// so one that starts in the meantime keeps its own.
    func clean(keeping ids: @Sendable () throws -> Set<UUID>) {
        guard let folder = try? folder(),
              let files = try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil), !files.isEmpty,
              let kept = try? ids()
        else { return }
        for file in files {
            guard let id = UUID(uuidString: file.deletingPathExtension().lastPathComponent), !kept.contains(id) else { continue }
            try? FileManager.default.removeItem(at: file)
        }
    }
}
