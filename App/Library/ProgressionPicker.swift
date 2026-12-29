import FlexCore
import SwiftUI

/// How targets grow, for one exercise or a whole routine (S39).
struct ProgressionPicker: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage("weightUnit") private var unit = WeightUnit.lb
    /// What no rule means here: "No rule" or "Same as the routine".
    let none: String
    let noneHelp: String
    let onSave: (ProgressionRule?) throws -> Void
    @State private var rule: ProgressionRule?
    @State private var error: String?

    init(rule: ProgressionRule?, none: String, noneHelp: String, onSave: @escaping (ProgressionRule?) throws -> Void) {
        self.none = none
        self.noneHelp = noneHelp
        self.onSave = onSave
        _rule = State(initialValue: rule)
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    choice(none, noneHelp, isPicked: rule == nil) { rule = nil }
                    ForEach(ProgressionRule.Kind.allCases, id: \.self) { kind in
                        choice(kind.title, kind.help, isPicked: rule?.kind == kind) {
                            var next = rule ?? ProgressionRule(kind)
                            next.kind = kind
                            rule = next
                        }
                    }
                }
                .listRowBackground(Theme.surface)
                if let rule {
                    Section {
                        details(rule)
                    } footer: {
                        Text("Missed reps never add weight. FLEX only uses weights your gym has, and you can change every target.").foregroundStyle(Theme.textSecondary)
                    }
                    .listRowBackground(Theme.surface)
                }
            }
            .flexList()
            .navigationTitle("Progression")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Save", action: save) }
            }
        }
        .flexStyle()
        .errorAlert($error)
    }

    private func choice(_ title: String, _ help: String, isPicked: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).foregroundStyle(Theme.text)
                    Text(help).font(.flexFootnote).foregroundStyle(Theme.textSecondary)
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                if isPicked { Image(systemName: "checkmark").foregroundStyle(Theme.accentText).accessibilityHidden(true) }
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityHint(help)
        .accessibilityAddTraits(isPicked ? .isSelected : [])
    }

    @ViewBuilder
    private func details(_ rule: ProgressionRule) -> some View {
        if rule.kind == .time {
            ValueStepper(title: "Add", value: "\(rule.stepSeconds) s", range: 5...60, step: 5, amount: number(\.stepSeconds, 5))
        } else {
            let step = rule.step ?? rule.step(in: unit)
            ValueStepper(
                title: "Add", value: "\(step.text) \(step.unit.rawValue)", range: step.unit == .lb ? 250...5_000 : 50...2_500, step: step.unit == .lb ? 250 : 50,
                amount: Binding(get: { step.hundredths }, set: { self.rule?.step = Weight(hundredths: $0, unit: step.unit) })
            )
        }
        if rule.kind.usesRange {
            ValueStepper(title: "Fewest reps", value: "\(rule.lowReps)", range: 1...rule.highReps, step: 1, amount: number(\.lowReps, 8))
            ValueStepper(title: "Most reps", value: "\(rule.highReps)", range: rule.lowReps...50, step: 1, amount: number(\.highReps, 12))
        }
        if rule.kind == .triple { ValueStepper(title: "Most sets", value: "\(rule.mostSets)", range: 1...10, step: 1, amount: number(\.mostSets, 5)) }
        ValueStepper(title: "After 3 misses, take off", value: "\(rule.deloadPercent)%", range: 5...30, step: 5, amount: number(\.deloadPercent, 10))
    }

    private func number(_ path: WritableKeyPath<ProgressionRule, Int>, _ usual: Int) -> Binding<Int> {
        Binding(get: { rule?[keyPath: path] ?? usual }, set: { rule?[keyPath: path] = $0 })
    }

    private func save() {
        do {
            try onSave(rule)
            dismiss()
        } catch {
            self.error = error.localizedDescription
        }
    }
}

/// The row that shows a rule and opens it.
struct ProgressionRow: View {
    let value: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            LabeledContent {
                HStack(spacing: 8) {
                    Text(value).multilineTextAlignment(.trailing).foregroundStyle(Theme.text)
                    Image(systemName: "chevron.right").font(.flexFootnote).foregroundStyle(Theme.textSecondary).accessibilityHidden(true)
                }
            } label: {
                Text("Progression").foregroundStyle(Theme.textSecondary)
            }
            .frame(minHeight: 44)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Progression")
        .accessibilityValue(value)
    }
}
