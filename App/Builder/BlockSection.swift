import FlexCore
import SwiftUI

/// One block in the builder: its timing, its exercises and a button to add more.
struct BlockSection: View {
    @Environment(AppModel.self) private var model
    @Binding var block: Block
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
            if block.type.usesRounds, block.type != .amrap {
                stepper("Rounds", value: "\(block.rounds)", range: 1...50, step: 1, amount: Binding(
                    get: { block.rounds }, set: { block.setRounds($0) }
                ))
            }
            if let work = block.workSeconds {
                stepper(workTitle, value: durationText(work), range: 5...3600, step: work >= 300 ? 60 : 5, amount: Binding(
                    get: { block.workSeconds ?? work }, set: { block.setWorkSeconds($0) }
                ))
            }
            if let rest = block.restSeconds {
                stepper("Rest", value: durationText(rest), range: 0...900, step: rest >= 60 ? 15 : 5, amount: Binding(
                    get: { block.restSeconds ?? rest }, set: { block.restSeconds = $0 }
                ))
            }
            ForEach(block.exercises) { exercise in
                NavigationLink(value: exercise.id) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(model.exercise(exercise.exerciseId)?.name ?? "Missing exercise")
                            .foregroundStyle(Theme.text)
                        Text(exercise.summary)
                            .font(.flexSubheadline.monospacedDigit())
                            .foregroundStyle(Theme.textSecondary)
                    }
                }
                .accessibilityHint("Edits its sets")
            }
            .onDelete { block.exercises.remove(atOffsets: $0) }
            if block.canAddExercise {
                Button(action: onAdd) { Label("Add exercise", systemImage: "plus") }
                    .foregroundStyle(Theme.text)
                    .frame(minHeight: 44)
                    .accessibilityLabel("Add exercise to \(block.type.title)")
            }
        }
        .listRowBackground(Theme.surface)
    }

    private var workTitle: String {
        switch block.type {
        case .amrap: "Time limit"
        case .emom: "New round every"
        default: "Work"
        }
    }

    private func stepper(
        _ title: String, value: String, range: ClosedRange<Int>, step: Int, amount: Binding<Int>
    ) -> some View {
        Stepper(value: amount, in: range, step: step) {
            LabeledContent {
                Text(value).monospacedDigit().foregroundStyle(Theme.text)
            } label: {
                Text(title).foregroundStyle(Theme.textSecondary)
            }
        }
        .accessibilityLabel(title)
        .accessibilityValue(value)
    }
}

struct BlockTypePicker: View {
    @Environment(\.dismiss) private var dismiss
    let onPick: (BlockType) -> Void

    var body: some View {
        NavigationStack {
            List(BlockType.allCases, id: \.self) { type in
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
                .listRowBackground(Theme.surface)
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
}
