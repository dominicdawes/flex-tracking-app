import FlexCore
import SwiftUI

extension Equipment {
    /// "Matrix Seated Row, 15 lb"
    var summary: String {
        [fullName, baseWeight.map { "\($0.text) \($0.unit.rawValue)" }].compactMap(\.self).joined(separator: ", ")
    }
}

/// Picks the machine for an exercise at a gym, or adds one with its unloaded
/// weight (S26). The exercise stays the same at every gym. Only the machine changes.
struct MachinePicker: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @AppStorage("weightUnit") private var unit = WeightUnit.lb
    @Binding var gymId: UUID?
    let noGym: String
    let selected: UUID?
    /// The exercise's usual machine, which is used when nothing is picked.
    let usual: Equipment?
    let onPick: (Equipment?) throws -> Void
    @State private var brand = ""
    @State private var name: String
    @State private var weight = ""
    @State private var editing: Equipment?
    @State private var error: String?

    init(
        exerciseName: String, gymId: Binding<UUID?>, noGym: String = "No gym", selected: UUID?, usual: Equipment? = nil,
        onPick: @escaping (Equipment?) throws -> Void
    ) {
        _gymId = gymId
        self.noGym = noGym
        self.selected = selected
        self.usual = usual
        self.onPick = onPick
        _name = State(initialValue: exerciseName)
    }

    var body: some View {
        let gym = model.gym(gymId)
        let here = gymId.map { model.machines(at: $0) } ?? []
        let others = model.activeMachines.filter { machine in !here.contains { $0.id == machine.id } }
        NavigationStack {
            List {
                if !model.activeGyms.isEmpty {
                    Section {
                        MenuPicker(title: "Gym", picked: gym?.name ?? noGym, selection: $gymId) {
                            Text(noGym).tag(UUID?.none)
                            ForEach(model.activeGyms) { Text($0.name).tag(UUID?.some($0.id)) }
                        }
                    }
                    .listRowBackground(Theme.surface)
                }
                Section {
                    choice(usual.map { "Usual: \($0.fullName)" } ?? "Not sure", detail: nil, id: nil) { pick(nil) }
                    ForEach(here) { row($0) }
                } footer: {
                    if let gym { Text("FLEX fills this in next time at \(gym.name).").foregroundStyle(Theme.textSecondary) }
                }
                .listRowBackground(Theme.surface)
                if !others.isEmpty {
                    Section {
                        ForEach(others) { row($0, showsGym: true) }
                    } header: {
                        Text(gym == nil ? "Your machines" : "Other machines").foregroundStyle(Theme.textSecondary)
                    }
                    .listRowBackground(Theme.surface)
                }
                Section {
                    TextField("Brand, such as Matrix", text: $brand).accessibilityLabel("Brand")
                    TextField("Machine name", text: $name)
                    UnloadedWeightField(text: $weight, unit: unit)
                    Button("Add machine", action: add)
                        .foregroundStyle(canAdd ? Theme.accentText : Theme.textSecondary)
                        .disabled(!canAdd)
                } header: {
                    Text(gym.map { "New machine at \($0.name)" } ?? "New machine").foregroundStyle(Theme.textSecondary)
                } footer: {
                    UnloadedWeightField.help
                }
                .listRowBackground(Theme.surface)
            }
            .flexList()
            .scrollDismissesKeyboard(.immediately)
            .navigationTitle("Machine")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            }
            .sheet(item: $editing) { machine in
                MachineEditor(machine: machine) { saved in
                    // A corrected weight also corrects the exercise it is picked for.
                    if saved.id == selected { try onPick(saved) }
                }
            }
        }
        .flexStyle()
        .errorAlert($error)
    }

    private var canAdd: Bool {
        !name.allSatisfy(\.isWhitespace) && (weight.isEmpty || UnloadedWeightField.weight(weight, unit) != nil)
    }

    private func row(_ machine: Equipment, showsGym: Bool = false) -> some View {
        let load = machine.baseWeight.map { "\($0.text) \($0.unit.rawValue) unloaded" }
        let detail = [showsGym ? model.gym(machine.gymId)?.name : nil, load].compactMap(\.self).joined(separator: " · ")
        return HStack(spacing: 0) {
            choice(machine.fullName, detail: detail.isEmpty ? nil : detail, id: machine.id) { pick(machine) }
            Button { editing = machine } label: {
                Image(systemName: "pencil").foregroundStyle(Theme.textSecondary).frame(width: 44, height: 44).contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Edit \(machine.fullName)")
        }
    }

    private func choice(_ title: String, detail: String?, id: UUID?, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(title).foregroundStyle(Theme.text)
                    if let detail { Text(detail).font(.flexFootnote).foregroundStyle(Theme.textSecondary) }
                }
                Spacer()
                if selected == id {
                    Image(systemName: "checkmark").foregroundStyle(Theme.accentText).accessibilityHidden(true)
                }
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected == id ? .isSelected : [])
    }

    private func add() {
        let brand = brand.trimmingCharacters(in: .whitespacesAndNewlines)
        let machine = Equipment(
            kind: .machine, brand: brand.isEmpty ? nil : brand, name: name.trimmingCharacters(in: .whitespacesAndNewlines),
            baseWeight: UnloadedWeightField.weight(weight, unit), gymId: gymId
        )
        do {
            try model.save(machine)
            pick(machine)
        } catch {
            self.error = error.localizedDescription
        }
    }

    private func pick(_ machine: Equipment?) {
        do {
            try onPick(machine)
            dismiss()
        } catch {
            self.error = error.localizedDescription
        }
    }
}

