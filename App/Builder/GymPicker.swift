import FlexCore
import SwiftUI

/// Picks a gym for a workout, or adds one (S26).
struct GymPicker: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Binding var gymId: UUID?
    var noneTitle = "No gym"
    @State private var name = ""
    @State private var error: String?

    var body: some View {
        NavigationStack {
            List {
                Section {
                    choice(noneTitle, id: nil)
                    ForEach(model.gyms.filter { $0.archivedAt == nil }) { gym in
                        choice(gym.name, id: gym.id)
                            .swipeActions {
                                Button("Remove") { remove(gym) }.tint(Theme.errorText)
                            }
                            .accessibilityAction(named: "Remove") { remove(gym) }
                    }
                } footer: {
                    Text("FLEX remembers which machines you use at each gym.").foregroundStyle(Theme.textSecondary)
                }
                .listRowBackground(Theme.surface)
                Section {
                    TextField("New gym name", text: $name).submitLabel(.done).onSubmit(add)
                    Button("Add gym", action: add)
                        .foregroundStyle(trimmed.isEmpty ? Theme.textSecondary : Theme.accentText)
                        .disabled(trimmed.isEmpty)
                }
                .listRowBackground(Theme.surface)
            }
            .flexList()
            .navigationTitle("Gym")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            }
        }
        .flexStyle()
        .errorAlert($error)
    }

    private var trimmed: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }

    private func choice(_ title: String, id: UUID?) -> some View {
        Button {
            gymId = id
            dismiss()
        } label: {
            HStack {
                Text(title).foregroundStyle(Theme.text)
                Spacer()
                if gymId == id {
                    Image(systemName: "checkmark").foregroundStyle(Theme.accentText).accessibilityHidden(true)
                }
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(gymId == id ? .isSelected : [])
    }

    private func add() {
        guard !trimmed.isEmpty else { return }
        let same = model.gyms.first {
            $0.archivedAt == nil && $0.name.localizedCaseInsensitiveCompare(trimmed) == .orderedSame
        }
        let gym = same ?? Gym(name: trimmed)
        do {
            if same == nil { try model.save(gym) }
            gymId = gym.id
            dismiss()
        } catch {
            self.error = error.localizedDescription
        }
    }

    /// Hides the gym. History and old workouts keep its name.
    private func remove(_ gym: Gym) {
        var archived = gym
        archived.archivedAt = .now
        do {
            try model.save(archived)
            if gymId == gym.id { gymId = nil }
        } catch {
            self.error = error.localizedDescription
        }
    }
}

/// Picks the machine for an exercise, or adds one with its unloaded weight (S26).
struct MachinePicker: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @AppStorage("weightUnit") private var unit = WeightUnit.lb
    let exerciseName: String
    let gymName: String?
    let selected: UUID?
    /// The exercise's usual machine, which is used when nothing is picked here.
    let usual: Equipment?
    /// Lets the user change which gym the pick is for.
    let gymId: Binding<UUID?>?
    /// The pick is for the exercise itself, at any gym.
    let isUsual: Bool
    let onPick: (Equipment?) throws -> Void
    @State private var brand = ""
    @State private var name: String
    @State private var weight = ""
    @State private var error: String?

    @State private var editing: Equipment?

    init(
        exerciseName: String, gymName: String?, selected: UUID?, usual: Equipment? = nil, gymId: Binding<UUID?>? = nil,
        isUsual: Bool = false, onPick: @escaping (Equipment?) throws -> Void
    ) {
        self.exerciseName = exerciseName
        self.gymName = gymName
        self.selected = selected
        self.usual = usual
        self.gymId = gymId
        self.isUsual = isUsual
        self.onPick = onPick
        _name = State(initialValue: exerciseName)
    }

    var body: some View {
        NavigationStack {
            List {
                if let gymId, !model.activeGyms.isEmpty {
                    Section {
                        MenuPicker(title: "Gym", picked: gymName ?? "Any gym", selection: gymId) {
                            Text("Any gym").tag(UUID?.none)
                            ForEach(model.activeGyms) { Text($0.name).tag(UUID?.some($0.id)) }
                        }
                    }
                    .listRowBackground(Theme.surface)
                }
                Section {
                    row(usual.map { "Usual: \($0.fullName)" } ?? "Not sure", detail: nil, id: nil) { pick(nil) }
                    ForEach(machines) { machine in
                        HStack(spacing: 0) {
                            row(machine.fullName, detail: machine.baseWeight, id: machine.id) { pick(machine) }
                            Button { edit(machine) } label: {
                                Image(systemName: "pencil").foregroundStyle(Theme.textSecondary).frame(width: 44, height: 44).contentShape(.rect)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Edit \(machine.fullName)")
                        }
                    }
                } footer: {
                    Text(footer)
                        .foregroundStyle(Theme.textSecondary)
                }
                .listRowBackground(Theme.surface)
                Section {
                    TextField("Brand, such as Matrix", text: $brand).accessibilityLabel("Brand")
                    TextField("Machine name", text: $name)
                    LabeledContent("Unloaded weight (\(fieldUnit.rawValue))") {
                        TextField("Optional", text: $weight)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .monospacedDigit()
                            .accessibilityLabel("Unloaded weight in \(fieldUnit.rawValue)")
                    }
                    Button(editing == nil ? "Add machine" : "Save machine", action: add)
                        .foregroundStyle(canAdd ? Theme.accentText : Theme.textSecondary)
                        .disabled(!canAdd)
                    if editing != nil { Button("Stop editing") { edit(nil) }.foregroundStyle(Theme.textSecondary) }
                } header: {
                    Text(editing == nil ? "New machine" : "Edit machine").foregroundStyle(Theme.textSecondary)
                } footer: {
                    Text("The unloaded weight is what the machine weighs with no plates or pin. It is often on a sticker.")
                        .foregroundStyle(Theme.textSecondary)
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
        }
        .flexStyle()
        .errorAlert($error)
    }

    private var footer: String {
        if let gymName { return "FLEX fills this in next time at \(gymName)." }
        return gymId == nil && !isUsual
            ? "Pick a gym for the workout, and FLEX remembers its machines."
            : "Used at any gym where you have not picked one."
    }

    private var fieldUnit: WeightUnit { editing?.baseWeight?.unit ?? unit }

    /// Fills in the form with a machine, or clears it. Past sets keep the weight they had.
    private func edit(_ machine: Equipment?) {
        editing = machine
        brand = machine?.brand ?? ""
        name = machine?.name ?? exerciseName
        weight = machine?.baseWeight?.text ?? ""
    }

    private var machines: [Equipment] {
        model.equipment.filter { $0.kind == .machine && $0.archivedAt == nil }
    }

    private var typedWeight: Weight? {
        Weight(text: weight.replacingOccurrences(of: ",", with: "."), unit: fieldUnit).flatMap { $0.hundredths >= 0 ? $0 : nil }
    }

    private var canAdd: Bool {
        !name.allSatisfy(\.isWhitespace) && (weight.isEmpty || typedWeight != nil)
    }

    private func row(_ title: String, detail: Weight?, id: UUID?, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(title).foregroundStyle(Theme.text)
                    if let detail {
                        Text("\(detail.text) \(detail.unit.rawValue) unloaded")
                            .font(.flexFootnote)
                            .foregroundStyle(Theme.textSecondary)
                    }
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
        var machine = editing ?? Equipment(kind: .machine, name: "")
        machine.brand = brand.isEmpty ? nil : brand
        machine.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        machine.baseWeight = typedWeight
        do {
            try model.save(machine)
            if editing == nil { pick(machine) } else { edit(nil) }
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
