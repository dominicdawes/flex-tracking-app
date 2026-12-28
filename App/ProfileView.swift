import FlexCore
import SwiftUI

struct ProfileView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(AppModel.self) private var model
    @AppStorage("appearance") private var appearance = Appearance.system
    @AppStorage("weightUnit") private var unit = WeightUnit.lb

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    ForEach(WelcomeStep.allCases, id: \.self) { step in
                        NavigationLink(value: step) {
                            LabeledContent(step.title, value: Answers(model).summary(of: step))
                        }
                    }
                } header: {
                    Text("You").foregroundStyle(Theme.textSecondary)
                } footer: {
                    Text("Body fat is a rough estimate, not medical advice.").foregroundStyle(Theme.textSecondary)
                }
                .listRowBackground(Theme.surface)
                Section {
                    Picker("Theme", selection: $appearance) {
                        ForEach(Appearance.allCases, id: \.self) { Text($0.title) }
                    }
                    Picker("Weight unit", selection: $unit) {
                        Text("Pounds (lb)").tag(WeightUnit.lb)
                        Text("Kilograms (kg)").tag(WeightUnit.kg)
                    }
                } footer: {
                    Text("System follows your iPhone. Weights you already typed keep their unit.")
                        .foregroundStyle(Theme.textSecondary)
                }
                .listRowBackground(Theme.surface)
                LiveSettings()
                Section {
                    LabeledContent("Version", value: version)
                }
                .listRowBackground(Theme.surface)
            }
            .flexList()
            .navigationDestination(for: WelcomeStep.self) { AnswerPage(step: $0, model: model) }
            .navigationTitle("Profile and settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
        .flexStyle()
        .preferredColorScheme(appearance.colorScheme)
    }

    private var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
    }
}