/// Changes a machine: its brand, name, unloaded weight, gym, and the exercises
/// it is used for there. Sets already logged keep the weight they had.
struct MachineEditor: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @AppStorage("weightUnit") private var unit = WeightUnit.lb
    @State private var brand: String
    @State private var name: String
    @State private var weight: String
    /// The pins on its stack, when they are uneven.
    @State private var stack: String
    @State private var gymId: UUID?
    /// Nil until the user changes them.
    @State private var exerciseIds: [UUID]?
    @State private var picksExercise = false
    @State private var asksToRemove = false
    @State private var error: String?
    private let machine: Equipment
    private let onSave: (Equipment) throws -> Void

    init(machine: Equipment, onSave: @escaping (Equipment) throws -> Void = { _ in }) {
        self.machine = machine
        self.onSave = onSave
        _brand = State(initialValue: machine.brand ?? "")
        _name = State(initialValue: machine.name)
        _weight = State(initialValue: machine.baseWeight?.text ?? "")
        _stack = State(initialValue: machine.stack?.text ?? "")
        _gymId = State(initialValue: machine.gymId)
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    TextField("Brand, such as Matrix", text: $brand).accessibilityLabel("Brand")
                    TextField("Machine name", text: $name)
                    UnloadedWeightField(text: $weight, unit: fieldUnit)
                    FieldRow(title: "Pin weights (\(fieldUnit.rawValue))") {
                        TextField("10-200 by 10", text: $stack)
                            .keyboardType(.numbersAndPunctuation)
                            .multilineTextAlignment(.trailing)
                            .accessibilityLabel("Pin weights in \(fieldUnit.rawValue)")
                    }
                    MenuPicker(title: "Gym", picked: model.gym(gymId)?.name ?? "Any gym", selection: $gymId) {
                        Text("Any gym").tag(UUID?.none)
                        ForEach(model.activeGyms) { Text($0.name).tag(UUID?.some($0.id)) }
                    }
                } footer: {
                    VStack(alignment: .leading, spacing: 4) {
                        if !hasGoodStack { Text("Type pins such as 10-100 by 10, 115, 130.").foregroundStyle(Theme.errorText) }
                        UnloadedWeightField.help
                        Text("With pin weights, + and − go from pin to pin.").foregroundStyle(Theme.textSecondary)
                    }
                }
                .listRowBackground(Theme.surface)
                if gymId != nil {
                    Section {
                        ForEach(used, id: \.self) { id in
                            Text(model.exercise(id)?.name ?? "").foregroundStyle(Theme.text)
                                .swipeActions { Button("Remove") { exerciseIds = used.filter { $0 != id } }.tint(Theme.errorText) }
                                .accessibilityAction(named: "Remove") { exerciseIds = used.filter { $0 != id } }
                        }
                        Button("Add an exercise", systemImage: "plus") { picksExercise = true }.labelStyle(.wrapping).foregroundStyle(Theme.accentText)
                    } header: {
                        Text("Used for").foregroundStyle(Theme.textSecondary)
                    } footer: {
                        Text("FLEX fills in this machine for these exercises at this gym.").foregroundStyle(Theme.textSecondary)
                    }
                    .listRowBackground(Theme.surface)
                }
                if model.machine(machine.id) != nil {
                    Section {
                        Button("Remove machine") { asksToRemove = true }
                            .foregroundStyle(Theme.errorText)
                            .confirmationDialog("Remove this machine?", isPresented: $asksToRemove, titleVisibility: .visible) {
                                Button("Remove machine", role: .destructive, action: remove)
                            } message: {
                                Text("Your history keeps it.")
                            }
                    }
                    .listRowBackground(Theme.surface)
                }
            }
            .flexList()
            .scrollDismissesKeyboard(.immediately)
            .navigationTitle(model.machine(machine.id) == nil ? "New machine" : "Edit machine")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Save", action: save).disabled(!canSave) }
            }
            .sheet(isPresented: $picksExercise) {
                ExercisePicker { exercise in if !used.contains(exercise.id) { exerciseIds = used + [exercise.id] } }
            }
        }
        .flexStyle()
        .errorAlert($error)
    }

    private var fieldUnit: WeightUnit { machine.baseWeight?.unit ?? machine.stack?.unit ?? unit }

    private var hasGoodStack: Bool { stack.allSatisfy(\.isWhitespace) || GearSizes(text: stack, unit: fieldUnit) != nil }

    private var used: [UUID] { exerciseIds ?? model.exerciseIds(on: machine.id, at: machine.gymId) }

    private var canSave: Bool {
        !name.allSatisfy(\.isWhitespace) && (weight.isEmpty || UnloadedWeightField.weight(weight, fieldUnit) != nil) && hasGoodStack
    }

    private func save() {
        let brand = brand.trimmingCharacters(in: .whitespacesAndNewlines)
        var changed = machine
        changed.brand = brand.isEmpty ? nil : brand
        changed.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        changed.baseWeight = UnloadedWeightField.weight(weight, fieldUnit)
        changed.stack = GearSizes(text: stack, unit: fieldUnit)
        changed.gymId = gymId
        run {
            try model.save(changed, usedFor: used, before: machine.gymId)
            try onSave(changed)
        }
    }

    private func remove() {
        var archived = machine
        archived.archivedAt = .now
        run { try model.save(archived, usedFor: [], before: machine.gymId) }
    }

    private func run(_ action: () throws -> Void) {
        do {
            try action()
            dismiss()
        } catch {
            self.error = error.localizedDescription
        }
    }
}

struct UnloadedWeightField: View {
    @Binding var text: String
    let unit: WeightUnit

    var body: some View {
        FieldRow(title: "Unloaded weight (\(unit.rawValue))") {
            TextField("Optional", text: $text)
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .monospacedDigit()
                .accessibilityLabel("Unloaded weight in \(unit.rawValue)")
        }
    }

    static var help: some View {
        Text("The unloaded weight is what the machine weighs with no plates or pin. It is often on a sticker.")
            .foregroundStyle(Theme.textSecondary)
    }

    static func weight(_ text: String, _ unit: WeightUnit) -> Weight? {
        Weight(text: text.replacingOccurrences(of: ",", with: "."), unit: unit).flatMap { $0.hundredths >= 0 ? $0 : nil }
    }
}
