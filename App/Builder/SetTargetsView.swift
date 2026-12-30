import FlexCore
import SwiftUI

/// The planned sets of one exercise in a workout.
struct SetTargetsView: View {
    @Environment(AppModel.self) private var model
    @AppStorage("weightUnit") private var unit = WeightUnit.lb
    let exerciseId: UUID
    @Binding var workout: Workout
    @State private var picksMachine = false
    @State private var picksBackup = false
    @State private var picksBar = false

    var body: some View {
        if let place {
            let block = workout.blocks[place.block]
            let exercise = block.exercises[place.exercise]
            let hasRounds = block.type.usesRounds
            Form {
                about(exercise, in: block)
                ForEach(Array(exercise.targets.enumerated()), id: \.element.id) { index, target in
                    Section {
                        SetTargetRow(
                            target: binding(for: target), name: "\(hasRounds ? "Round" : "Set") \(index + 1)",
                            unit: unit, blockRest: block.restSeconds, hasOwnRest: !hasRounds
                        )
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
            .onAppear { if LaunchOptions.current.detail == .machine { picksMachine = true } }
            .sheet(isPresented: $picksMachine) {
                MachinePicker(
                    exerciseName: model.exercise(exercise.exerciseId)?.name ?? "",
                    gymId: $workout.gymId,
                    selected: model.machine(for: exercise, at: workout.gymId)?.id,
                    usual: model.usualMachine(for: exercise.exerciseId)
                ) { machine in
                    if let gymId = workout.gymId {
                        try model.remember(machine: machine?.id, for: exercise.exerciseId, at: gymId)
                    }
                    editExercise { $0.equipmentId = machine?.id }
                }
            }
            .sheet(isPresented: $picksBar) {
                if let done = model.exercise(exercise.exerciseId) { BarPicker(exercise: done) }
            }
            .sheet(isPresented: $picksBackup) {
                ExercisePicker { picked in editExercise { $0.backupExerciseId = picked.id } }
            }
        }
    }

    @ViewBuilder
    private func about(_ planned: BlockExercise, in block: Block) -> some View {
        let exercise = model.exercise(planned.exerciseId)
        Section {
            HStack(spacing: 12) {
                Text(exercise?.name ?? "Missing exercise").font(.flexTitle).foregroundStyle(Theme.text)
                Spacer(minLength: 0)
                TinyBodyMap(muscles: exercise?.muscles ?? [])
            }
            Picker("Count", selection: Binding(
                get: { planned.measure },
                set: { measure in editExercise { $0.setMeasure(measure, workSeconds: block.workSeconds) } }
            )) {
                ForEach(Measure.allCases, id: \.self) { Text($0.title) }
            }
            if planned.measure == .time, exercise?.category == .recovery || exercise?.pattern == .hold {
                Toggle("Each side", isOn: Binding(
                    get: { planned.targets.contains { $0.sides == 2 } },
                    set: { isOn in edit { targets in for index in targets.indices { targets[index].sides = isOn ? 2 : nil } } }
                ))
                .tint(Theme.accentText)
            }
            if planned.measure != .reps, planned.targets.contains(where: { $0.watts != nil }) || ActivityWords.showsPower(exercise?.name ?? "") {
                watts("Watts to hold", planned.targets.first?.watts) { target, watts in target.watts = watts }
                if block.type.isInterval { watts("Easy watts", planned.targets.first?.easyWatts) { target, watts in target.easyWatts = watts } }
            }
            if exercise?.defaultEquipment == .machine {
                let machine = model.machine(for: planned, at: workout.gymId)
                Button { picksMachine = true } label: {
                    fact("Machine", machine?.fullName ?? "Not set")
                }
                .buttonStyle(.plain)
            }
            if let exercise, exercise.defaultEquipment == .barbell {
                Button { picksBar = true } label: { fact("Bar", (exercise.bar ?? ExerciseBar()).summary(in: unit)) }
                    .buttonStyle(.plain)
            }
            Button { picksBackup = true } label: {
                fact("Backup exercise", planned.backupExerciseId.flatMap(model.exercise)?.name ?? "None")
            }
            .buttonStyle(.plain)
            .accessibilityHint("Swapped in when the machine is taken")
            if planned.backupExerciseId != nil {
                Button("Remove backup") { editExercise { $0.backupExerciseId = nil } }
                    .foregroundStyle(Theme.errorText)
            }
            if block.type.isInterval {
                TextField("Target, such as 350 watts", text: Binding(
                    get: { planned.goal }, set: { goal in editExercise { $0.goal = goal } }
                ))
                .submitLabel(.done)
                .accessibilityLabel("Target in words")
            }
        }
        .listRowBackground(Theme.surface)
    }

    /// One number for every set. Empty means no goal.
    private func watts(_ title: String, _ value: Int?, _ change: @escaping (inout SetTarget, Int?) -> Void) -> some View {
        FieldRow(title: title) {
            TextField("Optional", text: Binding(
                get: { value.map(String.init) ?? "" },
                set: { typed in
                    let watts = Int(typed.filter(\.isNumber).prefix(4)).flatMap { $0 > 0 ? $0 : nil }
                    edit { targets in for index in targets.indices { change(&targets[index], watts) } }
                }
            ))
            .keyboardType(.numberPad)
            .multilineTextAlignment(.trailing)
            .monospacedDigit()
            .accessibilityLabel(title)
        }
    }

    private func fact(_ name: String, _ value: String) -> some View {
        LabeledContent {
            Text(value).foregroundStyle(Theme.textSecondary)
        } label: {
            Text(name).foregroundStyle(Theme.text)
        }
        .contentShape(.rect)
    }

    private func editExercise(_ change: (inout BlockExercise) -> Void) {
        guard let place else { return }
        change(&workout.blocks[place.block].exercises[place.exercise])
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
    let blockRest: Int?
    /// Rounds share the block's rest. Other sets can each have their own.
    let hasOwnRest: Bool
    @State private var weight: String

    init(target: Binding<SetTarget>, name: String, unit: WeightUnit, blockRest: Int?, hasOwnRest: Bool) {
        _target = target
        self.name = name
        self.unit = unit
        self.blockRest = blockRest
        self.hasOwnRest = hasOwnRest
        _weight = State(initialValue: target.wrappedValue.load?.text ?? "")
    }

    var body: some View {
        Picker(name, selection: $target.type) {
            ForEach(SetType.allCases, id: \.self) { Text($0.title) }
        }
        if let reps = target.reps {
            ValueStepper(
                title: "Reps", value: "\(reps)", range: 1...200, step: 1,
                amount: Binding(get: { target.reps ?? reps }, set: { target.reps = $0 }), spokenTitle: "\(name) reps", titleColor: Theme.text
            )
        } else if let seconds = target.seconds {
            ValueStepper(
                title: "Time", value: durationText(seconds), range: 5...3600, step: 5,
                amount: Binding(get: { target.seconds ?? seconds }, set: { target.seconds = $0 }), spokenTitle: "\(name) time", titleColor: Theme.text
            )
        } else if let meters = target.meters {
            ValueStepper(
                title: "\(name) distance", value: "\(Int(meters)) m", range: 10...50_000, step: meters >= 1000 ? 100 : 10,
                amount: Binding(get: { Int(target.meters ?? meters) }, set: { target.meters = Double($0) })
            )
        } else if let calories = target.calories {
            ValueStepper(
                title: "Calories", value: "\(calories) cal", range: 1...1_000, step: 1,
                amount: Binding(get: { target.calories ?? calories }, set: { target.calories = $0 }), spokenTitle: "\(name) calories", titleColor: Theme.text
            )
        }
        if hasOwnRest {
            Picker("Rest after", selection: $target.restSeconds) {
                Text(blockRest.map { "Block: \(durationText($0))" } ?? "Counts up").tag(Int?.none)
                ForEach(restChoices, id: \.self) { Text(durationText($0)).tag(Int?.some($0)) }
            }
            .accessibilityLabel("Rest after \(name)")
        }
        FieldRow(title: "Weight (\(shownUnit.rawValue))") {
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

    private var restChoices: [Int] {
        let usual = [30, 45, 60, 75, 90, 120, 150, 180, 240, 300]
        guard let own = target.restSeconds, !usual.contains(own) else { return usual }
        return (usual + [own]).sorted()
    }

    /// A typed weight keeps the unit it was typed in.
    private var shownUnit: WeightUnit {
        target.load?.unit ?? unit
    }
}
