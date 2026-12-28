import FlexCore
import SwiftUI

/// The planned sets of one exercise in a workout.
struct SetTargetsView: View {
    @Environment(AppModel.self) private var model
    @AppStorage("weightUnit") private var unit = WeightUnit.lb
    let exerciseId: UUID
    @Binding var workout: Workout

    var body: some View {
        if let place {
            let block = workout.blocks[place.block]
            let exercise = block.exercises[place.exercise]
            let hasRounds = block.type.usesRounds
            Form {
                Section {
                    Text(model.exercise(exercise.exerciseId)?.name ?? "Missing exercise")
                        .font(.flexTitle)
                        .foregroundStyle(Theme.text)
                }
                .listRowBackground(Theme.surface)
                ForEach(Array(exercise.targets.enumerated()), id: \.element.id) { index, target in
                    Section {
                        SetTargetRow(target: binding(for: target), name: "\(hasRounds ? "Round" : "Set") \(index + 1)", unit: unit)
                        if !hasRounds, exercise.targets.count > 1 {
                            Button("Remove set \(index + 1)") { edit { $0.removeAll { $0.id == target.id } } }
                                .foregroundStyle(Theme.errorText)
                        }
                    }
                    .listRowBackground(Theme.surface)
                }
                if !hasRounds {
                    Button("Add set") {
                        edit { targets in
                            var next = targets.last ?? SetTarget(reps: 8)
                            next.id = UUID()
                            targets.append(next)
                        }
                    }
                    .buttonStyle(SecondaryButtonStyle())
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                }
            }
            .flexList()
            .scrollDismissesKeyboard(.immediately)
            .navigationTitle("Planned sets")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private var place: (block: Int, exercise: Int)? {
        for (index, block) in workout.blocks.enumerated() {
            if let exercise = block.exercises.firstIndex(where: { $0.id == exerciseId }) { return (index, exercise) }
        }
        return nil
    }

    private func edit(_ change: (inout [SetTarget]) -> Void) {
        guard let place else { return }
        change(&workout.blocks[place.block].exercises[place.exercise].targets)
    }

    private func binding(for target: SetTarget) -> Binding<SetTarget> {
        Binding(
            get: {
                guard let place else { return target }
                return workout.blocks[place.block].exercises[place.exercise].targets.first { $0.id == target.id } ?? target
            },
            set: { changed in
                edit { targets in
                    if let index = targets.firstIndex(where: { $0.id == target.id }) { targets[index] = changed }
                }
            }
        )
    }
}

private struct SetTargetRow: View {
    @Binding var target: SetTarget
    let name: String
    let unit: WeightUnit
    @State private var weight: String

    init(target: Binding<SetTarget>, name: String, unit: WeightUnit) {
        _target = target
        self.name = name
        self.unit = unit
        _weight = State(initialValue: target.wrappedValue.load?.text ?? "")
    }

    var body: some View {
        Picker(name, selection: $target.type) {
            ForEach(SetType.allCases, id: \.self) { Text($0.title) }
        }
        if let reps = target.reps {
            Stepper(value: Binding(get: { target.reps ?? reps }, set: { target.reps = $0 }), in: 1...200) {
                LabeledContent("Reps") { Text("\(reps)").foregroundStyle(Theme.text) }.monospacedDigit()
            }
            .accessibilityLabel("\(name) reps")
            .accessibilityValue("\(reps)")
        } else if let seconds = target.seconds {
            Stepper(value: Binding(get: { target.seconds ?? seconds }, set: { target.seconds = $0 }), in: 5...3600, step: 5) {
                LabeledContent("Time") { Text(durationText(seconds)).foregroundStyle(Theme.text) }.monospacedDigit()
            }
            .accessibilityLabel("\(name) time")
            .accessibilityValue(durationText(seconds))
        }
        LabeledContent("Weight (\(shownUnit.rawValue))") {
            TextField("Optional", text: $weight)
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .monospacedDigit()
                .accessibilityLabel("\(name) weight in \(shownUnit.rawValue)")
        }
        .onChange(of: weight) { _, typed in
            target.load = Weight(text: typed.replacingOccurrences(of: ",", with: "."), unit: shownUnit)
        }
        if !weight.isEmpty, target.load == nil {
            Label("Type a number with up to two decimals.", systemImage: "xmark.octagon.fill")
                .font(.flexFootnote)
                .foregroundStyle(Theme.errorText)
        }
    }

    /// A typed weight keeps the unit it was typed in.
    private var shownUnit: WeightUnit {
        target.load?.unit ?? unit
    }
}
