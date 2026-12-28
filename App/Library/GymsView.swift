import FlexCore
import SwiftUI

enum GymRoute: Hashable { case all, gym(UUID) }

/// "My gyms" in Profile: every gym, and what the user trains on there (S26).
struct GymsView: View {
    @Environment(AppModel.self) private var model
    @State private var name = ""
    @State private var error: String?

    var body: some View {
        List {
            Section {
                ForEach(model.activeGyms) { gym in
                    let count = model.picks(at: gym.id).count
                    NavigationLink(value: GymRoute.gym(gym.id)) {
                        LabeledContent(gym.name, value: "\(count) \(count == 1 ? "machine" : "machines")")
                    }
                }
                if model.activeGyms.isEmpty { Text("No gyms yet").foregroundStyle(Theme.textSecondary) }
            } footer: {
                Text("Each gym keeps the machine you use for each exercise, with its unloaded weight.").foregroundStyle(Theme.textSecondary)
            }
            .listRowBackground(Theme.surface)
            Section {
                TextField("New gym name", text: $name).submitLabel(.done).onSubmit(add)
                Button("Add gym", action: add)
                    .foregroundStyle(canAdd ? Theme.accentText : Theme.textSecondary)
                    .disabled(!canAdd)
            }
            .listRowBackground(Theme.surface)
        }
        .flexList()
        .scrollDismissesKeyboard(.immediately)
        .navigationTitle("My gyms")
        .navigationBarTitleDisplayMode(.inline)
        .errorAlert($error)
    }

    private var trimmed: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }

    private var canAdd: Bool {
        !trimmed.isEmpty && !model.activeGyms.contains { $0.name.localizedCaseInsensitiveCompare(trimmed) == .orderedSame }
    }

    private func add() {
        guard canAdd else { return }
        do {
            try model.save(Gym(name: trimmed))
            name = ""
        } catch {
            self.error = error.localizedDescription
        }
    }
}

struct GymPage: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var error: String?
    @State private var asksToRemove = false
    @State private var picksExercise = false
    /// Opens the machine sheet once the exercise sheet has closed.
    @State private var picked: Exercise?
    @State private var exercise: Exercise?
    let id: UUID

    var body: some View {
        List {
            Section {
                TextField("Gym name", text: $name).submitLabel(.done).onSubmit(rename).accessibilityLabel("Gym name")
            }
            .listRowBackground(Theme.surface)
            Section {
                ForEach(model.picks(at: id)) { pick in
                    Button { exercise = pick.exercise } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(pick.exercise.name).foregroundStyle(Theme.text)
                            Text(detail(pick.machine)).font(.flexFootnote).foregroundStyle(Theme.textSecondary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .swipeActions { Button("Remove") { forget(pick) }.tint(Theme.errorText) }
                    .accessibilityAction(named: "Remove") { forget(pick) }
                }
                Button("Add a machine", systemImage: "plus") { picksExercise = true }.foregroundStyle(Theme.accentText)
            } header: {
                Text("Machines").foregroundStyle(Theme.textSecondary)
            } footer: {
                Text("Pick an exercise, then the machine you do it on here.").foregroundStyle(Theme.textSecondary)
            }
            .listRowBackground(Theme.surface)
            Section {
                Button("Remove gym") { asksToRemove = true }
                    .foregroundStyle(Theme.errorText)
                    .confirmationDialog("Remove this gym?", isPresented: $asksToRemove, titleVisibility: .visible) {
                        Button("Remove gym", role: .destructive, action: remove)
                    } message: {
                        Text("Your history keeps its name.")
                    }
            }
            .listRowBackground(Theme.surface)
        }
        .flexList()
        .scrollDismissesKeyboard(.immediately)
        .navigationTitle("Gym")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { if name.isEmpty { name = model.gym(id)?.name ?? "" } }
        .onDisappear(perform: rename)
        .sheet(isPresented: $picksExercise, onDismiss: {
            exercise = picked
            picked = nil
        }) {
            ExercisePicker { picked = $0 }
        }
        .sheet(item: $exercise) { ExerciseMachinePicker(exercise: $0, gymId: id) }
        .errorAlert($error)
    }

    private func detail(_ machine: Equipment) -> String {
        [machine.fullName, machine.baseWeight.map { "\($0.text) \($0.unit.rawValue) unloaded" }].compactMap(\.self).joined(separator: ", ")
    }

    /// An empty name goes back to the old one.
    private func rename() {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard var gym = model.gym(id) else { return }
        if trimmed.isEmpty { return name = gym.name }
        guard gym.name != trimmed else { return }
        gym.name = trimmed
        run { try model.save(gym) }
    }

    private func forget(_ pick: AppModel.GymPick) {
        run { try model.remember(machine: nil, for: pick.exercise.id, at: id) }
    }

    private func remove() {
        guard var gym = model.gym(id) else { return }
        gym.archivedAt = .now
        run {
            try model.save(gym)
            dismiss()
        }
    }

    private func run(_ action: () throws -> Void) {
        do { try action() } catch { self.error = error.localizedDescription }
    }
}
