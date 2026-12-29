import FlexCore
import SwiftUI

/// Builds a program on one page (S53). The user taps weeks, then gives all of
/// them a routine or a phase at once.
struct ProgramBuilder: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var draft: ProgramDraft
    @State private var picked: Set<Int>
    @State private var asksToLeave = false
    @State private var error: String?
    @FocusState private var isTyping: Bool
    private let original: ProgramDraft

    /// A new program starts with every week picked, so one choice fills it.
    init(draft: ProgramDraft) {
        original = draft
        _draft = State(initialValue: draft)
        _picked = State(initialValue: draft.isNew ? Set(1...draft.weeks.count) : [])
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Program name", text: $draft.name, prompt: Text("Such as Preseason"))
                        .accessibilityLabel("Program name")
                        .textInputAutocapitalization(.words)
                        .focused($isTyping)
                    TextField("Description", text: $draft.details, prompt: Text("Description, optional"), axis: .vertical)
                        .accessibilityLabel("Description")
                        .focused($isTyping)
                }
                .listRowBackground(Theme.surface)
                Section {
                    DatePicker("Starts", selection: $draft.start, displayedComponents: .date)
                    ValueStepper(title: "Weeks", value: "\(draft.weeks.count)", range: 1...ProgramDraft.longest, step: 1, amount: count)
                    Toggle("Target date", isOn: Binding(get: { draft.target != nil }, set: { draft.target = $0 ? draft.end() : nil }))
                    if let target = draft.target {
                        DatePicker("Builds to", selection: Binding(get: { target }, set: { draft.target = $0 }), displayedComponents: .date)
                    }
                } footer: {
                    Text("Ends \(draft.end().formatted(.dateTime.weekday(.wide).month(.wide).day())). A target date is the day it all leads to, such as a game.")
                        .foregroundStyle(Theme.textSecondary)
                }
                .listRowBackground(Theme.surface)
                weeks
                Section {
                    Toggle("Make this my active plan", isOn: $draft.isActive)
                } footer: {
                    Text(activeNote).foregroundStyle(Theme.textSecondary)
                }
                .listRowBackground(Theme.surface)
            }
            .foregroundStyle(Theme.text)
            .flexList()
            .scrollDismissesKeyboard(.interactively)
            .safeAreaInset(edge: .bottom, spacing: 0) { if !picked.isEmpty { fillBar } }
            .navigationTitle(draft.isNew ? "New program" : "Edit program")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { if draft == original { dismiss() } else { asksToLeave = true } }
                        .confirmationDialog("Leave without saving?", isPresented: $asksToLeave, titleVisibility: .visible) {
                            Button("Discard changes", role: .destructive) { dismiss() }
                        }
                }
                ToolbarItem(placement: .confirmationAction) { Button("Save", action: save) }
            }
        }
        .flexStyle()
        .errorAlert($error)
    }

    private var count: Binding<Int> {
        Binding(get: { draft.weeks.count }, set: { count in
            draft.setCount(count)
            picked = picked.filter { $0 <= count }
        })
    }

    private var weeks: some View {
        Section {
            ForEach(draft.rows(model.routines)) { row in
                let isPicked = picked.contains(row.id)
                Button { if isPicked { picked.remove(row.id) } else { picked.insert(row.id) } } label: {
                    HStack(spacing: 12) {
                        Image(systemName: isPicked ? "checkmark.circle.fill" : "circle").foregroundStyle(isPicked ? Theme.accentText : Theme.textSecondary)
                        ProgramWeekRow(row: row)
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(isPicked ? .isSelected : [])
            }
        } header: {
            HStack {
                Text("Weeks").foregroundStyle(Theme.textSecondary)
                Spacer(minLength: 8)
                Button(picked.count == draft.weeks.count ? "Clear" : "Select all") {
                    picked = picked.count == draft.weeks.count ? [] : Set(1...draft.weeks.count)
                }
                .foregroundStyle(Theme.accentText)
                .frame(minHeight: 44)
            }
            .textCase(nil)
        } footer: {
            Text(model.routines.isEmpty ? "Create a routine first, or add a ready-made plan." : "Tap weeks, then pick their routine below.").foregroundStyle(Theme.textSecondary)
        }
        .listRowBackground(Theme.surface)
    }

    /// Floats over the list while weeks are picked.
    private var fillBar: some View {
        VStack(spacing: 8) {
            Text(picked.count == 1 ? "1 week selected" : "\(picked.count) weeks selected").font(.flexFootnote).foregroundStyle(Theme.textSecondary)
            HStack(spacing: 12) {
                Menu {
                    ForEach(model.routines) { routine in Button(routine.name) { draft.plan(picked, routineId: routine.id) } }
                    Button("Week off") { draft.plan(picked, routineId: nil) }
                } label: {
                    choice("Set routine", "calendar")
                }
                Menu {
                    ForEach(PhaseType.allCases, id: \.self) { phase in Button(phase.title ?? "No phase") { draft.plan(picked, phase: phase) } }
                } label: {
                    choice("Set phase", "chart.bar.fill")
                }
            }
        }
        .padding(12)
        .background(Theme.surfaceRaised, in: .rect(cornerRadius: 24))
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }

    private func choice(_ title: String, _ symbol: String) -> some View {
        Label(title, systemImage: symbol)
            .font(.flexHeadline)
            .foregroundStyle(Theme.text)
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(Theme.surfaceSelected, in: .capsule)
            .contentShape(.capsule)
    }

    private var activeNote: String {
        let other = model.activeProgram.flatMap { $0.id == draft.id ? nil : $0.name } ?? model.routines.first(where: \.isActive)?.name
        guard draft.isActive, let other else { return "Only one routine or program is active at a time." }
        return "\(other) will no longer be active."
    }

    private func save() {
        if let problem = draft.problem { return error = problem }
        do {
            try model.save(draft.program)
            dismiss()
        } catch {
            self.error = error.localizedDescription
        }
    }
}
