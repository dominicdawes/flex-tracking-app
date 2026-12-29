import FlexCore
import FlexStore
import SwiftUI
import UniformTypeIdentifiers

/// Brings the history from another app: pick a file, check it, import, and undo (S8).
struct ImportView: View {
    @Environment(AppModel.self) private var model
    @State private var app = OldApp.hevy
    @State private var picksFile = false
    @State private var found: FoundHistory?
    @State private var batches: [ImportBatch] = []
    @State private var undoing: ImportBatch?
    @State private var work: String?
    @State private var error: String?

    var body: some View {
        List {
            Section {
                MenuPicker(title: "Old app", picked: app.title, selection: $app) {
                    ForEach(OldApp.allCases, id: \.self) { Text($0.title).tag($0) }
                }
                Text(app.help).foregroundStyle(Theme.textSecondary)
                Button("Choose a file", systemImage: "doc") { if isFree { picksFile = true } }.labelStyle(.wrapping).foregroundStyle(Theme.accentText)
            } footer: {
                Text("You see everything before it is saved. The file is read on this iPhone and goes nowhere else.").foregroundStyle(Theme.textSecondary)
            }
            .listRowBackground(Theme.surface)
            if !batches.isEmpty {
                Section {
                    ForEach(batches) { batch in
                        HStack(spacing: 12) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("\(batch.workouts) \(batch.workouts == 1 ? "workout" : "workouts") from \(batch.app == .other ? "a file" : batch.app.title)").foregroundStyle(Theme.text)
                                Text(batch.date.formatted(date: .abbreviated, time: .shortened)).font(.flexFootnote).foregroundStyle(Theme.textSecondary)
                            }
                            Spacer(minLength: 0)
                            Button("Undo") { if isFree { undoing = batch } }
                                .buttonStyle(.borderless)
                                .foregroundStyle(Theme.accentText)
                                .frame(minWidth: 44, minHeight: 44)
                                .accessibilityLabel("Undo the import of \(batch.workouts) workouts")
                        }
                    }
                } header: {
                    Text("Imported").foregroundStyle(Theme.textSecondary)
                }
                .listRowBackground(Theme.surface)
            }
        }
        .disabled(work != nil)
        .overlay {
            if let work { ProgressView(work).padding(24).background(Theme.surfaceRaised, in: .rect(cornerRadius: 16)) }
        }
        .flexList()
        .navigationTitle("Import")
        .navigationBarTitleDisplayMode(.inline)
        .fileImporter(isPresented: $picksFile, allowedContentTypes: [.commaSeparatedText, .tabSeparatedText, .plainText]) { result in
            switch result {
            case .success(let file): read(file)
            case .failure(let failure): error = failure.localizedDescription
            }
        }
        .sheet(item: $found) { found in
            ImportPreview(found: found) { batch in batches.insert(batch, at: 0) }
        }
        .confirmationDialog(
            "Undo this import?", isPresented: Binding(get: { undoing != nil }, set: { if !$0 { undoing = nil } }), titleVisibility: .visible, presenting: undoing
        ) { batch in
            Button("Remove \(batch.workouts) \(batch.workouts == 1 ? "workout" : "workouts")", role: .destructive) { undo(batch) }
        } message: { _ in
            Text("Changes you made to these workouts go too. Everything else stays.")
        }
        .errorAlert($error, title: "That did not work")
        .task {
            await load()
            if LaunchOptions.current.detail == .importPreview, LaunchOptions.current.usesDemoData, found == nil {
                read("Reading the file") { Data(HistoryImport.sample.utf8) }
            }
        }
    }

    /// The running workout reads the same library.
    private var isFree: Bool {
        if model.running != nil { error = "Finish your workout first." }
        return model.running == nil
    }

    private func load() async {
        let store = model.store
        batches = await Task.detached { (try? store.imports()) ?? [] }.value
    }

    private func read(_ file: URL) {
        read("Reading the file") {
            let isOpen = file.startAccessingSecurityScopedResource()
            defer { if isOpen { file.stopAccessingSecurityScopedResource() } }
            return try Data(contentsOf: file)
        }
    }

    private func read(_ title: String, _ data: @escaping @Sendable () throws -> Data) {
        let store = model.store
        run(title) { found = try await Task.detached { try FoundHistory(data(), store: store) }.value }
    }

    private func undo(_ batch: ImportBatch) {
        let model = model
        run("Removing the import") {
            try await model.undoImport(batch.id)
            await load()
        }
    }

    private func run(_ title: String, _ action: @escaping () async throws -> Void) {
        guard work == nil else { return }
        work = title
        Task {
            do { try await action() } catch { self.error = Self.text(error) }
            work = nil
        }
    }

    private static func text(_ error: any Error) -> String {
        switch error as? HistoryImport.ReadError {
        case .notATable: "This is not a CSV file with columns."
        case .missing(let columns): "The file has no column for \(columns.formatted(.list(type: .and)))."
        case .badRow(let line): "FLEX could not read line \(line). Nothing was imported, because the file may be damaged."
        case .empty: "There are no finished sets in this file."
        case nil: error.localizedDescription
        }
    }
}

