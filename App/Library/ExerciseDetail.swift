import FlexCore
import SwiftUI

struct ExerciseDetail: View {
    @Environment(AppModel.self) private var model
    @State private var edits = false
    @State private var error: String?
    let id: UUID

    var body: some View {
        if let exercise = model.exercise(id) {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    Text(exercise.name)
                        .font(.largeTitle)
                        .foregroundStyle(Theme.text)
                        .accessibilityAddTraits(.isHeader)
                    VStack(alignment: .leading, spacing: 16) {
                        BodyPairView(muscles: exercise.muscles)
                        MuscleText(title: "Primary", muscles: exercise.muscles(.primary))
                        MuscleText(title: "Secondary", muscles: exercise.muscles(.secondary))
                    }
                    .card()
                    VStack(spacing: 12) {
                        fact("Category", exercise.category.title)
                        fact("Equipment", exercise.defaultEquipment.title)
                        if let pattern = exercise.pattern { fact("Movement", pattern.title) }
                    }
                    .card()
                    alternates(of: exercise)
                    Button(exercise.archivedAt == nil ? "Archive exercise" : "Return to library") {
                        toggleArchive(exercise)
                    }
                    .buttonStyle(SecondaryButtonStyle())
                    Text("Archiving hides an exercise from the library. Your history keeps it.")
                        .font(.footnote)
                        .foregroundStyle(Theme.textSecondary)
                }
                .padding(16)
            }
            .background(ScreenBackground())
            .navigationTitle("Exercise")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Edit") { edits = true } }
            .sheet(isPresented: $edits) { ExerciseEditor(exercise: exercise) }
            .errorAlert($error)
        }
    }

    private func fact(_ name: String, _ value: String) -> some View {
        LabeledContent {
            Text(value).foregroundStyle(Theme.text)
        } label: {
            Text(name).foregroundStyle(Theme.textSecondary)
        }
    }

    @ViewBuilder
    private func alternates(of exercise: Exercise) -> some View {
        let chosen = exercise.alternates.compactMap(model.exercise)
        let shown = chosen.isEmpty ? exercise.suggestedAlternates(from: model.activeExercises) : chosen
        if !shown.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                Text(chosen.isEmpty ? "Suggested alternates" : "Alternates")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(Theme.text)
                    .accessibilityAddTraits(.isHeader)
                ForEach(shown) { alternate in
                    NavigationLink(value: alternate.id) {
                        HStack {
                            ExerciseLabel(exercise: alternate)
                            Spacer()
                            Image(systemName: "chevron.right")
                                .foregroundStyle(Theme.textSecondary)
                                .accessibilityHidden(true)
                        }
                        .frame(minHeight: 44)
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                }
            }
            .card()
        }
    }

    private func toggleArchive(_ exercise: Exercise) {
        var changed = exercise
        changed.archivedAt = exercise.archivedAt == nil ? Date() : nil
        do { try model.save(changed) } catch { self.error = error.localizedDescription }
    }
}

struct MuscleText: View {
    let title: String
    let muscles: [Muscle]

    var body: some View {
        if !muscles.isEmpty {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.footnote).foregroundStyle(Theme.textSecondary)
                Text(muscles.map(\.title).joined(separator: ", ")).foregroundStyle(Theme.text)
            }
            .accessibilityElement(children: .combine)
        }
    }
}
