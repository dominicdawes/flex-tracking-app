import FlexCore
import SwiftUI

/// One exercise of the running workout: its name and menu, then its sets.
struct ExerciseSection: View {
    @Environment(AppModel.self) private var app
    @AppStorage("effortScale") private var scale = EffortScale.rpe
    @AppStorage("liveButtons") private var showsButtons = false
    let live: LiveModel
    let exercise: SessionExercise
    let showsStart: Bool
    @Binding var undo: UndoMessage?
    /// Sheets belong to the whole screen. On a section, SwiftUI gives one to every row.
    let onPage: (LivePage) -> Void
    /// Interval sets stay closed until tapped, because the ring logs them.
    @State private var openedId: UUID?

    private var block: SessionBlock? { live.workout.block(of: exercise.id) }
    private var isInterval: Bool { block?.type.isInterval ?? false }

    private func isOpen(_ id: UUID) -> Bool {
        isInterval ? openedId == id : live.workout.state.currentSetId == id
    }

    var body: some View {
        Section {
            header.id(exercise.id)
            if let block, isInterval, showsStart, block.exercises.contains(where: { $0.sets.count < $0.targets.count }) { start(block) }
            ForEach(LiveSet.all(of: exercise, in: live)) { item in
                VStack(alignment: .leading, spacing: 0) {
                    SetRow(item: item, isOpen: isOpen(item.id), scale: scale) {
                        open(item.id)
                    } onDone: {
                        closeKeyboard()
                        live.toggleDone(item.id)
                    } onType: { type in
                        live.setType(type, of: item.id)
                    } onSides: {
                        live.edit(item.id) { entry in
                            if let right = entry.rightReps {
                                entry.reps = (entry.reps ?? 0) + right
                                entry.rightReps = nil
                            } else {
                                entry.rightReps = entry.reps ?? 0
                            }
                        }
                    } onCopy: {
                        live.copy(item.id)
                    } onNote: {
                        onPage(.setNote(item.id))
                    } onDelete: {
                        delete(item)
                    }
                    if isOpen(item.id) { SetEditor(live: live, exercise: exercise, item: item, scale: scale, bands: app.bands) }
                }
                .alignmentGuide(.listRowSeparatorLeading) { _ in 0 } // otherwise it starts at the first text
                .swipeActions(edge: .leading) {
                    Button("Copy", systemImage: "plus.square.on.square") { live.copy(item.id) }.tint(Theme.surfaceSelected)
                }
                .swipeActions(edge: .trailing) {
                    Button("Delete", systemImage: "trash") { delete(item) }.tint(Theme.error)
                }
            }
            Button("Add set", systemImage: "plus") { live.addSet(to: exercise.id) }
                .foregroundStyle(Theme.accentText)
                .frame(minHeight: 44)
                .buttonStyle(.plain)
        }
        .listRowBackground(Theme.surface)
        .listRowInsets(EdgeInsets(top: 8, leading: 12, bottom: 8, trailing: 8))
    }

    private func open(_ id: UUID) {
        openedId = openedId == id ? nil : id
        live.select(id)
    }

    private func delete(_ item: LiveSet) {
        guard let restore = live.delete(item.id) else { return }
        undo = UndoMessage(text: "\(item.name) deleted", undo: restore)
    }

