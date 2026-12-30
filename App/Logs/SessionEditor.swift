import FlexCore
import FlexStore
import SwiftUI

extension AppModel {
    /// A workout done on paper, filled in from its plan and last time. Nil starts an empty one.
    func pastWorkout(from workout: Workout?) async -> SessionEdit {
        let planned = (workout?.length.seconds ?? 0) / 60, minutes = planned > 0 ? planned : 60
        // An hour ago at most, so that it has already ended.
        let start = Date.now - Double(max(minutes, 60)) * 60
        guard let workout else { return SessionEdit(Session(name: "Workout", start: start), isNew: true) }
        let gym = workout.gymId.flatMap(gym)
        let session = Session(
            starting: workout, exercises: Dictionary(exercises.map { ($0.id, $0) }) { first, _ in first },
            equipment: Dictionary(equipment.map { ($0.id, $0) }) { first, _ in first }, gym: gym, at: start
        )
        let store = store
        let live = await Task.detached { try? LiveModel.load(session, from: store) }.value ?? LiveWorkout(session)
        let unit = UserDefaults.standard.string(forKey: "weightUnit").flatMap(WeightUnit.init) ?? .lb
        return SessionEdit(logging: live, minutes: minutes) { exercise in
            live.setup(exercise, kind: self.kind(of: exercise), unit: unit, bar: exercise.exerciseId.flatMap(self.exercise)?.bar)
        }
    }

    func kind(of exercise: SessionExercise) -> EquipmentKind {
        exercise.exerciseId.flatMap(self.exercise)?.defaultEquipment ?? .other
    }

    /// Saves a corrected or added workout. Every total is worked out again.
    func save(_ edit: SessionEdit) throws {
        try store.save(edit.result)
        historyChanged()
    }

    func deleteSession(_ id: UUID) throws {
        try store.deleteSession(id)
        Task { await HeartFiles.shared.delete(id) }
        historyChanged()
    }
}

/// Corrects a finished workout, or logs one from paper (N3).
struct SessionEditor: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @AppStorage("weightUnit") private var unit = WeightUnit.lb
    @State private var edit: SessionEdit
    @State private var minutes: String
    @State private var picksExercise = false
    @State private var asksToLeave = false
    @State private var error: String?
    @FocusState private var isTyping: Bool
    private let zone: TimeZone

    init(edit: SessionEdit) {
        _edit = State(initialValue: edit)
        _minutes = State(initialValue: "\(edit.minutes)")
        zone = TimeZone(identifier: edit.session.timeZone) ?? .current
    }

    var body: some View {
        let problem = edit.problem(at: .now)
        NavigationStack {
            List {
                Section {
                    FieldRow(title: "Name") { TextField("Workout name", text: $edit.name).multilineTextAlignment(.trailing).accessibilityLabel("Workout name") }
                    DatePicker("Started", selection: $edit.start, in: ...Date.now)
                    FieldRow(title: "Minutes") {
                        TextField("60", text: $minutes).keyboardType(.numberPad).multilineTextAlignment(.trailing).accessibilityLabel("Minutes")
                    }
                } footer: {
                    if let problem { Text(problem).foregroundStyle(Theme.warningText) }
                }
                .listRowBackground(Theme.surface)
                ForEach(edit.session.blocks.flatMap(\.exercises)) { exercise in
                    Section {
                        ForEach(rows(exercise)) { row in
                            SetFields(row: row, set: edit.set(row.id), unit: unit, kind: model.kind(of: exercise), base: exercise.equipmentBaseWeight) { change in
                                edit.change(row.id, change)
                            }
                        }
                        .onDelete { places in
                            let ids = places.map { exercise.sets[$0].id }
                            ids.forEach { edit.delete(set: $0) }
                        }
                        Button("Add set", systemImage: "plus") { edit.addSet(to: exercise.id) }.foregroundStyle(Theme.accentText)
                    } header: {
                        HStack {
                            Text(exercise.name).font(.flexHeadline).foregroundStyle(Theme.text)
                            Spacer(minLength: 8)
                            Button { edit.delete(exercise: exercise.id) } label: {
                                Image(systemName: "trash").foregroundStyle(Theme.textSecondary).frame(width: 44, height: 44).contentShape(.rect)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Remove \(exercise.name)")
                        }
                        .textCase(nil)
                    }
                    .listRowBackground(Theme.surface)
                }
                Section {
                    Button("Add exercise", systemImage: "plus") { picksExercise = true }.foregroundStyle(Theme.accentText)
                    TextField("Notes", text: $edit.notes, axis: .vertical)
                }
                .listRowBackground(Theme.surface)
            }
            .focused($isTyping)
            .flexList()
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(edit.isNew ? "Log past workout" : "Edit workout")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { if edit.hasChanges { asksToLeave = true } else { dismiss() } }
                }
                ToolbarItem(placement: .confirmationAction) { Button("Save", action: save).disabled(problem != nil || !edit.hasChanges) }
            }
            .confirmationDialog("Leave without saving?", isPresented: $asksToLeave, titleVisibility: .visible) {
                Button(edit.isNew ? "Discard workout" : "Discard changes", role: .destructive) { dismiss() }
            }
        }
        .environment(\.timeZone, zone) // a workout keeps the clock of where it happened
        .flexStyle()
        .interactiveDismissDisabled(edit.hasChanges)
        .onChange(of: minutes) { edit.minutes = Int(minutes) ?? 0 }
        .sheet(isPresented: $picksExercise) { ExercisePicker { edit.add($0) } }
        .errorAlert($error)
    }

    private func rows(_ exercise: SessionExercise) -> [SetFields.Row] {
        var count = 0
        return exercise.sets.map { set in
            if set.type == .working { count += 1 }
            return SetFields.Row(id: set.id, name: set.type == .working ? "Set \(count)" : set.type.title)
        }
    }

    private func save() {
        do {
            try model.save(edit)
            dismiss()
        } catch { self.error = error.localizedDescription }
    }
}

