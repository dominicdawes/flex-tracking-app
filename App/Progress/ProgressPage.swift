import FlexCore
import SwiftUI

enum ProgressRoute: Hashable { case all, entry(UUID), compare(ProgressEntry.Kind) }

extension View {
    func progressPages() -> some View {
        navigationDestination(for: ProgressRoute.self) { route in
            switch route {
            case .all: ProgressPage()
            case .entry(let id): ProgressEntryPage(id: id)
            case .compare(let kind): ComparePage(kind: kind)
            }
        }
    }
}

/// Physique, dunks and sprint times on a timeline, newest first (C7).
struct ProgressPage: View {
    @Environment(AppModel.self) private var model
    @State private var entries: [ProgressEntry]?
    @State private var kind = ProgressEntry.Kind.physique
    @State private var rows: [Row] = []
    @State private var adds = LaunchOptions.current.detail == .progressNew
    @State private var error: String?

    private struct Row: Identifiable {
        let entry: ProgressEntry
        let title: String
        let detail: String
        var id: UUID { entry.id }
    }

    var body: some View {
        List {
            Section {
                Picker("Show", selection: $kind) {
                    ForEach(ProgressEntry.Kind.allCases, id: \.self) { Text($0.title) }
                }
                .pickerStyle(.segmented)
                .listRowInsets(EdgeInsets())
            }
            .listRowBackground(Color.clear)
            if rows.count(where: { $0.entry.thumbnail != nil }) > 1 {
                Section { NavigationLink("Compare before and after", value: ProgressRoute.compare(kind)) }
                    .listRowBackground(Theme.surface)
            }
            Section {
                ForEach(rows) { row in
                    NavigationLink(value: ProgressRoute.entry(row.id)) {
                        HStack(spacing: 16) {
                            if let data = row.entry.thumbnail { SmallPicture(data: data) }
                            VStack(alignment: .leading, spacing: 4) {
                                Text(row.title).font(.flexHeadline).foregroundStyle(Theme.text)
                                if !row.detail.isEmpty { Text(row.detail).font(.flexSubheadline).foregroundStyle(Theme.textSecondary) }
                            }
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
            } footer: {
                if entries != nil {
                    Text(rows.isEmpty ? empty : "Pictures stay in FLEX on this iPhone, without their location. An export of everything includes them.")
                        .foregroundStyle(Theme.textSecondary)
                }
            }
            .listRowBackground(Theme.surface)
        }
        .flexList()
        .screenBackground { Button(kind == .sprint ? "Add a time" : "Add a picture") { adds = true }.buttonStyle(PrimaryButtonStyle()).padding(16) }
        .navigationTitle("Progress pictures")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .onChange(of: kind) { fill() }
        .sheet(isPresented: $adds) { ProgressEditor(kind: kind) { await load() } }
        .errorAlert($error, title: "That could not be opened")
    }

    private var empty: String {
        switch kind {
        case .physique: "Add a picture every few weeks, in the same light and pose. Then compare any two."
        case .dunk: "Add a picture of each attempt, and see how high you have come."
        case .sprint: "Add a time for a distance such as 40 yd or 100 m. A picture is optional."
        }
    }

    private func load() async {
        do {
            entries = try await model.progress()
            fill()
        } catch { self.error = error.localizedDescription }
    }

    private func fill() {
        let shown = (entries ?? []).filter { $0.kind == kind }, fastest = ProgressEntry.fastest(in: shown)
        rows = shown.map { entry in
            let day = entry.date.formatted(date: .abbreviated, time: .omitted)
            guard let sprint = entry.sprint else { return Row(entry: entry, title: day, detail: entry.note) }
            let parts = [fastest.contains(entry.id) ? "Fastest" : "", day, entry.note]
            return Row(entry: entry, title: "\(sprint.distance.title) in \(sprint.timeText)", detail: parts.filter { !$0.isEmpty }.joined(separator: " · "))
        }
    }
}

private struct SmallPicture: View {
    let data: Data
    @State private var image: UIImage?

    var body: some View {
        Theme.surfaceRaised
            .overlay { if let image { Image(uiImage: image).resizable().scaledToFill() } }
            .frame(width: 72, height: 96)
            .clipShape(.rect(cornerRadius: 12))
            .accessibilityHidden(true)
            .task(id: data) { image = await ProgressPhoto.image(data) }
    }
}

/// One picture or time, large.
private struct ProgressEntryPage: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let id: UUID
    @State private var entry: ProgressEntry?
    @State private var image: UIImage?
    @State private var edits = false
    @State private var asksToDelete = false
    @State private var error: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if let image {
                    Image(uiImage: image).resizable().scaledToFit().clipShape(.rect(cornerRadius: 24))
                        .accessibilityLabel("Progress picture")
                }
                if let entry {
                    VStack(alignment: .leading, spacing: 8) {
                        if let sprint = entry.sprint { Text("\(sprint.distance.title) in \(sprint.timeText)").font(.flexHeadline).foregroundStyle(Theme.text) }
                        Text(entry.date.formatted(date: .long, time: .omitted)).font(.flexHeadline).foregroundStyle(Theme.text)
                        if !entry.note.isEmpty { Text(entry.note).foregroundStyle(Theme.textSecondary) }
                    }
                    .card()
                    Button("Delete") { asksToDelete = true }.buttonStyle(SecondaryButtonStyle())
                }
            }
            .padding(16)
        }
        .background(ScreenBackground())
        .navigationTitle(entry?.kind.title ?? "")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .primaryAction) { Button("Edit") { edits = true }.disabled(entry == nil) } }
        .task { await load() }
        .sheet(isPresented: $edits) { if let entry { ProgressEditor(kind: entry.kind, entry: entry) { await load() } } }
        .confirmationDialog("Delete this entry?", isPresented: $asksToDelete, titleVisibility: .visible) {
            Button("Delete for good", role: .destructive, action: delete)
        }
        .errorAlert($error, title: "That did not work")
    }

    private func load() async {
        do {
            entry = try await model.progress().first { $0.id == id }
            image = try await model.progressPicture(id)
        } catch { self.error = error.localizedDescription }
    }

    private func delete() {
        Task {
            do {
                try await model.deleteProgress(id)
                dismiss()
            } catch { self.error = error.localizedDescription }
        }
    }
}
