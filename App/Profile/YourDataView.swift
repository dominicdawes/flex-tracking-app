import FlexCore
import FlexStore
import SwiftUI
import UniformTypeIdentifiers

/// Export, restore and erase, all without an account (N6, S44).
struct YourDataView: View {
    @Environment(AppModel.self) private var model
    /// Closes Profile, once everything is gone.
    let onErase: () -> Void
    @State private var work: String?
    @State private var shared: SharedExport?
    @State private var picksFile = false
    @State private var backup: Backup?
    @State private var asksToErase = false
    @State private var message: String?
    @State private var error: String?

    private struct Backup {
        let archive: Archive
        /// "214 workouts, up to December 22, 2026"
        let summary: String
    }

    var body: some View {
        Form {
            Section {
                button("Everything", "arrow.up.doc", .everything)
                button("Workouts as a spreadsheet", "tablecells", .sets)
                button("Body weight and body fat as a spreadsheet", "tablecells", .body)
            } header: {
                Text("Export").foregroundStyle(Theme.textSecondary)
            } footer: {
                Text("Everything is one JSON file that FLEX can restore. Spreadsheets are CSV files for Numbers, Excel or Google Sheets. Heart rates are Health data, so they stay out of every file.")
                    .foregroundStyle(Theme.textSecondary)
            }
            .listRowBackground(Theme.surface)
            Section {
                Button("Restore from a file", systemImage: "arrow.down.doc") { picksFile = true }
            } footer: {
                Text("Puts back everything from a FLEX export. It replaces what is on this iPhone now.").foregroundStyle(Theme.textSecondary)
            }
            .listRowBackground(Theme.surface)
            Section {
                Button("Erase all data", systemImage: "trash", role: .destructive) { asksToErase = true }.foregroundStyle(Theme.errorText)
            } footer: {
                Text(model.running == nil ? "Deletes your workouts, plans, body data and settings from this iPhone. Your Watch clears its copy the next time they connect. Workouts in Apple Health stay there."
                    : "Finish your workout first, then you can restore or erase.").foregroundStyle(Theme.textSecondary)
            }
            .listRowBackground(Theme.surface)
        }
        .labelStyle(.wrapping)
        .foregroundStyle(Theme.text)
        .disabled(work != nil)
        .overlay {
            if let work { ProgressView(work).padding(24).background(Theme.surfaceRaised, in: .rect(cornerRadius: 16)) }
        }
        .flexList()
        .navigationTitle("Your data")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $shared, onDismiss: Export.clean) { ShareSheet(file: $0.file) }
        .fileImporter(isPresented: $picksFile, allowedContentTypes: [.json]) { result in
            switch result {
            case .success(let file): read(file)
            case .failure(let failure): error = failure.localizedDescription
            }
        }
        .confirmationDialog(
            "Replace everything on this iPhone?", isPresented: Binding(get: { backup != nil }, set: { if !$0 { backup = nil } }),
            titleVisibility: .visible, presenting: backup
        ) { backup in
            Button("Replace with this backup", role: .destructive) { restore(backup) }
        } message: { backup in
            Text("The file has \(backup.summary). What is on this iPhone now is deleted.")
        }
        .confirmationDialog("Erase all data?", isPresented: $asksToErase, titleVisibility: .visible) {
            Button("Erase everything", role: .destructive, action: erase)
            Button("Export everything first") { export(.everything) }
        } message: {
            Text("You cannot undo this. Without an export, your history is gone for good.")
        }
        .alert(message ?? "", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) { Button("OK", role: .cancel) {} }
        .errorAlert($error, title: "That did not work")
        .onDisappear(perform: Export.clean)
    }

    private func button(_ title: String, _ symbol: String, _ kind: Export.Kind) -> some View {
        Button(title, systemImage: symbol) { export(kind) }
            .accessibilityLabel("Export \(title.lowercased())")
    }

    /// Nothing here may change while a workout runs.
    private var isFree: Bool {
        if model.running != nil { error = "Finish your workout first." }
        return model.running == nil
    }

    private func run(_ title: String, _ action: @escaping () async throws -> Void) {
        guard work == nil else { return }
        work = title
        Task {
            do { try await action() } catch { self.error = Self.text(error) }
            work = nil
        }
    }

    private func export(_ kind: Export.Kind) {
        let store = model.store
        run("Making your file") { shared = SharedExport(file: try await Task.detached { try Export.write(kind, from: store) }.value) }
    }

    private func read(_ file: URL) {
        guard isFree else { return }
        run("Reading the file") {
            backup = try await Task.detached {
                let isOpen = file.startAccessingSecurityScopedResource()
                defer { if isOpen { file.stopAccessingSecurityScopedResource() } }
                let archive = try Archive(data: Data(contentsOf: file)), done = archive.sessions.filter { $0.end != nil }
                let last = done.map(\.start).max().map { ", up to \($0.formatted(date: .long, time: .omitted))" } ?? ""
                return Backup(archive: archive, summary: "\(done.count) \(done.count == 1 ? "workout" : "workouts")\(last)")
            }.value
        }
    }

    private func restore(_ backup: Backup) {
        guard isFree else { return }
        let store = model.store, model = model
        run("Restoring") {
            try await Task.detached { try store.restore(backup.archive) }.value
            try await model.reload()
            message = "Your backup is restored."
        }
    }

    private func erase() {
        guard isFree else { return }
        let model = model
        run("Erasing") {
            Export.clean()
            try await model.eraseAll()
            onErase()
        }
    }

    private static func text(_ error: any Error) -> String {
        switch error as? Archive.ReadError {
        case .notAnArchive: "This file is not a FLEX export."
        case .tooNew: "This file comes from a newer version of FLEX. Update FLEX, then try again."
        case nil: error.localizedDescription
        }
    }
}

struct SharedExport: Identifiable {
    let file: URL
    var id: URL { file }
}

/// Files made for sharing. They live in a temporary folder, only until the sheet closes.
enum Export {
    enum Kind: Sendable { case everything, sets, body }

    private static var folder: URL { FileManager.default.temporaryDirectory.appending(path: "Export", directoryHint: .isDirectory) }

    static func write(_ kind: Kind, from store: FlexStore) throws -> URL {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let day = Date.now.formatted(.iso8601.year().month().day())
        let archive = try store.exportArchive()
        let (name, data) = switch kind {
        case .everything: ("FLEX backup \(day).json", try archive.encoded())
        case .sets: ("FLEX workouts \(day).csv", Data(Spreadsheet.sets(archive.sessions.filter { $0.end != nil }).utf8))
        case .body: ("FLEX body \(day).csv", Data(Spreadsheet.body(archive.bodyWeights, archive.bodyFats, timeZone: .current).utf8))
        }
        let file = folder.appending(path: name)
        try data.write(to: file, options: [.atomic, .completeFileProtection])
        return file
    }

    static func clean() { try? FileManager.default.removeItem(at: folder) }
}

/// Apple's share sheet: AirDrop, Files, Mail and other apps.
private struct ShareSheet: UIViewControllerRepresentable {
    let file: URL

    func makeUIViewController(context: Context) -> UIActivityViewController { UIActivityViewController(activityItems: [file], applicationActivities: nil) }
    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}
