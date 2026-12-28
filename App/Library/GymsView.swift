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
                    let count = model.machines(at: gym.id).count
                    NavigationLink(value: GymRoute.gym(gym.id)) {
                        LabeledContent(gym.name, value: "\(count) \(count == 1 ? "machine" : "machines")")
                    }
                }
                if model.activeGyms.isEmpty { Text("No gyms yet").foregroundStyle(Theme.textSecondary) }
            } footer: {
                Text("Each gym has its own machines, so the same exercise records the right weight wherever you train.").foregroundStyle(Theme.textSecondary)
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
    @State private var machine: Equipment?
    let id: UUID

    var body: some View {
        List {
            Section {
                TextField("Gym name", text: $name).submitLabel(.done).onSubmit(rename).accessibilityLabel("Gym name")
            }
            .listRowBackground(Theme.surface)
            Section {
                ForEach(model.machines(at: id)) { item in
                    Button { machine = item } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(item.fullName).foregroundStyle(Theme.text)
                            Text(detail(item)).font(.flexFootnote).foregroundStyle(Theme.textSecondary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                }
                Button("Add a machine", systemImage: "plus") { machine = Equipment(kind: .machine, name: "", gymId: id) }.labelStyle(.wrapping).foregroundStyle(Theme.accentText)
            } header: {
                Text("Machines").foregroundStyle(Theme.textSecondary)
            } footer: {
                Text("Tap a machine to change its unloaded weight or the exercises you use it for.").foregroundStyle(Theme.textSecondary)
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
        .sheet(item: $machine) { MachineEditor(machine: $0) }
        .errorAlert($error)
    }

    /// "15 lb unloaded · Seated Cable Rows"
    private func detail(_ machine: Equipment) -> String {
        let load = machine.baseWeight.map { "\($0.text) \($0.unit.rawValue) unloaded" }
        let exercises = model.exerciseIds(on: machine.id, at: id).compactMap { model.exercise($0)?.name }
        return ([load ?? "No weight set"] + exercises).joined(separator: " · ")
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
