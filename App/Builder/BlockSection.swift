import FlexCore
import SwiftUI

/// One block in the builder: its timing, its exercises and a button to add more.
struct BlockSection: View {
    @Environment(AppModel.self) private var model
    @Binding var block: Block
    let gymId: UUID?
    let onAdd: () -> Void
    let onDelete: () -> Void

    var body: some View {
        Section {
            HStack {
                Text(block.type.title)
                    .font(.flexHeadline)
                    .foregroundStyle(Theme.text)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Button("Remove \(block.type.title)", systemImage: "trash", action: onDelete)
                    .labelStyle(.iconOnly)
                    .buttonStyle(.borderless)
                    .foregroundStyle(Theme.textSecondary)
                    .frame(minWidth: 44, minHeight: 44)
            }
            ForEach(block.exercises) { exercise in
                NavigationLink(value: WorkoutBuilder.Page.exercise(exercise.id)) { row(exercise) }
                    .accessibilityHint("Edits its sets")
            }
            .onDelete { block.exercises.remove(atOffsets: $0) }
            if block.canAddExercise {
                Button(action: onAdd) { Label("Add exercise", systemImage: "plus") }
                    .labelStyle(.wrapping)
                    .foregroundStyle(Theme.text)
                    .frame(minHeight: 44)
                    .accessibilityLabel("Add exercise to \(block.type.title)")
            }
            timing
        }
        .listRowBackground(Theme.surface)
    }

    private func row(_ planned: BlockExercise) -> some View {
        let exercise = model.exercise(planned.exerciseId)
        let machine = model.machine(for: planned, at: gymId)
        return HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(exercise?.name ?? "Missing exercise").foregroundStyle(Theme.text)
                Text([planned.summary, planned.goal, machine?.fullName ?? ""].filter { !$0.isEmpty }.joined(separator: " · "))
                    .font(.flexSubheadline.monospacedDigit())
                    .foregroundStyle(Theme.textSecondary)
            }
            Spacer(minLength: 0)
            TinyBodyMap(muscles: exercise?.muscles ?? [])
        }
    }

    @ViewBuilder
    private var timing: some View {
        if block.type.usesRounds, block.type != .amrap {
            ValueStepper(title: "Rounds", value: "\(block.rounds)", range: 1...50, step: 1, amount: Binding(
                get: { block.rounds }, set: { block.setRounds($0) }
            ))
        }
        if let work = block.workSeconds {
            ValueStepper(title: workTitle, value: durationText(work), range: 5...3600, step: work >= 300 ? 60 : 5, amount: Binding(
                get: { block.workSeconds ?? work }, set: { block.setWorkSeconds($0) }
            ))
        }
        if block.type != .emom, block.type != .amrap {
            OptionalTime(title: "Set rest", usual: block.type.usualRestSeconds, range: 0...900, seconds: $block.restSeconds)
            if block.restSeconds == nil {
                Text(block.type.isInterval ? "No rest between stations." : "A clock counts up from your last set.")
                    .font(.flexFootnote)
                    .foregroundStyle(Theme.textSecondary)
            }
        }
        if block.type.isInterval {
            NavigationLink(value: WorkoutBuilder.Page.options(block.id)) {
                LabeledContent {
                    Text(block.length.text ?? "").foregroundStyle(Theme.textSecondary)
                } label: {
                    Text("Timing and order").foregroundStyle(Theme.text)
                }
            }
        }
    }

    private var workTitle: String {
        switch block.type {
        case .amrap: "Time limit"
        case .emom: "New round every"
        default: "Work"
        }
    }
}

/// The break between two blocks, for changing shoes, machines or places. A clock
/// counts up, unless the user wants a limit.
struct BreakSection: View {
    @Binding var seconds: Int?
    let after: String

    var body: some View {
        Section {
            Toggle("Limit the break", isOn: Binding(get: { seconds != nil }, set: { seconds = $0 ? Block.usualBreak : nil }))
                .foregroundStyle(Theme.text)
                .accessibilityLabel("Limit the break after \(after)")
            if let limit = seconds {
                ValueStepper(
                    title: "Break", value: limit > 0 ? durationText(limit) : "None", range: 0...RestTimer.longest, step: 30,
                    amount: Binding(get: { seconds ?? limit }, set: { seconds = $0 }), spokenTitle: "Break after \(after)"
                )
            } else {
                Text("A clock counts up. The workout’s length counts on \(durationText(Block.usualBreak)).")
                    .font(.flexFootnote)
                    .foregroundStyle(Theme.textSecondary)
            }
        }
        .listRowBackground(Color.clear)
    }
}

struct BlockTypePicker: View {
    @Environment(\.dismiss) private var dismiss
    /// Decides which block types come first.
    let workoutType: WorkoutType
    let onPick: (BlockType) -> Void

    var body: some View {
        NavigationStack {
            List {
                section("For \(workoutType.title)", workoutType.suggestedBlocks)
                section("Other blocks", workoutType.otherBlocks)
            }
            .flexList()
            .navigationTitle("Add a block")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            }
        }
        .flexStyle()
    }

    private func section(_ title: String, _ types: [BlockType]) -> some View {
        Section {
            ForEach(types, id: \.self) { type in
                Button {
                    onPick(type)
                    dismiss()
                } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(type.title).font(.flexHeadline).foregroundStyle(Theme.text)
                        Text(type.explanation).font(.flexSubheadline).foregroundStyle(Theme.textSecondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(type.title)
                .accessibilityHint(type.explanation)
            }
        } header: {
            Text(title).foregroundStyle(Theme.textSecondary)
        }
        .listRowBackground(Theme.surface)
    }
}
