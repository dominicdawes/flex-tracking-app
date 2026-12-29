import FlexCore
import SwiftUI

private enum ProfileRoute: Hashable { case health }

struct ProfileView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(AppModel.self) private var model
    @State private var path = NavigationPath()
    @AppStorage("appearance") private var appearance = Appearance.system
    @AppStorage("weightUnit") private var unit = WeightUnit.lb
    @AppStorage("weekStart") private var weekStart = WeekStart.local

    var body: some View {
        NavigationStack(path: $path) {
            Form {
                Section {
                    PoseView(pose: .classic, muscles: .statue).frame(height: 160).frame(maxWidth: .infinity)
                }
                .listRowBackground(Color.clear)
                Section {
                    ForEach(WelcomeStep.questions, id: \.self) { step in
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
                    NavigationLink(value: ProfileRoute.health) { LabeledContent("Apple Health", value: model.usesHealth ? "On" : "Off") }
                    NavigationLink(value: GymRoute.all) { LabeledContent("My gyms", value: "\(model.activeGyms.count)") }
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
                    Picker("First day of the week", selection: $weekStart) {
                        ForEach(WeekStart.allCases, id: \.self) { Text($0.title) }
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
            .navigationDestination(for: ProfileRoute.self) { _ in HealthView() }
            .navigationDestination(for: GymRoute.self) { route in
                switch route {
                case .all: GymsView()
                case .gym(let id): GymPage(id: id)
                }
            }
            .onAppear(perform: openDetail)
            .navigationTitle("Profile and settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
        .flexStyle()
        .preferredColorScheme(appearance.colorScheme)
    }

    /// Opens the screen named in the launch arguments, for screenshots.
    private func openDetail() {
        guard path.isEmpty, let detail = LaunchOptions.current.detail, [.myGyms, .gymPage, .health].contains(detail) else { return }
        if detail == .health { return path.append(ProfileRoute.health) }
        path.append(GymRoute.all)
        if detail == .gymPage, let gym = model.activeGyms.first { path.append(GymRoute.gym(gym.id)) }
    }

    private var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
    }
}