    // MARK: Header

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    if let block, block.type != .straight {
                        Text(block.type.title).font(.flexFootnote).foregroundStyle(Theme.textSecondary)
                    }
                    Text(exercise.name).font(.flexTitle).foregroundStyle(Theme.text).accessibilityAddTraits(.isHeader)
                    if live.kind(exercise) == .machine { machineButton }
                    if let lastText { Text(lastText).font(.flexFootnote).foregroundStyle(Theme.textSecondary) }
                    if !exercise.goal.isEmpty { Text("Target: \(exercise.goal)").font(.flexFootnote).foregroundStyle(Theme.textSecondary) }
                    if !exercise.note.isEmpty { Text(exercise.note).font(.flexFootnote).foregroundStyle(Theme.text) }
                }
                Spacer(minLength: 0)
                Button(action: swap) {
                    Text("Alt")
                        .font(.flexSubheadlineMedium)
                        .foregroundStyle(Theme.text)
                        .padding(.horizontal, 12)
                        .frame(minWidth: 48, minHeight: 44)
                        .background(Theme.surfaceRaised, in: .capsule)
                        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(backup.map { "Swap \(exercise.name) for \($0.name)" } ?? "Swap \(exercise.name)")
                if !showsButtons {
                    Menu {
                        actions
                    } label: {
                        Image(systemName: "ellipsis")
                            .foregroundStyle(Theme.text)
                            .frame(width: 44, height: 44)
                            .contentShape(.rect)
                    }
                    .accessibilityLabel("\(exercise.name) options")
                }
            }
            if showsButtons {
                ScrollView(.horizontal) {
                    HStack(spacing: 8) { actions }
                        .buttonStyle(.bordered)
                        .tint(Theme.text)
                        .labelStyle(.iconOnly)
                        .controlSize(.large)
                }
                .scrollIndicators(.hidden)
            }
        }
    }

    /// Which machine is in use now, and where. The exercise itself stays the same.
    private var machineButton: some View {
        let load = exercise.equipmentBaseWeight.map { "\($0.text) \($0.unit.rawValue)" }
        let machine = [exercise.equipmentName, load].compactMap(\.self).joined(separator: ", ")
        let text = [live.session.gymName, machine.isEmpty ? "Set machine" : machine].compactMap(\.self).joined(separator: " · ")
        return Button { onPage(.machine(exercise)) } label: {
            HStack(spacing: 4) {
                Text(text).multilineTextAlignment(.leading)
                Image(systemName: "chevron.up.chevron.down").accessibilityHidden(true)
            }
            .font(.flexFootnote)
            .foregroundStyle(Theme.accentText)
            .frame(minHeight: 44)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Machine: \(text)")
        .accessibilityHint("Changes the machine or gym")
    }

    @ViewBuilder
    private var actions: some View {
        if backup != nil { Button("Pick another exercise", systemImage: "arrow.triangle.2.circlepath") { onPage(.swap(exercise)) } }
        Button("Note", systemImage: "note.text") { onPage(.note(exercise)) }
        Button("Last time", systemImage: "clock.arrow.circlepath") { onPage(.history(exercise)) }
        Button("Move up", systemImage: "arrow.up") { live.move(exercise.id, by: -1) }
        Button("Move down", systemImage: "arrow.down") { live.move(exercise.id, by: 1) }
        Button("Remove exercise", systemImage: "trash", role: .destructive) { onPage(.remove(exercise)) }
    }

    /// "Last time: 10, 9, 8 at 120 lb"
    private var lastText: String? {
        guard let last = live.workout.lastTimes[exercise.id]?.exercise.sets.filter({ $0.type != .warmUp }), !last.isEmpty else { return nil }
        let counts = last.map { set in
            set.reps.map(String.init) ?? set.seconds.map(durationText) ?? "\(Int(set.meters ?? 0)) m"
        }.joined(separator: ", ")
        let top = last.compactMap(\.load).max { $0.total.kilograms < $1.total.kilograms }?.selected
        let other = live.workout.lastTimes[exercise.id].flatMap { $0.isSameMachine ? nil : $0.exercise.equipmentName }
        return "Last time\(other.map { " on \($0)" } ?? ""): \(counts)" + (top.map { $0.hundredths == 0 ? "" : " at \($0.text) \($0.unit.rawValue)" } ?? "")
    }

    private func start(_ block: SessionBlock) -> some View {
        Button("Start \(block.type.title)") { live.startRun(block) }
            .buttonStyle(PrimaryButtonStyle())
            .alignmentGuide(.listRowSeparatorLeading) { _ in 0 }
    }

    // MARK: Alt (S9)

    private var backup: Exercise? {
        exercise.backupExerciseId.flatMap { app.exercise($0) }.flatMap { $0.archivedAt == nil ? $0 : nil }
    }

    /// One tap when the plan names a backup. Otherwise FLEX offers some.
    private func swap() {
        if let backup { live.swap(exercise.id, for: backup) } else { onPage(.swap(exercise)) }
    }
}

/// What an exercise's menu opens.
enum LivePage: Identifiable {
    case swap(SessionExercise), note(SessionExercise), history(SessionExercise), machine(SessionExercise), remove(SessionExercise)
    case setNote(UUID)

    var id: String {
        switch self {
        case .swap(let exercise): "swap \(exercise.id)"
        case .note(let exercise): "note \(exercise.id)"
        case .history(let exercise): "history \(exercise.id)"
        case .machine(let exercise): "machine \(exercise.id)"
        case .remove(let exercise): "remove \(exercise.id)"
        case .setNote(let id): "set \(id)"
        }
    }
}

