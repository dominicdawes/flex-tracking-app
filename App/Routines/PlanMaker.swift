import FlexCore
import SwiftUI

/// Builds the week from a split and the equipment the user has (S11). The
/// result is ordinary workouts, for the user to change.
struct PlanMaker: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var split: Split
    @State private var isBuilding = false
    @State private var error: String?
    let days: Int
    /// An earlier try, which goes away when this one is built.
    let old: [UUID]
    let onBuild: ((order: [UUID], made: [UUID])) -> Void

    init(days: Int, replacing old: [UUID], onBuild: @escaping ((order: [UUID], made: [UUID])) -> Void) {
        self.days = days
        self.old = old
        self.onBuild = onBuild
        _split = State(initialValue: .suggested(days: days))
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(Split.allCases, id: \.self) { item in
                        Button { split = item } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(item.title).foregroundStyle(Theme.text)
                                    if item == .suggested(days: days) {
                                        Text("Suggested for \(days) \(days == 1 ? "day" : "days")").font(.flexFootnote).foregroundStyle(Theme.textSecondary)
                                    }
                                }
                                Spacer()
                                if split == item { Image(systemName: "checkmark").foregroundStyle(Theme.accentText).accessibilityHidden(true) }
                            }
                            .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(split == item ? .isSelected : [])
                    }
                } header: {
                    Text("Split").foregroundStyle(Theme.textSecondary)
                }
                .listRowBackground(Theme.surface)
                EquipmentChecklist()
                Section {
                    Button("Build \(days) \(days == 1 ? "workout" : "workouts")", action: build)
                        .buttonStyle(PrimaryButtonStyle())
                        .disabled(isBuilding)
                }
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0))
            }
            .flexList()
            .navigationTitle("Build a plan")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
        }
        .flexStyle()
        .interactiveDismissDisabled(isBuilding)
        .errorAlert($error)
    }

    private func build() {
        guard !isBuilding else { return }
        isBuilding = true
        Task {
            do {
                onBuild(try await model.generate(split, days: days, replacing: old))
                dismiss()
            } catch {
                self.error = error.localizedDescription
                isBuilding = false
            }
        }
    }
}

/// What the user can train with (S17). Bodyweight always counts.
struct EquipmentChecklist: View {
    @Environment(AppModel.self) private var model
    @State private var error: String?

    var body: some View {
        Section {
            ForEach(EquipmentKind.checklist, id: \.self) { kind in
                Toggle(kind.checklistTitle, isOn: Binding(
                    get: { model.kinds?.contains(kind) ?? true },
                    set: { isOn in
                        var kinds = model.kinds ?? Set(EquipmentKind.checklist)
                        if isOn { kinds.insert(kind) } else { kinds.remove(kind) }
                        do { try model.setKinds(kinds) } catch { self.error = error.localizedDescription }
                    }
                ))
                .foregroundStyle(Theme.text)
            }
        } header: {
            Text("Your equipment").foregroundStyle(Theme.textSecondary)
        } footer: {
            Text("FLEX only suggests exercises you can do with it. Bodyweight always counts.").foregroundStyle(Theme.textSecondary)
        }
        .listRowBackground(Theme.surface)
        .errorAlert($error)
    }
}

struct EquipmentPage: View {
    var body: some View {
        List { EquipmentChecklist() }
            .flexList()
            .navigationTitle("Equipment")
            .navigationBarTitleDisplayMode(.inline)
    }
}
