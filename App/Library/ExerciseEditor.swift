import FlexCore
import SwiftUI

/// Creates or edits an exercise.
struct ExerciseEditor: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @ScaledMetric private var chipWidth = 140.0
    @State private var draft: Exercise
    @State private var suggestions: [Exercise] = []
    @State private var error: String?
    @State private var asksToDiscard = false
    @State private var picksGear = false
    @State private var openGroup: MuscleGroup?
    /// Machines picked here, by gym. Saved with the exercise.
    @State private var picks: [UUID: UUID?] = [:]
    @State private var gymId: UUID?
    @AppStorage("weightUnit") private var unit = WeightUnit.lb
    private let original: Exercise
    private let onSave: (Exercise) -> Void

    init(exercise: Exercise, onSave: @escaping (Exercise) -> Void = { _ in }) {
        original = exercise
        _draft = State(initialValue: exercise)
        _openGroup = State(initialValue: exercise.mainGroup)
        self.onSave = onSave
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Exercise name", text: $draft.name)
                        .textInputAutocapitalization(.words)
                        .autocorrectionDisabled()
                        .submitLabel(.done)
                    if isDuplicate {
                        Label("Another exercise has this name.", systemImage: "exclamationmark.triangle.fill")
                            .font(.flexFootnote)
                            .foregroundStyle(Theme.warningText)
                    }
                }
                .listRowBackground(Theme.surface)
                musclesSection
                Section {
                    Picker("Category", selection: $draft.category) {
                        ForEach(ExerciseCategory.allCases, id: \.self) { Text($0.title) }
                    }
                    Picker("Equipment", selection: $draft.defaultEquipment) {
                        ForEach(EquipmentKind.allCases, id: \.self) { Text($0.title) }
                    }
                    if draft.defaultEquipment == .machine {
                        if let usual = model.machine(draft.equipmentId) { gear("Any gym", usual.summary) { gymId = nil } }
                        ForEach(model.activeGyms) { gym in
                            if let machine = model.machine(machineId(at: gym.id)) { gear(gym.name, machine.summary) { gymId = gym.id } }
                        }
                        gear("Set machine weight", "") { gymId = (model.activeGyms.first { machineId(at: $0.id) == nil } ?? model.activeGyms.first)?.id }
                    } else if draft.defaultEquipment == .barbell {
                        gear("Set barbell weight", (draft.bar ?? ExerciseBar()).summary(in: unit)) {}
                    }
                    Picker("Movement", selection: $draft.pattern) {
                        Text("Not set").tag(MovementPattern?.none)
                        ForEach(MovementPattern.allCases, id: \.self) { Text($0.title).tag(MovementPattern?.some($0)) }
                    }
                }
                .listRowBackground(Theme.surface)
                Section {
                    TextField(
                        "Description", text: Binding(get: { draft.notes ?? "" }, set: { draft.notes = $0.isEmpty ? nil : $0 }),
                        prompt: Text("Describe the motion, setup, tempo and cues, such as “lower for 3 seconds, pause, then drive up”").foregroundStyle(Theme.textSecondary),
                        axis: .vertical
                    )
                    .lineLimit(3...10)
                    .accessibilityLabel("Description")
                } header: {
                    Text("Description").foregroundStyle(Theme.textSecondary)
                }
                .listRowBackground(Theme.surface)
                alternatesSection
            }
            .flexList()
            .scrollDismissesKeyboard(.immediately)
            .navigationTitle(model.exercise(original.id) == nil ? "New exercise" : "Edit exercise")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { if !hasChanges { dismiss() } else { asksToDiscard = true } }
                        .confirmationDialog("Discard your changes?", isPresented: $asksToDiscard, titleVisibility: .visible) {
                            Button("Discard changes", role: .destructive) { dismiss() }
                        }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save).disabled(trimmedName.isEmpty || draft.muscles.isEmpty)
                }
            }
        }
        .flexStyle()
        .interactiveDismissDisabled(hasChanges)
        .sheet(isPresented: $picksGear) {
            if draft.defaultEquipment == .barbell {
                BarPicker(exercise: draft) { draft.bar = $0 }
            } else {
                MachinePicker(
                    exerciseName: trimmedName, gymId: $gymId, noGym: "Any gym", selected: machineId(at: gymId),
                    usual: gymId == nil ? nil : model.machine(draft.equipmentId)
                ) { machine in
                    if let gymId { picks.updateValue(machine?.id, forKey: gymId) } else { draft.equipmentId = machine?.id }
                }
            }
        }
        .errorAlert($error)
    }

    private func machineId(at gym: UUID?) -> UUID? {
        guard let gym else { return draft.equipmentId }
        return picks[gym] ?? model.pickedMachine(for: draft.id, at: gym)?.id
    }

    private func gear(_ title: String, _ value: String, before: @escaping () -> Void) -> some View {
        Button {
            before()
            picksGear = true
        } label: {
            LabeledContent {
                Text(value).foregroundStyle(Theme.accentText)
            } label: {
                Text(title).foregroundStyle(Theme.text)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }

    private var musclesSection: some View {
        Section {
            BodyPairView(muscles: draft.muscles) {
                draft.cycle($0)
                openGroup = MuscleGroup($0)
            }
            .listRowInsets(EdgeInsets(top: 16, leading: 16, bottom: 6, trailing: 16))
            .listRowSeparator(.hidden)
            MuscleGroupRow(exercise: draft, opened: openGroup) { group in
                openGroup = openGroup == group ? nil : group
            }
            .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: openGroup == nil ? 12 : 2, trailing: 0))
            .listRowSeparator(.hidden)
            if let openGroup {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: chipWidth), spacing: 8)], spacing: 8) {
                    ForEach(openGroup.muscles, id: \.self, content: chip)
                }
                .padding(.vertical, 4)
                ForEach(draft.splitMuscles(in: openGroup), id: \.self, content: parts)
            }
        } header: {
            Text("Muscles").foregroundStyle(Theme.textSecondary)
        } footer: {
            Text("Tap a group to see its muscles. Each tap on a muscle steps through primary, secondary and auxiliary.")
                .foregroundStyle(Theme.textSecondary)
        }
        .listRowBackground(Theme.surface)
    }

    /// The parts of a muscle. "General" is all of it, for a user who does not know which part works most.
    private func parts(of muscle: Muscle) -> some View {
        let use = draft.muscles.first { $0.muscle == muscle }
        return VStack(alignment: .leading, spacing: 8) {
            Text(muscle.title).font(.flexSubheadlineMedium).foregroundStyle(Theme.text)
            partChip(muscle.generalTitle, isPicked: use?.parts.isEmpty == true) { draft.useWhole(muscle) }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: chipWidth), spacing: 8)], spacing: 8) {
                ForEach(muscle.parts, id: \.self) { part in
                    partChip(part.title, isPicked: use?.parts.contains(part) == true) { draft.toggle(part) }
                }
            }
        }
        .padding(.vertical, 4)
    }

    private func partChip(_ title: String, isPicked: Bool, pick: @escaping () -> Void) -> some View {
        Button(action: pick) {
            HStack(spacing: 4) {
                if isPicked { Image(systemName: "checkmark").font(.caption.weight(.bold)) }
                Text(title).font(.flexSubheadline).multilineTextAlignment(.center)
            }
            .padding(.horizontal, 8)
            .foregroundStyle(Theme.text)
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(isPicked ? Theme.surfaceSelected : Theme.surfaceRaised, in: .rect(cornerRadius: 8))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityAddTraits(isPicked ? .isSelected : [])
    }

    private func chip(for muscle: Muscle) -> some View {
        let role = draft.role(of: muscle)
        return Button { draft.cycle(muscle) } label: {
            VStack(spacing: 2) {
                Text(muscle.title).font(role == nil ? .flexSubheadline : .flexSubheadlineMedium)
                if let role { Text(role.title).font(.flexCaption) }
            }
            .foregroundStyle(role == .primary ? Theme.onAccent : Theme.text)
            .frame(maxWidth: .infinity, minHeight: 48)
            .background(
                role == .primary ? Theme.accent : role == nil ? Theme.surfaceRaised : Theme.surfaceSelected,
                in: .rect(cornerRadius: 8)
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel(muscle.title)
        .accessibilityValue(role?.title ?? "Not used")
    }

    @ViewBuilder
    private var alternatesSection: some View {
        let chosen = draft.alternates.compactMap(model.exercise)
        let shown = chosen + suggestions.filter { !draft.alternates.contains($0.id) }
        Section {
            ForEach(shown) { exercise in
                let isChosen = draft.alternates.contains(exercise.id)
                Button {
                    if isChosen { draft.alternates.removeAll { $0 == exercise.id } } else { draft.alternates.append(exercise.id) }
                } label: {
                    HStack {
                        ExerciseLabel(exercise: exercise)
                        Spacer()
                        Image(systemName: isChosen ? "checkmark.circle.fill" : "circle")
                            .font(.title3)
                            .foregroundStyle(isChosen ? Theme.accentText : Theme.textSecondary)
                            .accessibilityHidden(true)
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isChosen ? .isSelected : [])
            }
        } header: {
            Text("Suggested alternates").foregroundStyle(Theme.textSecondary)
        } footer: {
            Text(shown.isEmpty ? "Pick a primary muscle to see suggestions." : "Check the ones to offer when a machine is taken.")
                .foregroundStyle(Theme.textSecondary)
        }
        .listRowBackground(Theme.surface)
        .onChange(of: SuggestionInput(draft), initial: true) {
            suggestions = draft.suggestedAlternates(from: model.activeExercises)
        }
    }

    /// What suggestions depend on, so typing a name does not recompute them.
    private struct SuggestionInput: Equatable {
        let muscles: [MuscleUse], pattern: MovementPattern?, category: ExerciseCategory, equipment: EquipmentKind

        init(_ exercise: Exercise) {
            (muscles, pattern) = (exercise.muscles, exercise.pattern)
            (category, equipment) = (exercise.category, exercise.defaultEquipment)
        }
    }

    private var hasChanges: Bool { draft != original || !picks.isEmpty }

    private var trimmedName: String {
        draft.name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var isDuplicate: Bool {
        !trimmedName.isEmpty && model.exercises.contains {
            $0.id != draft.id && $0.name.localizedCaseInsensitiveCompare(trimmedName) == .orderedSame
        }
    }

    private func save() {
        draft.name = trimmedName
        let notes = draft.notes?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        draft.notes = notes.isEmpty ? nil : notes
        draft.dropUnusedGear()
        do {
            try model.save(draft)
            if draft.defaultEquipment == .machine {
                for (gym, machine) in picks { try model.remember(machine: machine, for: draft.id, at: gym) }
            }
            onSave(draft)
            dismiss()
        } catch {
            self.error = error.localizedDescription
        }
    }
}
