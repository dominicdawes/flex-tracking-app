import FlexCore
import SwiftUI

struct ExerciseDetail: View {
    @Environment(AppModel.self) private var model
    @State private var edits = false
    @State private var picksRule = false
    @AppStorage("weightUnit") private var unit = WeightUnit.lb
    @State private var error: String?
    @State private var suggestions: [Exercise] = []
    @State private var adds = false
    @State private var undo: UndoMessage?
    /// A new workout to open once the sheet has closed.
    @State private var pendingWorkout: Workout?
    @State private var newWorkout: Workout?
    @State private var titleBottom: CGFloat = 0
    let id: UUID

    var body: some View {
        if let exercise = model.exercise(id) {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(exercise.name)
                            .font(.flexDisplay)
                            .foregroundStyle(Theme.text)
                            .accessibilityAddTraits(.isHeader)
                            .largeTitle(bottom: $titleBottom)
                        ExerciseGear(exercise: exercise)
                    }
                    DetailNotes(notes: exercise.notes ?? "", title: "Description")
                    ExerciseProgress(exerciseId: id)
                    ExerciseHistory(exerciseId: id)
                    if let art = ExerciseArt(exercise: exercise.name) { ExercisePictures(art: art).card() }
                    VStack(alignment: .leading, spacing: 16) {
                        BodyPairView(muscles: exercise.muscles)
                        MuscleText(title: "Primary", muscles: exercise.muscleTitles(.primary))
                        MuscleText(title: "Secondary", muscles: exercise.muscleTitles(.secondary))
                        MuscleText(title: "Auxiliary", muscles: exercise.muscleTitles(.auxiliary))
                    }
                    .card()
                    VStack(spacing: 12) {
                        fact("Category", exercise.category.title)
                        fact("Equipment", exercise.defaultEquipment.title)
                        if let pattern = exercise.pattern { fact("Movement", pattern.title) }
                        ProgressionRow(value: exercise.progression?.summary(in: unit) ?? "Same as the routine") { picksRule = true }
                    }
                    .card()
                    alternates(of: exercise)
                    Button(exercise.archivedAt == nil ? "Archive exercise" : "Return to library") {
                        toggleArchive(exercise)
                    }
                    .buttonStyle(SecondaryButtonStyle())
                    Text("Archiving hides an exercise from the library. Your history keeps it.")
                        .font(.flexFootnote)
                        .foregroundStyle(Theme.textSecondary)
                }
                .padding(16)
                .headerPage()
            }
            .collapsingHeader(exercise.name, below: titleBottom)
            .undoBanner($undo)
            .screenBackground(inTab: true) {
                Button("Add to workout") { adds = true }
                    .buttonStyle(PrimaryButtonStyle())
                    .dynamicTypeSize(...DynamicTypeSize.accessibility2)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
            }
            .sheet(isPresented: $adds, onDismiss: {
                newWorkout = pendingWorkout
                pendingWorkout = nil
            }) {
                QuickAddSheet(exercise: exercise) { undo = $0 } onNew: { pendingWorkout = $0 }
            }
            .fullScreenCover(item: $newWorkout) { draft in
                WorkoutBuilder(workout: model.workout(draft.id) ?? Workout(id: draft.id, name: ""), draft: draft) {
                    model.keepWorkout($0, of: draft.id)
                }
            }
            .onAppear {
                if LaunchOptions.current.detail == .quickAdd, undo == nil { adds = true }
                if LaunchOptions.current.detail == .progression { picksRule = true }
            }
            .sheet(isPresented: $picksRule) {
                ProgressionPicker(rule: exercise.progression, none: "Same as the routine", noneHelp: "A routine can have one rule for all of its exercises.") { rule in
                    var changed = exercise
                    changed.progression = rule
                    try model.save(changed)
                }
            }
            .navigationTitle("Exercise")
            .toolbar {
                ToolbarItem(placement: .primaryAction) { BookmarkButton(exercise: exercise) }
                ToolbarItem(placement: .primaryAction) { Button("Edit") { edits = true } }
            }
            .sheet(isPresented: $edits) { ExerciseEditor(exercise: exercise) }
            .errorAlert($error)
            .onChange(of: exercise, initial: true) {
                suggestions = exercise.suggestedAlternates(from: model.activeExercises, with: model.kinds)
            }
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
        let shown = chosen.isEmpty ? suggestions : chosen
        if !shown.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                Text(chosen.isEmpty ? "Suggested alternates" : "Alternates")
                    .font(.flexTitle)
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
    let muscles: [String]

    var body: some View {
        if !muscles.isEmpty {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.flexFootnote).foregroundStyle(Theme.textSecondary)
                Text(muscles.joined(separator: ", ")).foregroundStyle(Theme.text)
            }
            .accessibilityElement(children: .combine)
        }
    }
}
