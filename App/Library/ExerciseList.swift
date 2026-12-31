import FlexCore
import SwiftUI

/// The searchable library. The Workouts tab opens exercises from it, and the
/// workout builder picks from it.
struct ExerciseList<Row: View>: View {
    @Environment(AppModel.self) private var model
    @State private var search = ""
    @State private var group: MuscleGroup?
    @State private var muscle: Muscle?
    @State private var equipment: EquipmentKind?
    @State private var category: ExerciseCategory?
    @State private var showsArchived = false
    @State private var onlyBookmarked = false
    /// Kept, so redrawing the list does not search the library again.
    @State private var found: [Exercise] = []
    @ViewBuilder let row: (Exercise) -> Row

    var body: some View {
        List {
            Section {
                ForEach(found) { exercise in
                    HStack(spacing: 4) {
                        BookmarkButton(exercise: exercise)
                        row(exercise)
                    }
                    .padding(.leading, -12) // the icon lines up with the edge, and keeps its large tap area
                }
                .listRowBackground(Theme.surface)
            } header: {
                VStack(alignment: .leading, spacing: 12) {
                    MuscleGroupFilter(picked: $group)
                    filters
                    Text("\(found.count) \(found.count == 1 ? "exercise" : "exercises")")
                        .font(.flexFootnote)
                        .foregroundStyle(Theme.textSecondary)
                }
                .textCase(nil)
            }
        }
        .listStyle(.insetGrouped)
        .flexList()
        .overlay {
            if found.isEmpty {
                if onlyBookmarked, !model.exercises.contains(where: { $0.bookmarkedAt != nil }) {
                    ContentUnavailableView("No bookmarks yet", systemImage: "bookmark", description: Text("Tap the bookmark beside an exercise to find it here."))
                } else {
                    ContentUnavailableView(
                        "No exercises found", systemImage: "magnifyingglass",
                        description: Text("Change the search or filters, or create your own exercise.")
                    )
                }
            }
        }
        .scrollDismissesKeyboard(.immediately)
        .searchable(
            text: $search, placement: .navigationBarDrawer(displayMode: .always), prompt: "Search exercises"
        )
        .autocorrectionDisabled()
        .onChange(of: query, initial: true) { found = results }
        // An area and a muscle outside it would find nothing.
        .onChange(of: group) { if let group, let muscle, !group.muscles.contains(muscle) { self.muscle = nil } }
        .onChange(of: muscle) { if let group, let muscle, !group.muscles.contains(muscle) { self.group = nil } }
        .onChange(of: model.exercises) { found = results }
    }

    private struct Query: Equatable {
        let search: String, group: MuscleGroup?, muscle: Muscle?, equipment: EquipmentKind?, category: ExerciseCategory?, showsArchived: Bool, onlyBookmarked: Bool
    }

    private var query: Query {
        Query(search: search, group: group, muscle: muscle, equipment: equipment, category: category, showsArchived: showsArchived, onlyBookmarked: onlyBookmarked)
    }

    private var results: [Exercise] {
        model.exercises.filter { exercise in
            (exercise.archivedAt != nil) == showsArchived
                && (!onlyBookmarked || exercise.bookmarkedAt != nil)
                && (group.map(exercise.isMainly) ?? true)
                && (muscle == nil || exercise.muscles.contains { $0.muscle == muscle })
                && (equipment == nil || exercise.defaultEquipment == equipment)
                && (category == nil || exercise.category == category)
                && exercise.matches(search)
        }
    }

    private var filters: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                Button { onlyBookmarked.toggle() } label: { FilterChip(title: "Bookmarks", isOn: onlyBookmarked, symbol: "bookmark") }
                    .accessibilityAddTraits(onlyBookmarked ? .isSelected : [])
                FilterMenu(name: "Muscle", selection: $muscle, title: \.title)
                FilterMenu(name: "Equipment", selection: $equipment, title: \.title)
                FilterMenu(name: "Category", selection: $category, title: \.title)
                Button { showsArchived.toggle() } label: { FilterChip(title: "Archived", isOn: showsArchived) }
                    .accessibilityAddTraits(showsArchived ? .isSelected : [])
            }
            .buttonStyle(.plain)
        }
        .scrollClipDisabled()
    }
}

private struct FilterMenu<Value: CaseIterable & Hashable>: View where Value.AllCases: RandomAccessCollection {
    let name: String
    @Binding var selection: Value?
    let title: (Value) -> String

    var body: some View {
        Menu {
            Picker(name, selection: $selection) {
                Text("Any").tag(Value?.none)
                ForEach(Value.allCases, id: \.self) { Text(title($0)).tag(Value?.some($0)) }
            }
        } label: {
            FilterChip(title: selection.map(title) ?? name, isOn: selection != nil)
        }
        .accessibilityLabel("\(name) filter")
        .accessibilityValue(selection.map(title) ?? "Any")
    }
}

private struct FilterChip: View {
    let title: String
    let isOn: Bool
    var symbol: String?

    var body: some View {
        HStack(spacing: 4) {
            if isOn { Image(systemName: "checkmark").font(.caption.weight(.bold)) } else if let symbol { Image(systemName: symbol).font(.caption) }
            Text(title)
        }
        .font(.flexSubheadline)
        .foregroundStyle(Theme.text)
        .padding(.horizontal, 14)
        .frame(minHeight: 44)
        .background(isOn ? Theme.surfaceSelected : Theme.surfaceRaised, in: .capsule)
    }
}

/// An exercise's name, with its main muscles and equipment.
struct ExerciseLabel: View {
    @Environment(\.dynamicTypeSize) private var textSize
    let exercise: Exercise

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(exercise.name).foregroundStyle(Theme.text)
                Text(detail).font(.flexFootnote).foregroundStyle(Theme.textSecondary)
            }
            Spacer(minLength: 0)
            // The text already names the main muscles, and very large text needs the room.
            if !textSize.isAccessibilitySize { TinyBodyMap(muscles: exercise.muscles).accessibilityHidden(true) }
        }
        .padding(.vertical, 4)
    }

    private var detail: String {
        let muscles = exercise.muscleTitles(.primary).joined(separator: ", ")
        return [muscles, exercise.defaultEquipment.title, exercise.createdBy == .user ? "Yours" : ""]
            .filter { !$0.isEmpty }.joined(separator: " · ")
    }
}

/// Picks one exercise for the workout builder, or creates it on the spot.
struct ExercisePicker: View {
    @Environment(\.dismiss) private var dismiss
    @State private var creates = false
    @State private var created: Exercise?
    let onPick: (Exercise) -> Void

    var body: some View {
        NavigationStack {
            ExerciseList { exercise in
                Button { pick(exercise) } label: {
                    ExerciseLabel(exercise: exercise).frame(maxWidth: .infinity, alignment: .leading).contentShape(.rect)
                }
                .buttonStyle(.plain)
            }
            .navigationTitle("Pick an exercise")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .primaryAction) {
                    Button("New exercise", systemImage: "plus") { creates = true }
                }
            }
        }
        .flexStyle()
        .sheet(isPresented: $creates, onDismiss: { if let created { pick(created) } }) {
            ExerciseEditor(exercise: Exercise(name: "")) { created = $0 }
        }
    }

    private func pick(_ exercise: Exercise) {
        onPick(exercise)
        dismiss()
    }
}
