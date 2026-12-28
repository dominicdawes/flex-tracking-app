import FlexCore
import SwiftUI

/// Picks a gym for a workout, or adds one (S26).
struct GymPicker: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Binding var gymId: UUID?
    var noneTitle = "No gym"
    @State private var name = ""
    @State private var error: String?

    var body: some View {
        NavigationStack {
            List {
                Section {
                    choice(noneTitle, id: nil)
                    ForEach(model.gyms.filter { $0.archivedAt == nil }) { gym in
                        choice(gym.name, id: gym.id)
                            .swipeActions {
                                Button("Remove") { remove(gym) }.tint(Theme.errorText)
                            }
                            .accessibilityAction(named: "Remove") { remove(gym) }
                    }
                } footer: {
                    Text("FLEX remembers which machines you use at each gym.").foregroundStyle(Theme.textSecondary)
                }
                .listRowBackground(Theme.surface)
                Section {
                    TextField("New gym name", text: $name).submitLabel(.done).onSubmit(add)
                    Button("Add gym", action: add)
                        .foregroundStyle(trimmed.isEmpty ? Theme.textSecondary : Theme.accentText)
                        .disabled(trimmed.isEmpty)
                }
                .listRowBackground(Theme.surface)
            }
            .flexList()
            .navigationTitle("Gym")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            }
        }
        .flexStyle()
        .errorAlert($error)
    }

    private var trimmed: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }

    private func choice(_ title: String, id: UUID?) -> some View {
        Button {
            gymId = id
            dismiss()
        } label: {
            HStack {
                Text(title).foregroundStyle(Theme.text)
                Spacer()
                if gymId == id {
                    Image(systemName: "checkmark").foregroundStyle(Theme.accentText).accessibilityHidden(true)
                }
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(gymId == id ? .isSelected : [])
    }

    private func add() {
        guard !trimmed.isEmpty else { return }
        let same = model.gyms.first {
            $0.archivedAt == nil && $0.name.localizedCaseInsensitiveCompare(trimmed) == .orderedSame
        }
        let gym = same ?? Gym(name: trimmed)
        do {
            if same == nil { try model.save(gym) }
            gymId = gym.id
            dismiss()
        } catch {
            self.error = error.localizedDescription
        }
    }

    /// Hides the gym. History and old workouts keep its name.
    private func remove(_ gym: Gym) {
        var archived = gym
        archived.archivedAt = .now
        do {
            try model.save(archived)
            if gymId == gym.id { gymId = nil }
        } catch {
            self.error = error.localizedDescription
        }
    }
}
