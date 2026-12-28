import FlexCore
import SwiftUI

/// Builds a new workout or edits a saved one.
struct WorkoutBuilder: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var draft: Workout
    @State private var editMode = EditMode.inactive
    @State private var picksBlock = false
    @State private var pickingFor: PickTarget?
    @State private var path: [UUID] = []
    @State private var hasOpenedDetail = false
    @State private var asksToDiscard = false
    @State private var asksToDelete = false
    @State private var error: String?
    @FocusState private var typingIn: Field?
    private let original: Workout

    init(workout: Workout) {
        original = workout
        _draft = State(initialValue: workout)
    }

    private enum Field { case name, notes }

    private struct PickTarget: Identifiable { let id: UUID }

    var body: some View {
        NavigationStack(path: $path) {
            List {
                if editMode.isEditing { orderSections } else { editSections }
            }
            .listStyle(.insetGrouped)
            .environment(\.editMode, $editMode)
            .flexList()
            .scrollDismissesKeyboard(.immediately)
            .navigationTitle(isNew ? "New workout" : "Edit workout")
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(for: UUID.self) { SetTargetsView(exerciseId: $0, workout: $draft) }
            .toolbar { toolbar }
        }
        .flexStyle()
        .sheet(isPresented: $picksBlock) {
            BlockTypePicker { draft.blocks.append(Block(new: $0)) }
        }
        .sheet(item: $pickingFor) { target in
            ExercisePicker { exercise in
                guard let index = draft.blocks.firstIndex(where: { $0.id == target.id }) else { return }
                draft.blocks[index].add(exercise.id)
            }
        }
        .errorAlert($error)
        .onAppear(perform: openDetail)
    }

    // MARK: Editing

    @ViewBuilder
    private var editSections: some View {
        Section {
            TextField("Workout name", text: $draft.name)
                .font(.flexTitle)
                .submitLabel(.done)
                .focused($typingIn, equals: .name)
            TextField("Notes", text: $draft.notes, axis: .vertical)
                .focused($typingIn, equals: .notes)
        }
        .listRowBackground(Theme.surface)
        ForEach($draft.blocks) { $block in
            BlockSection(block: $block) {
                // Otherwise the keyboard comes back when the sheet closes.
                typingIn = nil
                pickingFor = PickTarget(id: block.id)
            } onDelete: {
                draft.blocks.removeAll { $0.id == block.id }
            }
        }
        Section {
            Button("Add block") {
                typingIn = nil
                picksBlock = true
            }
                .buttonStyle(SecondaryButtonStyle())
        } footer: {
            if let hint { Text(hint).foregroundStyle(Theme.textSecondary) }
        }
        .listRowInsets(EdgeInsets())
        .listRowBackground(Color.clear)
        if !isNew {
            Section {
                Button("Delete workout", role: .destructive) { asksToDelete = true }
                    .foregroundStyle(Theme.errorText)
                    .confirmationDialog("Delete this workout?", isPresented: $asksToDelete, titleVisibility: .visible) {
                        Button("Delete workout", role: .destructive, action: delete)
                    } message: {
                        Text("Past sessions stay in your history.")
                    }
            }
            .listRowBackground(Theme.surface)
        }
    }

    private var hint: String? {
        switch draft.problem {
        case .noName: "Give the workout a name to save it."
        case .noExercises: "Add a block, then add exercises to it."
        case .needsExercises(let type, let count):
            "\(type.title) needs \(count) more \(count == 1 ? "exercise" : "exercises")."
        case nil: nil
        }
    }

    // MARK: Reordering

    @ViewBuilder
    private var orderSections: some View {
        Section {
            ForEach(draft.blocks) { block in
                VStack(alignment: .leading, spacing: 4) {
                    Text(block.type.title).foregroundStyle(Theme.text)
                    Text(block.exercises.map { model.exercise($0.exerciseId)?.name ?? "" }.joined(separator: ", "))
                        .font(.flexFootnote)
                        .foregroundStyle(Theme.textSecondary)
                }
                .accessibilityElement(children: .combine)
            }
            .onMove { draft.blocks.move(fromOffsets: $0, toOffset: $1) }
            .onDelete { draft.blocks.remove(atOffsets: $0) }
        } header: {
            Text("Blocks").foregroundStyle(Theme.textSecondary)
        }
        .listRowBackground(Theme.surface)
        ForEach($draft.blocks) { $block in
            Section {
                ForEach(block.exercises) { exercise in
                    Text(model.exercise(exercise.exerciseId)?.name ?? "").foregroundStyle(Theme.text)
                }
                .onMove { block.exercises.move(fromOffsets: $0, toOffset: $1) }
                .onDelete { block.exercises.remove(atOffsets: $0) }
            } header: {
                Text(block.type.title).foregroundStyle(Theme.textSecondary)
            }
            .listRowBackground(Theme.surface)
        }
    }

    // MARK: Actions

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        if editMode.isEditing {
            ToolbarItem(placement: .confirmationAction) {
                Button("Done") { withAnimation { editMode = .inactive } }
            }
        } else {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { if draft == original { dismiss() } else { asksToDiscard = true } }
                    .confirmationDialog("Discard your changes?", isPresented: $asksToDiscard, titleVisibility: .visible) {
                        Button("Discard changes", role: .destructive) { dismiss() }
                    }
            }
            ToolbarItem(placement: .primaryAction) {
                Button("Change order", systemImage: "line.3.horizontal") {
                    typingIn = nil
                    withAnimation { editMode = .active }
                }
                    .disabled(draft.blocks.isEmpty)
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Save", action: save).disabled(draft.problem != nil)
            }
        }
    }

    private var isNew: Bool {
        original.name.isEmpty
    }

    private func save() {
        draft.name = draft.name.trimmingCharacters(in: .whitespacesAndNewlines)
        draft.blocks.removeAll(where: \.exercises.isEmpty)
        do {
            try model.save(draft)
            dismiss()
        } catch {
            self.error = error.localizedDescription
        }
    }

    private func delete() {
        do {
            try model.deleteWorkout(original.id)
            dismiss()
        } catch {
            self.error = error.localizedDescription
        }
    }

    /// Opens the screen named in the launch arguments, for screenshots.
    private func openDetail() {
        guard !hasOpenedDetail else { return }
        hasOpenedDetail = true
        switch LaunchOptions.current.detail {
        case .workoutOrder: editMode = .active
        case .blockTypes: picksBlock = true
        case .targets: if let first = draft.blocks.first?.exercises.first { path = [first.id] }
        default: break
        }
    }
}