/// One set as two text fields, which is quicker than steppers for copying from paper.
private struct SetFields: View {
    struct Row: Identifiable {
        let id: UUID
        let name: String
    }

    private enum Measure { case reps, seconds, meters, calories }

    @State private var weight: String
    @State private var amount: String
    let row: Row
    let kind: EquipmentKind
    let base: Weight?
    let onChange: ((inout SetEntry) -> Void) -> Void
    private let load: Load?
    private let unit: WeightUnit
    private let measure: Measure

    init(row: Row, set: SetLog?, unit: WeightUnit, kind: EquipmentKind, base: Weight?, onChange: @escaping ((inout SetEntry) -> Void) -> Void) {
        self.row = row
        self.kind = kind
        self.base = base
        self.onChange = onChange
        load = set?.load
        self.unit = set?.load?.total.unit ?? unit
        let entry = set.map(SetEntry.init)
        measure = entry?.reps != nil ? .reps : entry?.seconds != nil ? .seconds : entry?.meters != nil ? .meters : entry?.calories != nil ? .calories : .reps
        let number = entry.flatMap { $0.reps ?? $0.seconds ?? $0.meters.map { Int($0) } ?? $0.calories }
        _weight = State(initialValue: set?.load.map { $0.selected.text } ?? "")
        _amount = State(initialValue: number.map(String.init) ?? "")
    }

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 12) {
                name
                Spacer(minLength: 8)
                fields
            }
            VStack(alignment: .leading, spacing: 8) {
                name
                fields
            }
        }
        .foregroundStyle(Theme.text)
        .onChange(of: weight) { setWeight() }
        .onChange(of: amount) { setAmount() }
    }

    private var name: some View { Text(row.name).foregroundStyle(Theme.textSecondary) }

    private var fields: some View {
        HStack(spacing: 8) {
            field($weight, "0", "\(row.name) weight").keyboardType(kind == .bodyweight ? .numbersAndPunctuation : .decimalPad)
            Text(unit.rawValue).foregroundStyle(Theme.textSecondary)
            field($amount, "0", "\(row.name) \(word)").keyboardType(.numberPad)
            Text(word).foregroundStyle(Theme.textSecondary)
        }
        .fixedSize()
    }

    private var word: String {
        switch measure {
        case .reps: "reps"
        case .seconds: "s"
        case .meters: "m"
        case .calories: "cal"
        }
    }

    private func field(_ text: Binding<String>, _ hint: String, _ label: String) -> some View {
        TextField(hint, text: text)
            .multilineTextAlignment(.center)
            .monospacedDigit()
            .frame(width: 64)
            .frame(minHeight: 44)
            .background(Theme.surfaceRaised, in: .rect(cornerRadius: 10))
            .accessibilityLabel(label)
    }

    private func setWeight() {
        let typed = weight.replacingOccurrences(of: ",", with: ".")
        let picked = Weight(text: typed, unit: unit), last = load, kind = kind, base = base, unit = unit
        onChange { entry in
            guard !typed.isEmpty else { return entry.load = nil }
            guard let picked, picked != entry.load?.selected else { return }
            entry.load = LoadSetup(kind: kind, unit: unit, base: base, last: last).load(selected: picked).keepingBands(of: last)
        }
    }

    private func setAmount() {
        let number = Int(amount) ?? 0, measure = measure
        onChange { entry in
            switch measure {
            case .reps: entry.reps = number
            case .seconds: entry.seconds = number
            case .meters: entry.meters = Double(number)
            case .calories: entry.calories = number
            }
        }
    }
}

/// Which workout was done on paper. Saved ones fill in their sets.
struct PastWorkoutPicker: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let onPick: (SessionEdit) -> Void
    /// The ones done last, newest first. Nil until they are loaded.
    @State private var recent: [Workout]?

    var body: some View {
        NavigationStack {
            List {
                Section { Button("Log workout manually", systemImage: "plus") { pick(nil) }.foregroundStyle(Theme.accentText) } footer: {
                    Text("Starts empty. You add each exercise and set.")
                }
                .listRowBackground(Theme.surface)
                // Both at once, so no row moves under a finger.
                if let recent {
                    let others = model.workouts.filter { workout in !recent.contains { $0.id == workout.id } }
                    if !recent.isEmpty { section("Recents", recent, isLast: others.isEmpty) }
                    if !others.isEmpty { section(recent.isEmpty ? "Your workouts" : "Other workouts", others, isLast: true) }
                }
            }
            .flexList()
            .navigationTitle("Which workout?")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
        }
        .flexStyle()
        .task {
            let ids = await model.startList().recent
            recent = ids.compactMap { id in model.workouts.first { $0.id == id } }
        }
    }

    private func section(_ title: String, _ workouts: [Workout], isLast: Bool) -> some View {
        Section {
            ForEach(workouts) { workout in
                Button { pick(workout) } label: {
                    WorkoutLabel(workout: workout).frame(maxWidth: .infinity, alignment: .leading).contentShape(.rect)
                }
                .buttonStyle(.plain)
            }
        } header: {
            Text(title).font(.flexHeadline).foregroundStyle(Theme.text).textCase(nil)
        } footer: {
            if isLast { Text("FLEX fills in the sets from your plan and last time. Change what was different.") }
        }
        .listRowBackground(Theme.surface)
    }

    private func pick(_ workout: Workout?) {
        Task {
            onPick(await model.pastWorkout(from: workout))
            dismiss()
        }
    }
}
