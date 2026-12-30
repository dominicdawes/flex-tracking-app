import FlexCore
import SwiftUI

private enum ProfileRoute: Hashable { case health, data, equipment, history }

/// The user's own numbers and goals, and the app's settings (S56).
struct ProfileView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(AppModel.self) private var model
    @State private var path = NavigationPath()
    @State private var tab = [DetailScreen.settings, .health, .yourData].contains(LaunchOptions.current.detail) ? Tab.settings : .you
    @State private var titleHeight: CGFloat = 0
    @State private var error: String?
    @AppStorage("appearance") private var appearance = Appearance.system
    @AppStorage("weightUnit") private var unit = WeightUnit.lb
    @AppStorage("weekStart") private var weekStart = WeekStart.local

    /// How far the cards are from the side, which depends on the iPhone.
    @State private var cardEdge: CGFloat = 16

    private enum Tab: String, CaseIterable { case you, settings }

    var body: some View {
        NavigationStack(path: $path) {
            Form {
                Section {
                    VStack(alignment: .leading, spacing: 16) {
                        DisplayTitle(lead: "Your", accent: "profile")
                            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { titleHeight = $0 }
                        tabs
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, cardEdge)
                    .padding(.vertical, 4)
                }
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0))
                // A row cuts off its corners, so it runs to the edges of the screen.
                .listSectionMargins(.horizontal, 0)
                .listSectionSeparator(.hidden)
                .listRowSeparator(.hidden)
                switch tab {
                case .you: you
                case .settings: settings
                }
            }
            .flexList()
            .collapsingHeader("Profile", below: titleHeight)
            .navigationDestination(for: WelcomeStep.self) { AnswerPage(step: $0, model: model) }
            .navigationDestination(for: ProfileRoute.self) { route in
                switch route {
                case .health: HealthView()
                case .equipment: EquipmentPage()
                case .history: ImportView()
                case .data: YourDataView { dismiss() }
                }
            }
            .navigationDestination(for: GymRoute.self) { route in
                switch route {
                case .all: GymsView()
                case .gym(let id): GymPage(id: id)
                }
            }
            .progressPages()
            .onAppear(perform: openDetail)
            .errorAlert($error)
            .navigationTitle("Profile")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
        .flexStyle()
        .preferredColorScheme(appearance.colorScheme)
    }

    private var tabs: some View {
        HStack(spacing: 28) {
            ForEach(Tab.allCases, id: \.self) { item in
                Button { tab = item } label: {
                    Text(item.rawValue.capitalized)
                        .font(.flexHeadline)
                        .foregroundStyle(tab == item ? Theme.text : Theme.textSecondary)
                        .frame(minHeight: 44)
                        .overlay(alignment: .bottom) { Rectangle().fill(tab == item ? Theme.text : .clear).frame(height: 2) }
                        .contentShape(.rect)
                }
                .buttonStyle(.plain) // each keeps its own tap inside a form's row
                .accessibilityAddTraits(tab == item ? .isSelected : [])
            }
        }
    }

    @ViewBuilder
    private var you: some View {
        Section {
            PoseView(pose: .classic, muscles: .statue).frame(height: 160).frame(maxWidth: .infinity)
                .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).minX } action: { cardEdge = $0 }
                .listRowInsets(.horizontal, 0)
        }
        .listRowBackground(Color.clear)
        Section {
            ForEach(WelcomeStep.questions, id: \.self) { step in
                NavigationLink(value: step) { LabeledContent(step.title, value: Answers(model).summary(of: step)) }
            }
        } footer: {
            Text("Body fat is a rough estimate, not medical advice.").foregroundStyle(Theme.textSecondary)
        }
        .listRowBackground(Theme.surface)
        Section { NavigationLink("Progress pictures", value: ProgressRoute.all) }
            .listRowBackground(Theme.surface)
        Section {
            NavigationLink(value: GymRoute.all) { LabeledContent("My gyms", value: "\(model.activeGyms.count)") }
            NavigationLink(value: ProfileRoute.equipment) { LabeledContent("Equipment", value: equipment) }
        }
        .listRowBackground(Theme.surface)
        Section {
            NavigationLink("Import from another app", value: ProfileRoute.history)
        } footer: {
            Text("Bring your history from Hevy, Strong, FitNotes, Fitbod or any CSV file.").foregroundStyle(Theme.textSecondary)
        }
        .listRowBackground(Theme.surface)
    }

    @ViewBuilder
    private var settings: some View {
        Section {
            NavigationLink(value: ProfileRoute.health) { LabeledContent("Apple Health", value: model.usesHealth ? "On" : "Off") }
            NavigationLink("Your data", value: ProfileRoute.data)
        }
        .listRowBackground(Theme.surface)
        Section {
            Picker("Theme", selection: $appearance) {
                ForEach(Appearance.allCases, id: \.self) { Text($0.title) }
            }
            Picker("Sex", selection: sex) {
                Text("Not set").tag(Sex?.none)
                ForEach(Sex.allCases, id: \.self) { Text($0.title).tag(Sex?.some($0)) }
            }
            Picker("Weight unit", selection: $unit) {
                Text("Pounds (lb)").tag(WeightUnit.lb)
                Text("Kilograms (kg)").tag(WeightUnit.kg)
            }
            Picker("First day of the week", selection: $weekStart) {
                ForEach(WeekStart.allCases, id: \.self) { Text($0.title) }
            }
        } footer: {
            Text("System follows your iPhone. Sex picks the body on your muscle maps. Weights you already typed keep their unit.").foregroundStyle(Theme.textSecondary)
        }
        .listRowBackground(Theme.surface)
        LiveSettings()
        Section {
            LabeledContent("Version", value: version)
        }
        .listRowBackground(Theme.surface)
    }

    private var sex: Binding<Sex?> {
        Binding(get: { model.profile.sex }, set: { picked in
            var profile = model.profile
            profile.sex = picked
            do { try model.save(profile) } catch { self.error = error.localizedDescription }
        })
    }

    /// Opens the screen named in the launch arguments, for screenshots.
    private func openDetail() {
        guard path.isEmpty, let detail = LaunchOptions.current.detail else { return }
        switch detail {
        case .health: path.append(ProfileRoute.health)
        case .equipment: path.append(ProfileRoute.equipment)
        case .importHistory, .importPreview: path.append(ProfileRoute.history)
        case .yourData: path.append(ProfileRoute.data)
        case .progressPictures, .progressNew: path.append(ProgressRoute.all)
        case .progressCompare:
            path.append(ProgressRoute.all)
            path.append(ProgressRoute.compare(.physique))
        case .myGyms, .gymPage:
            path.append(GymRoute.all)
            if detail == .gymPage, let gym = model.activeGyms.first { path.append(GymRoute.gym(gym.id)) }
        default: break
        }
    }

    private var equipment: String {
        guard let kinds = model.kinds else { return "Everything" }
        return kinds.isEmpty ? "Bodyweight" : "\(kinds.count) of \(EquipmentKind.checklist.count)"
    }

    private var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
    }
}