struct LivePageView: View {
    @Environment(AppModel.self) private var app
    let live: LiveModel
    let page: LivePage

    var body: some View {
        switch page {
        case .swap(let exercise):
            SwapSheet(exercise: exercise) { live.swap(exercise.id, for: $0) }
        case .note(let exercise):
            NoteSheet(title: "Exercise note", text: exercise.note) { live.setNote($0, for: exercise.id) }
        case .history(let exercise):
            LastTimeSheet(name: exercise.name, last: live.workout.lastTimes[exercise.id])
        case .machine(let exercise):
            // The gym can change under the sheet, so read the exercise again.
            let current = live.workout.exercises.first { $0.id == exercise.id } ?? exercise
            MachinePicker(
                exerciseName: exercise.name, gymId: Binding(get: { live.session.gymId }, set: { live.setGym($0) }),
                selected: current.equipmentId,
                usual: exercise.exerciseId.flatMap { app.usualMachine(for: $0) }
            ) {
                try live.setMachine($0, for: current)
            }
        case .setNote(let id):
            NoteSheet(title: "Set note", text: live.entry(id).note) { note in live.edit(id) { $0.note = note } }
        case .remove:
            EmptyView() // a question, not a sheet
        }
    }
}

private struct SwapSheet: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    let exercise: SessionExercise
    let onPick: (Exercise) -> Void
    @State private var suggestions: [Exercise] = []
    @State private var showsAll = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(suggestions) { other in
                        Button { pick(other) } label: {
                            ExerciseLabel(exercise: other).frame(maxWidth: .infinity, alignment: .leading).contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                    }
                    Button("All exercises") { showsAll = true }.foregroundStyle(Theme.accentText)
                } header: {
                    Text("Same muscles and movement").foregroundStyle(Theme.textSecondary)
                } footer: {
                    Text("Your sets and reps stay. Weights start fresh.").foregroundStyle(Theme.textSecondary)
                }
                .listRowBackground(Theme.surface)
            }
            .flexList()
            .navigationTitle("Swap exercise")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            }
            .sheet(isPresented: $showsAll) { ExercisePicker { pick($0) } }
        }
        .flexStyle()
        .task {
            guard let known = exercise.exerciseId.flatMap({ app.exercise($0) }) else { return }
            let chosen = known.alternates.compactMap { app.exercise($0) }.filter { $0.archivedAt == nil }
            let library = app.activeExercises
            let more = await Task.detached { known.suggestedAlternates(from: library) }.value
            suggestions = chosen + more.filter { other in !chosen.contains { $0.id == other.id } }
        }
    }

    private func pick(_ other: Exercise) {
        onPick(other)
        dismiss()
    }
}

private struct LastTimeSheet: View {
    @Environment(\.dismiss) private var dismiss
    let name: String
    let last: LastPerformance?

    var body: some View {
        NavigationStack {
            List {
                if let last {
                    Section {
                        ForEach(last.exercise.sets) { set in
                            LabeledContent {
                                Text(numbers(set)).monospacedDigit().foregroundStyle(Theme.text)
                            } label: {
                                Text(set.type.title).foregroundStyle(Theme.textSecondary)
                            }
                        }
                    } header: {
                        Text([last.date.formatted(date: .abbreviated, time: .omitted), last.gymName].compactMap(\.self).joined(separator: " · "))
                            .foregroundStyle(Theme.textSecondary)
                    } footer: {
                        if !last.isSameMachine { Text("On another machine, so the weight may not compare.").foregroundStyle(Theme.textSecondary) }
                    }
                    .listRowBackground(Theme.surface)
                } else {
                    Text("You have not logged this exercise yet.").foregroundStyle(Theme.textSecondary).listRowBackground(Theme.surface)
                }
            }
            .flexList()
            .navigationTitle(name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
        .flexStyle()
        .presentationDetents([.medium, .large])
    }

    private func numbers(_ set: SetLog) -> String {
        let weight = set.load.map { "\($0.selected.text) \($0.selected.unit.rawValue)" }
        let amount = set.reps.map { "\($0) reps" } ?? set.seconds.map(durationText) ?? set.meters.map { "\(Int($0)) m" }
        return [weight, amount].compactMap(\.self).joined(separator: " × ")
    }
}
