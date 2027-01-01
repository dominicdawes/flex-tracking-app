import FlexCore
import SwiftUI

/// A saved workout: what it works and what is planned (S57). Start is one tap away.
struct WorkoutPage: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var edits: Editing?
    @State private var usual: Int?
    @State private var error: String?
    @State private var titleBottom: CGFloat = 0
    /// Becomes the copy's once the user changes a ready-made workout.
    @State private var id: UUID
    @State private var asksToCopy = false
    @State private var shared: PlanShare?

    init(id: UUID) { _id = State(initialValue: id) }

    private struct Editing: Identifiable {
        let workout: Workout, draft: Workout?
        var id: UUID { workout.id }
    }

    var body: some View {
        Group {
            if let workout = model.workout(id) { content(workout) } else { ScreenBackground() }
        }
        .fullScreenCover(item: $edits, onDismiss: { if model.workout(id) == nil { dismiss() } }) { editing in
            WorkoutBuilder(workout: editing.workout, draft: editing.draft) { model.keepWorkout($0, of: editing.id) }
        }
    }

    private func content(_ workout: Workout) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                DetailHeader(
                    pose: workout.pose, label: "\(workout.type.title) workout", title: workout.name,
                    muscles: model.workoutMuscles[id] ?? [], creator: workout.createdBy, isReceived: workout.receivedAt != nil, titleBottom: $titleBottom
                )
                .overlay(alignment: .topTrailing) { more(workout) }
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        PartLabel(text: "Workout overview")
                        Spacer(minLength: 0)
                        DictionaryLink()
                    }
                    FactRow(facts: facts(workout))
                    if let gym = model.gym(workout.gymId) { Text("At \(gym.name)").foregroundStyle(Theme.textSecondary) }
                    DetailNotes(notes: workout.notes, title: "Description")
                }
                if !workout.blocks.isEmpty {
                    VStack(alignment: .leading, spacing: 12) {
                        PartLabel(text: "Workout details")
                        ForEach(workout.blocks) { block($0) }
                    }
                    .padding(.top, 8)
                }
            }
            .padding(16)
            .headerPage()
        }
        .collapsingHeader(workout.name, below: titleBottom)
        .screenBackground(inTab: true) {
            Button(model.running == nil ? "Start workout" : "Continue workout") { start(workout) }
                .buttonStyle(PrimaryButtonStyle())
                .dynamicTypeSize(...DynamicTypeSize.accessibility2)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
        }
        .navigationTitle("Workout")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("Edit", systemImage: "pencil") {
                    if workout.createdBy == .flex { asksToCopy = true } else { edits = Editing(workout: workout, draft: model.unfinished(workout)) }
                }
                .tint(Theme.text)
                .confirmationDialog("This is a ready-made workout", isPresented: $asksToCopy, titleVisibility: .visible) {
                    Button("Edit a copy") { editCopy(of: workout) }
                } message: {
                    Text("Your changes go into a copy of its plan, named Adjusted. The original stays as it is.")
                }
            }
        }
        .errorAlert($error)
        .sheet(item: $shared) { PlanShareSheet(share: $0) }
        .task(id: model.running == nil) { usual = await model.usualSeconds()[id] }
    }

    /// Below Edit, on the picture, so all three are in one column.
    private func more(_ workout: Workout) -> some View {
        VStack(spacing: 12) {
            FavoriteButton(workout: workout)
            Menu {
                Button("Send to a FLEX user", systemImage: "square.and.arrow.up") { shared = .plan(model.planFile(workout), .file) }
                Button("PDF", systemImage: "doc.richtext") { shared = .plan(model.planFile(workout), .pdf) }
            } label: {
                PageIcon(symbol: "square.and.arrow.up")
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Share workout")
        }
        .padding(.top, -14) // the same gap as between these two, and in line with the bar
    }

    private func facts(_ workout: Workout) -> [FactRow.Fact] {
        let planned = workout.length.seconds, minutes = max(1, Int((Double(usual ?? planned) / 60).rounded()))
        var facts = [
            FactRow.Fact(name: "Exercises", value: "\(workout.blocks.reduce(0) { $0 + $1.exercises.count })"),
            FactRow.Fact(name: "Sets", value: "\(workout.blocks.flatMap(\.exercises).reduce(0) { $0 + $1.targets.count })"),
        ]
        if (usual ?? planned) > 0 { facts.append(FactRow.Fact(name: usual == nil ? "About" : "Usually", value: "\(minutes) min")) }
        return facts
    }

    private func block(_ block: Block) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 0) {
                Text(block.type.title).font(.flexTitle).foregroundStyle(Theme.text).accessibilityAddTraits(.isHeader)
                ExplainButton(block: block.type)
            }
            ForEach(block.exercises) { planned in
                if let exercise = model.exercise(planned.exerciseId) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(exercise.name).foregroundStyle(Theme.text)
                        Text([planned.summary, planned.goal].filter { !$0.isEmpty }.joined(separator: " · "))
                            .font(.flexSubheadline).foregroundStyle(Theme.textSecondary)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
        .card()
    }

    private func editCopy(of workout: Workout) {
        do {
            let copy = try model.editable(workout)
            id = copy.id
            edits = Editing(workout: copy, draft: nil)
        } catch {
            self.error = error.localizedDescription
        }
    }

    private func start(_ workout: Workout) {
        Task {
            do { try await model.start(workout.id) } catch { self.error = error.localizedDescription }
        }
    }
}
