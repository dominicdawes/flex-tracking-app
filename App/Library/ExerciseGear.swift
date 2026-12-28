import FlexCore
import SwiftUI

/// The machine or bar of an exercise, in small text under its name (S25, S26).
struct ExerciseGear: View {
    @Environment(AppModel.self) private var model
    @AppStorage("weightUnit") private var unit = WeightUnit.lb
    @State private var page: Page?
    let exercise: Exercise

    private enum Page: Identifiable {
        case bar, machine(UUID?)

        var id: String {
            switch self {
            case .bar: "bar"
            case .machine(let gymId): "machine \(gymId?.uuidString ?? "")"
            }
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            switch exercise.defaultEquipment {
            case .barbell:
                row("Set barbell weight", (exercise.bar ?? ExerciseBar()).summary(in: unit)) { page = .bar }
            case .machine:
                let usual = model.usualMachine(for: exercise.id)
                if let usual { row("Usual machine", usual.summary) { page = .machine(nil) } }
                ForEach(model.activeGyms) { gym in
                    if let machine = model.pickedMachine(for: exercise.id, at: gym.id) {
                        row(gym.name, machine.summary) { page = .machine(gym.id) }
                    }
                }
                let open = model.activeGyms.first { model.pickedMachine(for: exercise.id, at: $0.id) == nil }
                if usual == nil || open != nil {
                    row("Set machine weight", open.map { "Pick a machine at \($0.name)" } ?? "Pick a machine") { page = .machine(open?.id) }
                }
            default:
                EmptyView()
            }
        }
        .sheet(item: $page) { page in
            switch page {
            case .bar: BarPicker(exercise: exercise)
            case .machine(let gymId): ExerciseMachinePicker(exercise: exercise, gymId: gymId)
            }
        }
        .onAppear {
            if LaunchOptions.current.detail == .bar { page = .bar }
            if LaunchOptions.current.detail == .exerciseMachine { page = .machine(model.activeGyms.first?.id) }
        }
    }

    private func row(_ title: String, _ value: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).foregroundStyle(Theme.textSecondary)
                    Text(value).foregroundStyle(Theme.text)
                }
                Image(systemName: "chevron.right").foregroundStyle(Theme.textSecondary).accessibilityHidden(true)
            }
            .font(.flexFootnote)
            .multilineTextAlignment(.leading)
            .frame(minHeight: 44)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
    }
}

/// Picks the machine for one exercise, at one gym or at any.
struct ExerciseMachinePicker: View {
    @Environment(AppModel.self) private var model
    let exercise: Exercise
    @State var gymId: UUID?

    var body: some View {
        MachinePicker(
            exerciseName: exercise.name, gymId: $gymId, noGym: "Any gym",
            selected: model.pickedMachine(for: exercise.id, at: gymId)?.id,
            usual: gymId == nil ? nil : model.usualMachine(for: exercise.id)
        ) { try model.setMachine($0?.id, for: exercise.id, at: gymId) }
    }
}

/// Picks the bar for an exercise, and what it weighs (S25).
struct BarPicker: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @AppStorage("weightUnit") private var unit = WeightUnit.lb
    @State private var kind: Bar
    @State private var typed: String
    @State private var error: String?
    private let bar: ExerciseBar
    private let exerciseId: UUID
    private let onPick: ((ExerciseBar) -> Void)?

    /// Without `onPick`, the bar is saved to the exercise.
    init(exercise: Exercise, onPick: ((ExerciseBar) -> Void)? = nil) {
        bar = exercise.bar ?? ExerciseBar()
        exerciseId = exercise.id
        self.onPick = onPick
        _kind = State(initialValue: bar.kind)
        _typed = State(initialValue: bar.weight?.text ?? "")
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(Bar.allCases, id: \.self) { choice in
                        Button {
                            if kind != choice { typed = "" }
                            kind = choice
                        } label: {
                            HStack {
                                Text(ExerciseBar(choice).summary(in: fieldUnit)).foregroundStyle(Theme.text)
                                Spacer()
                                if kind == choice {
                                    Image(systemName: "checkmark").foregroundStyle(Theme.accentText).accessibilityHidden(true)
                                }
                            }
                            .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(kind == choice ? .isSelected : [])
                    }
                }
                .listRowBackground(Theme.surface)
                if kind != .none {
                    Section {
                        FieldRow(title: "Weight (\(fieldUnit.rawValue))") {
                            TextField(kind.usualWeight(fieldUnit).text, text: $typed)
                                .keyboardType(.decimalPad)
                                .multilineTextAlignment(.trailing)
                                .monospacedDigit()
                                .accessibilityLabel("Bar weight in \(fieldUnit.rawValue)")
                        }
                    } footer: {
                        Text("Bars differ, hex bars most of all. Leave this empty for the usual weight.")
                            .foregroundStyle(Theme.textSecondary)
                    }
                    .listRowBackground(Theme.surface)
                }
            }
            .flexList()
            .scrollDismissesKeyboard(.immediately)
            .navigationTitle("Bar")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Save", action: save).disabled(!canSave) }
            }
        }
        .flexStyle()
        .errorAlert($error)
    }

    private var fieldUnit: WeightUnit { bar.weight?.unit ?? unit }

    private var typedWeight: Weight? {
        Weight(text: typed.replacingOccurrences(of: ",", with: "."), unit: fieldUnit).flatMap { $0.hundredths >= 0 ? $0 : nil }
    }

    private var canSave: Bool { typed.isEmpty || typedWeight != nil }

    private func save() {
        let picked = ExerciseBar(kind, weight: kind == .none ? nil : typedWeight)
        do {
            if let onPick {
                onPick(picked)
            } else if var exercise = model.exercise(exerciseId) {
                exercise.bar = picked
                try model.save(exercise)
            }
            dismiss()
        } catch {
            self.error = error.localizedDescription
        }
    }
}
