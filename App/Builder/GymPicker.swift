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
    let onPick: (Equipment?) throws -> Void
    @State private var brand = ""
    @State private var name: String
    @State private var weight = ""
    @State private var error: String?

    init(exerciseName: String, gymName: String?, selected: UUID?, onPick: @escaping (Equipment?) throws -> Void) {
        self.exerciseName = exerciseName
        self.gymName = gymName
        self.selected = selected
        self.onPick = onPick
        _name = State(initialValue: exerciseName)
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    row("Not sure", detail: nil, id: nil) { pick(nil) }
                    ForEach(machines) { machine in
                        row(machine.fullName, detail: machine.baseWeight, id: machine.id) { pick(machine) }
                    }
                } footer: {
                    Text(gymName.map { "FLEX fills this in next time at \($0)." } ?? "Pick a gym for the workout, and FLEX remembers its machines.")
                        .foregroundStyle(Theme.textSecondary)
                }
                .listRowBackground(Theme.surface)
                Section {
                    TextField("Brand, such as Matrix", text: $brand).accessibilityLabel("Brand")
                    TextField("Machine name", text: $name)
                    LabeledContent("Unloaded weight (\(unit.rawValue))") {
                        TextField("Optional", text: $weight)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .monospacedDigit()
                            .accessibilityLabel("Unloaded weight in \(unit.rawValue)")
                    }
                    Button("Add machine", action: add)
                        .foregroundStyle(canAdd ? Theme.accentText : Theme.textSecondary)
                        .disabled(!canAdd)
                } header: {
                    Text("New machine").foregroundStyle(Theme.textSecondary)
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

    private var machines: [Equipment] {
        model.equipment.filter { $0.kind == .machine && $0.archivedAt == nil }
    }

    private var typedWeight: Weight? {
        Weight(text: weight.replacingOccurrences(of: ",", with: "."), unit: unit).flatMap { $0.hundredths >= 0 ? $0 : nil }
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
        let machine = Equipment(
            kind: .machine, brand: brand.isEmpty ? nil : brand,
            name: name.trimmingCharacters(in: .whitespacesAndNewlines), baseWeight: typedWeight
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