/// A file that was read, with a FLEX exercise for each name.
struct FoundHistory: Identifiable, Sendable {
    let id = UUID()
    let file: HistoryImport
    /// The user's own exercises for names that FLEX does not know. They are only saved when they are used.
    let own: [String: Exercise]
    let matches: [String: Exercise]
    let close: [String: [Exercise]]
    /// Days that have a workout already, and the workouts of this file that are here.
    let busyDays: Set<LocalDay>
    let knownIds: Set<UUID>

    init(_ data: Data, store: FlexStore) throws {
        let isDayFirst = DateFormatter.dateFormat(fromTemplate: "dM", options: 0, locale: .current)?.first == "d"
        file = try HistoryImport(data, isDayFirst: isDayFirst)
        let matcher = ExerciseMatcher(try store.exercises(), remembered: try store.importPicks())
        var own: [String: Exercise] = [:], matches: [String: Exercise] = [:], close: [String: [Exercise]] = [:]
        for (name, _) in file.names {
            own[name] = ExerciseMatcher.newExercise(name)
            matches[name] = matcher.match(name)
            close[name] = matcher.close(to: name).filter { $0.id != matches[name]?.id }
        }
        (self.own, self.matches, self.close) = (own, matches, close)
        busyDays = Set(try store.trainedDays().keys)
        knownIds = try store.sessionIds()
    }
}

