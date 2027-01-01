import FlexCore
import SwiftUI

/// Adds one exercise to a saved or new workout, with last time's sets (S47).
struct QuickAddSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let exercise: Exercise
    let onAdd: (UndoMessage) -> Void
    let onNew: (Workout) -> Void
    @State private var last: LastPerformance?
    @State private var hasLooked = false
    @State private var error: String?

    var body: some View {
        NavigationStack {
            List {
                Section {
                    LabeledContent {
                        Text(planned).monospacedDigit().foregroundStyle(Theme.text)
                    } label: {
                        Text(last == nil ? "Starting sets" : "Last time’s sets").foregroundStyle(Theme.textSecondary)
                    }
                }
                .listRowBackground(Theme.surface)
                if let live = model.running {
                    Section {
                        Button("\(live.session.name), now", systemImage: "figure.strengthtraining.traditional") { add(to: live) }
                            .labelStyle(.wrapping)
                            .foregroundStyle(Theme.accentText)
                    } header: {
                        Text("Running workout").foregroundStyle(Theme.textSecondary)
                    }
                    .listRowBackground(Theme.surface)
                    .disabled(!hasLooked)
                }
                Section {
                    Button(newTitle, systemImage: "plus") {
                        // An unfinished workout is never thrown away, so it gets the exercise.
                        var draft = model.workoutDraft ?? Workout(name: "")
                        draft.blocks.append(block)
                        onNew(draft)
                        dismiss()
                    }
                    .labelStyle(.wrapping)
                    .foregroundStyle(Theme.text)
                    ForEach(model.workouts) { workout in
                        Button { add(to: workout) } label: { WorkoutLabel(workout: workout).contentShape(.rect) }
                            .buttonStyle(.plain)
                            .accessibilityHint("Adds \(exercise.name) to it")
                    }
                } header: {
                    Text("Add to").foregroundStyle(Theme.textSecondary)
                }
                .listRowBackground(Theme.surface)
                .disabled(!hasLooked)
            }
            .flexList()
            .navigationTitle("Add to workout")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            }
        }
        .flexStyle()
        .errorAlert($error)
        .task {
            last = await model.lastTime(exercise.id)
            hasLooked = true
        }
    }

    private var newTitle: String {
        guard let draft = model.workoutDraft else { return "New workout" }
        return draft.name.isEmpty ? "Unfinished workout" : "\(draft.name) (unfinished)"
    }

    private var block: Block { Block(quickAdding: exercise.id, last: last?.exercise) }

    /// "10, 9, 8 at 120 lb"
    private var planned: String {
        guard let planned = block.exercises.first else { return "" }
        let top = planned.targets.compactMap(\.load).max { $0.kilograms < $1.kilograms }
        return planned.summary + (top.map { " at \($0.text) \($0.unit.rawValue)" } ?? "")
    }

    private func add(to live: LiveModel) {
        live.add(exercise, block: block)
        if let added = live.workout.exercises.last?.id {
            onAdd(UndoMessage(text: "Added to \(live.session.name)") { [weak live] in live?.remove(added) })
        }
        dismiss()
    }

    private func add(to workout: Workout) {
        let model = model
        do {
            let own = try model.editable(workout) // a ready-made workout never changes
            var changed = own
            changed.blocks.append(block)
            try model.save(changed)
            onAdd(UndoMessage(text: own.id == workout.id ? "Added to \(workout.name)" : "Added to your copy of \(workout.name)") { try? model.save(own) })
            dismiss()
        } catch {
            self.error = error.localizedDescription
        }
    }
}

/// A workout's name, summary and tiny body map.
struct WorkoutLabel: View {
    @Environment(AppModel.self) private var model
    let workout: Workout

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(workout.name).font(.flexHeadline).foregroundStyle(Theme.text)
                    if workout.favoritedAt != nil {
                        Image(systemName: "heart.fill").font(.caption).foregroundStyle(Theme.strainOver).accessibilityLabel("Favorite")
                    }
                }
                Text(workout.summary).font(.flexSubheadline).foregroundStyle(Theme.textSecondary)
            }
            Spacer(minLength: 0)
            TinyBodyMap(muscles: model.workoutMuscles[workout.id] ?? [])
        }
    }
}
