import FlexCore
import SwiftUI

enum GymRoute: Hashable { case all, gym(UUID) }

/// "My gyms" in Profile: every gym, and what the user trains on there (S26).
struct GymsView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.openURL) private var openURL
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
            location
        }
        .flexList()
        .scrollDismissesKeyboard(.immediately)
        .navigationTitle("My gyms")
        .navigationBarTitleDisplayMode(.inline)
        .errorAlert($error)
    }

    /// Both are off until the user wants them, and only then does Apple ask for location (S38).
    private var location: some View {
        Section {
            Toggle("Find my gym", isOn: Binding(get: { model.finder.isOn }, set: { model.finder.setOn($0) }))
            Toggle("Remind me to start", isOn: Binding(get: { model.finder.reminds }, set: { model.finder.setReminds($0) }))
            if model.finder.problem != nil {
                Button("Open Settings") { if let link = URL(string: UIApplication.openSettingsURLString) { openURL(link) } }.foregroundStyle(Theme.accentText)
            }
        } header: {
            Text("Location").foregroundStyle(Theme.textSecondary)
        } footer: {
            VStack(alignment: .leading, spacing: 4) {
                if let problem = model.finder.problem { Text(problem).foregroundStyle(Theme.errorText) }
                if model.finder.usesPlaces, !model.activeGyms.contains(where: { model.finder.places.has($0.id) }) {
                    Text("Next time you are at a gym, open its page here and save its place.").foregroundStyle(Theme.text)
                }
                Text("Find my gym picks the gym you walked into. The reminder comes when you arrive, at most once a day and never after training. Your gyms’ places stay on this iPhone, outside backups and exports.")
                    .foregroundStyle(Theme.textSecondary)
            }
        }
        .listRowBackground(Theme.surface)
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
    @State private var isFinding = false
    @State private var machine: Equipment?
    /// What was typed for each part of the gear. Empty means the usual.
    @State private var gear: [GearField: String] = [:]
    @AppStorage("weightUnit") private var unit = WeightUnit.lb
    let id: UUID

    private enum GearField: Hashable { case plates, dumbbells, bar(Bar) }

    var body: some View {
        List {
            Section {
                TextField("Gym name", text: $name).submitLabel(.done).onSubmit(save).accessibilityLabel("Gym name")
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
                gearField("Plates", .plates, "45, 35, 25, 10, 5, 2.5")
                gearField("Dumbbells", .dumbbells, "5-50 by 5, 60, 70")
                ForEach([Bar.barbell, .training, .trapBar], id: \.self) { bar in gearField(bar.title, .bar(bar), bar.usualWeight(gearUnit).text) }
            } header: {
                Text("Weights here (\(gearUnit.rawValue))").foregroundStyle(Theme.textSecondary)
            } footer: {
                VStack(alignment: .leading, spacing: 4) {
                    if gear.contains(where: { !isValid($0.key, $0.value) }) {
                        Text("Type sizes such as 5-50 by 5, 60, 70.").foregroundStyle(Theme.errorText)
                    }
                    Text("Only what is different here. FLEX then suggests weights this gym has.").foregroundStyle(Theme.textSecondary)
                }
            }
            .listRowBackground(Theme.surface)
            if model.finder.usesPlaces { place }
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
        .onAppear(perform: load)
        .onDisappear(perform: save)
        .sheet(item: $machine) { MachineEditor(machine: $0) }
        .errorAlert($error)
    }

    private var place: some View {
        let isSaved = model.finder.places.has(id)
        return Section {
            Button(isFinding ? "Finding you…" : isSaved ? "Save this place again" : "I am here now", systemImage: "location", action: savePlace)
                .foregroundStyle(Theme.accentText)
                .disabled(isFinding)
            if isSaved {
                Button("Forget this place", systemImage: "location.slash") { run { try model.finder.removePlace(of: id) } }.foregroundStyle(Theme.errorText)
            }
        } header: {
            Text("Location").foregroundStyle(Theme.textSecondary)
        } footer: {
            Text(isSaved ? "FLEX knows where this gym is." : "Tap this at the gym, so FLEX recognizes it next time.").foregroundStyle(Theme.textSecondary)
        }
        .labelStyle(.wrapping)
        .listRowBackground(Theme.surface)
    }

    private func savePlace() {
        isFinding = true
        Task {
            do { try await model.finder.savePlace(of: id) } catch { self.error = error.localizedDescription }
            isFinding = false
        }
    }

    /// "15 lb unloaded · Seated Cable Rows"
    private func detail(_ machine: Equipment) -> String {
        let load = machine.baseWeight.map { "\($0.text) \($0.unit.rawValue) unloaded" }
        let exercises = model.exerciseIds(on: machine.id, at: id).compactMap { model.exercise($0)?.name }
        return ([load ?? "No weight set"] + exercises).joined(separator: " · ")
    }

    private func gearField(_ title: String, _ field: GearField, _ example: String) -> some View {
        FieldRow(title: title) {
            TextField(example, text: Binding(get: { gear[field] ?? "" }, set: { gear[field] = $0 }))
                .keyboardType(.numbersAndPunctuation)
                .submitLabel(.done)
                .onSubmit(save)
                .multilineTextAlignment(.trailing)
                .accessibilityLabel("\(title) in \(gearUnit.rawValue)")
        }
    }

    /// The gym keeps the unit its sizes were typed in.
    private var gearUnit: WeightUnit {
        let saved = model.gym(id)?.gear
        return saved?.plates?.unit ?? saved?.dumbbells?.unit ?? saved?.bars?.first?.weight?.unit ?? unit
    }

    private func isValid(_ field: GearField, _ text: String) -> Bool {
        if text.allSatisfy(\.isWhitespace) { return true }
        if case .bar = field { return UnloadedWeightField.weight(text, gearUnit) != nil }
        return GearSizes(text: text, unit: gearUnit) != nil
    }

    private func load() {
        guard name.isEmpty, let gym = model.gym(id) else { return }
        name = gym.name
        gear[.plates] = gym.gear?.plates?.text
        gear[.dumbbells] = gym.gear?.dumbbells?.text
        for bar in gym.gear?.bars ?? [] { gear[.bar(bar.kind)] = bar.weight?.text }
    }

    /// An empty name goes back to the old one. A size that cannot be read keeps the old ones.
    private func save() {
        guard var gym = model.gym(id), gym.archivedAt == nil, !name.isEmpty || !gear.isEmpty else { return }
        let old = gym, trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines), unit = gearUnit
        if trimmed.isEmpty { name = gym.name } else { gym.name = trimmed }
        if gear.allSatisfy({ isValid($0.key, $0.value) }) {
            let bars = [Bar.barbell, .training, .trapBar].compactMap { bar in
                UnloadedWeightField.weight(gear[.bar(bar)] ?? "", unit).map { ExerciseBar(bar, weight: $0) }
            }
            let typed = GymGear(
                plates: GearSizes(text: gear[.plates] ?? "", unit: unit), dumbbells: GearSizes(text: gear[.dumbbells] ?? "", unit: unit), bars: bars.isEmpty ? nil : bars
            )
            gym.gear = typed.isEmpty ? nil : typed
        }
        if gym != old { run { try model.save(gym) } }
    }

    private func remove() {
        guard var gym = model.gym(id) else { return }
        gym.archivedAt = .now
        run {
            try model.save(gym)
            try model.finder.removePlace(of: id)
            dismiss()
        }
    }

    private func run(_ action: () throws -> Void) {
        do { try action() } catch { self.error = error.localizedDescription }
    }
}