/// What will be added, the unit, and the exercise for each name.
private struct ImportPreview: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let found: FoundHistory
    let onImport: (ImportBatch) -> Void
    @State private var unit: WeightUnit
    /// Nil means an exercise of the user's own.
    @State private var picks: [String: Exercise]
    @State private var addsBusyDays = false
    @State private var picking: Name?
    @State private var totals: Totals?
    @State private var isWorking = false
    @State private var done: ImportBatch?
    @State private var error: String?

    private struct Name: Identifiable { let id: String }
    private struct Totals: Equatable, Sendable { var new = 0, known = 0, busy = 0, sets = 0, kilograms = 0.0 }
    private struct Reload: Equatable { let unit: WeightUnit, addsBusyDays: Bool }

    init(found: FoundHistory, onImport: @escaping (ImportBatch) -> Void) {
        self.found = found
        self.onImport = onImport
        _picks = State(initialValue: found.matches)
        _unit = State(initialValue: UserDefaults.standard.string(forKey: "weightUnit").flatMap(WeightUnit.init) ?? .lb)
    }

    var body: some View {
        NavigationStack {
            List {
                if let done { finished(done) } else { preview }
            }
            .disabled(isWorking)
            .overlay {
                if isWorking { ProgressView("Importing").padding(24).background(Theme.surfaceRaised, in: .rect(cornerRadius: 16)) }
            }
            .flexList()
            .navigationTitle(done == nil ? "Check the import" : "Imported")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if done == nil {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() }.disabled(isWorking) }
                    ToolbarItem(placement: .confirmationAction) { Button("Import", action: add).disabled(isWorking || (totals?.new ?? 0) == 0) }
                } else {
                    ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
                }
            }
        }
        .flexStyle()
        .interactiveDismissDisabled(isWorking)
        .sheet(item: $picking) { name in ExercisePicker { picks[name.id] = $0 } }
        .errorAlert($error)
        .task(id: Reload(unit: unit, addsBusyDays: addsBusyDays)) {
            let found = found, unit = unit, adds = addsBusyDays
            let counted = await Task.detached { Self.totals(found, unit: unit, addsBusyDays: adds) }.value
            if !Task.isCancelled { totals = counted }
        }
    }

    @ViewBuilder
    private var preview: some View {
        let file = found.file
        Section {
            LabeledContent("From", value: file.app == .other ? "A CSV file" : file.app.title)
            LabeledContent("Dates", value: "\(file.first.text(.long)) – \(file.last.text(.long))")
            if let totals {
                LabeledContent("Workouts to add", value: totals.new.formatted())
                LabeledContent("Sets", value: totals.sets.formatted())
                LabeledContent("Volume", value: "\(Int(unit.value(ofKilograms: totals.kilograms).rounded()).formatted()) \(unit.rawValue)")
                if totals.known > 0 { LabeledContent("Already in FLEX", value: totals.known.formatted()) }
            }
        } footer: {
            Text("Compare these with your old app before you import.").foregroundStyle(Theme.textSecondary)
        }
        .listRowBackground(Theme.surface)
        if file.needsUnit {
            Section {
                Picker("Weights are in", selection: $unit) {
                    Text("Pounds").tag(WeightUnit.lb)
                    Text("Kilograms").tag(WeightUnit.kg)
                }
            } footer: {
                Text("The file does not say. Pick the unit your old app used.").foregroundStyle(Theme.textSecondary)
            }
            .listRowBackground(Theme.surface)
        }
        if let totals, totals.busy > 0 {
            Section {
                Toggle("Add to days with a workout", isOn: $addsBusyDays).foregroundStyle(Theme.text)
            } footer: {
                Text("\(totals.busy) \(totals.busy == 1 ? "workout is" : "workouts are") on a day that already has one in FLEX. They stay out unless you turn this on.")
                    .foregroundStyle(Theme.textSecondary)
            }
            .listRowBackground(Theme.surface)
        }
        Section {
            // Names FLEX does not know come first, because they need a look.
            ForEach(names, id: \.self) { row($0) }
        } header: {
            Text("Exercises").foregroundStyle(Theme.textSecondary)
        } footer: {
            Text("A name FLEX does not know becomes your own exercise. FLEX remembers what you pick.").foregroundStyle(Theme.textSecondary)
        }
        .listRowBackground(Theme.surface)
    }

    private var names: [String] {
        let all = found.file.names.map(\.name)
        return all.filter { found.matches[$0] == nil } + all.filter { found.matches[$0] != nil }
    }

    private func row(_ name: String) -> some View {
        Menu {
            if let match = found.matches[name] { Button(match.name) { picks[name] = match } }
            ForEach(found.close[name] ?? []) { exercise in Button(exercise.name) { picks[name] = exercise } }
            Button("Other exercise", systemImage: "magnifyingglass") { picking = Name(id: name) }
            Button("Keep as my own", systemImage: "plus") { picks[name] = nil }
        } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(name).foregroundStyle(Theme.text)
                    Text(picks[name]?.name ?? "New, your own exercise").font(.flexFootnote).foregroundStyle(picks[name] == nil ? Theme.accentText : Theme.textSecondary)
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                Image(systemName: "chevron.up.chevron.down").font(.flexFootnote).foregroundStyle(Theme.textSecondary).accessibilityHidden(true)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(name)
        .accessibilityValue(picks[name]?.name ?? "New, your own exercise")
    }

    @ViewBuilder
    private func finished(_ batch: ImportBatch) -> some View {
        Section {
            LabeledContent("Workouts added", value: batch.workouts.formatted())
            if let totals { LabeledContent("Sets", value: totals.sets.formatted()) }
        } footer: {
            Text("They are in Logs, and count in your charts and streak. You can undo this later under Import.").foregroundStyle(Theme.textSecondary)
        }
        .listRowBackground(Theme.surface)
        Section {
            Button("Undo this import") { undo(batch) }.foregroundStyle(Theme.errorText)
        }
        .listRowBackground(Theme.surface)
    }

    // MARK: Work, away from the main thread

    private nonisolated static func chosen(_ sessions: [Session], _ found: FoundHistory, _ addsBusyDays: Bool) -> [Session] {
        sessions.filter { !found.knownIds.contains($0.id) && (addsBusyDays || !found.busyDays.contains($0.localDay)) }
    }

    private nonisolated static func totals(_ found: FoundHistory, unit: WeightUnit, addsBusyDays: Bool) -> Totals {
        let all = found.file.sessions(unit: unit, exercises: [:]), new = chosen(all, found, addsBusyDays)
        var totals = Totals(new: new.count)
        totals.known = all.count { found.knownIds.contains($0.id) }
        totals.busy = all.count { !found.knownIds.contains($0.id) && found.busyDays.contains($0.localDay) }
        totals.sets = new.reduce(0) { $0 + $1.allSets.count }
        totals.kilograms = new.reduce(0) { $0 + $1.workingSets.reduce(0) { $0 + $1.volume } }
        return totals
    }

    private func add() {
        guard !isWorking else { return }
        isWorking = true
        let found = found, unit = unit, adds = addsBusyDays, picks = picks, model = model
        Task {
            do {
                let exercises = found.own.merging(picks) { _, picked in picked }
                let sessions = await Task.detached { Self.chosen(found.file.sessions(unit: unit, exercises: exercises), found, adds) }.value
                let own = found.own.filter { picks[$0.key] == nil }.map(\.value)
                if let batch = try await model.importHistory(sessions, from: found.file.app, exercises: own, picks: exercises.mapValues(\.id)) {
                    done = batch
                    onImport(batch)
                }
            } catch {
                self.error = error.localizedDescription
            }
            isWorking = false
        }
    }

    private func undo(_ batch: ImportBatch) {
        guard !isWorking else { return }
        isWorking = true
        let model = model
        Task {
            do {
                try await model.undoImport(batch.id)
                dismiss()
            } catch {
                self.error = error.localizedDescription
                isWorking = false
            }
        }
    }
}
