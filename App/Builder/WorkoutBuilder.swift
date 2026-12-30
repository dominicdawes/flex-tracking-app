import FlexCore
import SwiftUI

/// Builds a new workout or edits a saved one (S23). The routine flow opens it too.
struct WorkoutBuilder: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var draft: Workout
    @State private var editMode = EditMode.inactive
    @State private var picksBlock = false
    @State private var pickingFor: PickTarget?
    @State private var picksGym = false
    @State private var path: [Page] = []
    @State private var hasOpenedDetail = false
    @State private var asksToDiscard = false
    @State private var asksToDelete = false
    @State private var error: String?
    @FocusState private var typingIn: Field?
    @State private var isDone = false
    private let original: Workout
    private let onKeep: (Workout?) -> Void
    private let onSave: (Workout) -> Void

    /// `draft` holds changes from last time. `onKeep` gets every change, so
    /// quitting loses nothing, then nil once the workout is saved or discarded.
    init(
        workout: Workout, draft: Workout? = nil,
        onKeep: @escaping (Workout?) -> Void, onSave: @escaping (Workout) -> Void = { _ in }
    ) {
        original = workout
        self.onKeep = onKeep
        self.onSave = onSave
        _draft = State(initialValue: draft ?? workout)
    }

    enum Page: Hashable { case exercise(UUID), options(UUID) }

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
            .navigationDestination(for: Page.self) { page in
                switch page {
                case .exercise(let id): SetTargetsView(exerciseId: id, workout: $draft)
                case .options(let id): BlockOptionsView(blockId: id, workout: $draft)
                }
            }
            .toolbar { toolbar }
        }
        .flexStyle()
        .sheet(isPresented: $picksBlock) {
            BlockTypePicker(workoutType: draft.type) { draft.blocks.append(Block(new: $0)) }
        }
        .sheet(item: $pickingFor) { target in
            ExercisePicker { exercise in
                guard let index = draft.blocks.firstIndex(where: { $0.id == target.id }) else { return }
                draft.blocks[index].add(exercise.id)
            }
        }
        .sheet(isPresented: $picksGym) { GymPicker(gymId: $draft.gymId) }
        .errorAlert($error)
        .onAppear(perform: openDetail)
        .task(id: draft) {
            // Typing changes the draft on every key, so wait for a short pause.
            guard draft != original else { return }
            try? await Task.sleep(for: .milliseconds(300))
            if !Task.isCancelled, !isDone { onKeep(draft) }
        }
    }

    // MARK: Editing

    @ViewBuilder
    private var editSections: some View {
        Section {
            TextField("Workout name", text: $draft.name)
                .font(.flexTitle)
                .submitLabel(.done)
                .focused($typingIn, equals: .name)
            Button {
                typingIn = nil
                picksGym = true
            } label: {
                LabeledContent {
                    Text(model.gym(draft.gymId)?.name ?? "None").foregroundStyle(Theme.textSecondary)
                } label: {
                    Text("Gym").foregroundStyle(Theme.text)
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            Picker("Type", selection: $draft.type) {
                ForEach(WorkoutType.allCases, id: \.self) { Text($0.title) }
            }
            MenuPicker(
                title: "Apple Health activity", picked: draft.activity?.title ?? "Automatic: \(draft.type.usualActivity.title)",
                selection: $draft.activity
            ) {
                Text("Automatic: \(draft.type.usualActivity.title)").tag(Activity?.none)
                ForEach(Activity.allCases, id: \.self) { Text($0.title).tag(Activity?.some($0)) }
            }
            TextField("Description", text: $draft.notes, axis: .vertical)
                .focused($typingIn, equals: .notes)
        }
        .listRowBackground(Theme.surface)
        ForEach($draft.blocks) { $block in
            BlockSection(block: $block, gymId: draft.gymId) {
                // Otherwise the keyboard comes back when the sheet closes.
                typingIn = nil
                pickingFor = PickTarget(id: block.id)
            } onDelete: {
                draft.blocks.removeAll { $0.id == block.id }
            }
            if block.id != draft.blocks.last?.id { BreakSection(seconds: $block.breakSeconds, after: block.type.title) }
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
                        Text(deleteWarning)
                    }
            }
            .listRowBackground(Theme.surface)
        }
    }

    private var deleteWarning: String {
        let names = model.routines.filter { $0.workoutIds.contains(original.id) }.map(\.name)
        let history = "Past sessions stay in your history."
        return names.isEmpty ? history : "It also leaves \(names.formatted(.list(type: .and))). \(history)"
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
                .liftsClean()
            }
            .onMove { draft.blocks.move(fromOffsets: $0, toOffset: $1) }
            .onDelete { draft.blocks.remove(atOffsets: $0) }
        } header: {
            Text("Block Order").foregroundStyle(Theme.textSecondary)
        } footer: {
            // Blocks above, the exercises inside each block below.
            Rectangle().fill(Theme.textSecondary.opacity(0.5)).frame(height: 1).padding(.top, 16).accessibilityHidden(true)
        }
        .listRowBackground(Theme.surface)
        ForEach(Array($draft.blocks.enumerated()), id: \.element.id) { index, $block in
            Section {
                ForEach(block.exercises) { exercise in
                    Text(model.exercise(exercise.exerciseId)?.name ?? "").foregroundStyle(Theme.text).liftsClean()
                }
                .onMove { block.exercises.move(fromOffsets: $0, toOffset: $1) }
                .onDelete { block.exercises.remove(atOffsets: $0) }
            } header: {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text("\(index + 1)").font(.flexBlockNumber).foregroundStyle(Theme.text)
                    Text(block.type.title).foregroundStyle(Theme.textSecondary)
                }
                .accessibilityElement(children: .combine)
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
                Button("Cancel") { if draft == original { close() } else { asksToDiscard = true } }
                    .confirmationDialog("Discard your changes?", isPresented: $asksToDiscard, titleVisibility: .visible) {
                        Button("Discard changes", role: .destructive, action: close)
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
        model.workout(original.id) == nil
    }

    /// Leaves without saving, and forgets the draft.
    private func close() {
        isDone = true
        onKeep(nil)
        dismiss()
    }

    private func save() {
        draft.name = draft.name.trimmingCharacters(in: .whitespacesAndNewlines)
        draft.blocks.removeAll(where: \.exercises.isEmpty)
        do {
            try model.save(draft)
            close()
            onSave(draft)
        } catch {
            self.error = error.localizedDescription
        }
    }

    private func delete() {
        do {
            try model.deleteWorkout(original.id)
            close()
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
        case .targets: if let first = draft.blocks.first?.exercises.first { path = [.exercise(first.id)] }
        case .machine: if draft.blocks.count > 1, let row = draft.blocks[1].exercises.first { path = [.exercise(row.id)] }
        case .blockOptions: if let first = draft.blocks.first { path = [.options(first.id)] }
        case .gyms: picksGym = true
        default: break
        }
    }
}
