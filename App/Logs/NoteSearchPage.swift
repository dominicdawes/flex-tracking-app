import FlexCore
import SwiftUI

/// Finds words in the notes of past workouts, their exercises and sets (M13).
struct NoteSearchPage: View {
    @Environment(AppModel.self) private var model
    @State private var search = LaunchOptions.current.detail == .searchNotes ? "elbow" : ""
    /// Nil until the first answer.
    @State private var found: [NoteMatch]?
    @FocusState private var isTyping: Bool

    private struct Query: Equatable { let search: String, version: Int }

    private var isBlank: Bool { search.allSatisfy(\.isWhitespace) }

    var body: some View {
        List {
            if !isBlank, let found, !found.isEmpty {
                Section {
                    ForEach(found) { note in
                        NavigationLink(value: LogsView.Route.session(note.sessionId)) { NoteRow(note: note) }
                    }
                    .listRowBackground(Theme.surface)
                }
            }
        }
        .listStyle(.insetGrouped)
        .flexList()
        .overlay {
            if isBlank {
                ContentUnavailableView(
                    "Search your notes", systemImage: "note.text",
                    description: Text("Find words in the notes of your workouts, exercises and sets.")
                )
            } else if found?.isEmpty == true {
                ContentUnavailableView("No notes found", systemImage: "magnifyingglass", description: Text("Try fewer or other words."))
            }
        }
        .scrollDismissesKeyboard(.immediately)
        .searchable(text: $search, placement: .navigationBarDrawer(displayMode: .always), prompt: "Search notes")
        .searchFocused($isTyping)
        .autocorrectionDisabled()
        .tabBarRoom()
        .background(ScreenBackground())
        .navigationTitle("Notes")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { if isBlank { isTyping = true } }
        .task(id: Query(search: search, version: model.historyVersion)) {
            guard !isBlank else { return found = nil }
            // Waits for a pause in typing. A new letter cancels this.
            try? await Task.sleep(for: .milliseconds(200))
            guard !Task.isCancelled else { return }
            let notes = await model.notes(matching: search)
            if !Task.isCancelled { found = notes }
        }
    }
}

private struct NoteRow: View {
    let note: NoteMatch

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(note.text).foregroundStyle(Theme.text)
            Text([note.exerciseName, note.sessionName, note.day.text(.short)].compactMap(\.self).joined(separator: " · "))
                .font(.flexFootnote).foregroundStyle(Theme.textSecondary)
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }
}
