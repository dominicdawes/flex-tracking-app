import FlexCore
import SwiftUI

/// Body weight over time, with a goal and its range (S40).
struct WeightPage: View {
    @Environment(AppModel.self) private var model
    @AppStorage("weightUnit") private var unit = WeightUnit.lb
    @State private var points: [ProgressPoint] = []
    @State private var selected: Date?
    @State private var editsGoal = LaunchOptions.current.detail == .weightGoal
    let weights: [BodyWeight]

    static func rateText(_ kilograms: Double, _ unit: WeightUnit) -> String {
        let value = unit.value(ofKilograms: kilograms)
        guard abs(value) >= 0.05 else { return "Steady over four weeks" }
        return "\(value > 0 ? "Up" : "Down") \(abs(value).formatted(.number.precision(.fractionLength(1)))) \(unit.rawValue) a week"
    }

    var body: some View {
        let goal = model.profile.weightGoal, rate = Training.weeklyRate(weights, now: .now)
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if let point = selected.flatMap(points.nearest) ?? points.last {
                    ChartReading(value: "\(point.value.formatted(.number.precision(.fractionLength(0...1)))) \(unit.rawValue)", detail: point.day.text(.short))
                    TimeChart(
                        points: points, goal: goal.map { unit.value(ofKilograms: $0.target.kilograms) },
                        range: goal?.range.map { unit.value(ofKilograms: $0.kilograms) }, isFilled: true, selected: $selected
                    )
                    .accessibilityLabel("Body weight")
                    .card()
                    if let rate {
                        Text(Self.rateText(rate, unit)).font(.flexHeadline).foregroundStyle(Theme.text).card()
                    }
                } else {
                    Text("Add your weight to start a chart.").foregroundStyle(Theme.textSecondary)
                }
                NavigationLink(value: DashView.Route.addWeight) { Text("Add weight") }.buttonStyle(PrimaryButtonStyle())
                Button { editsGoal = true } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(goal.map { "\($0.aim.title): \($0.target.converted(to: unit).text) \(unit.rawValue)" } ?? "Set a goal").font(.flexHeadline).foregroundStyle(Theme.text)
                            Text(goal.flatMap { goal in weights.last.map { goal.summary(now: $0.weight, rate: rate) } } ?? "Lose, gain or hold, with a range if you like.")
                                .font(.flexSubheadline).foregroundStyle(Theme.textSecondary).multilineTextAlignment(.leading)
                        }
                        Spacer(minLength: 8)
                        Image(systemName: "chevron.right").font(.flexFootnote).foregroundStyle(Theme.textSecondary).accessibilityHidden(true)
                    }
                    .card()
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityHint("Changes your weight goal")
            }
            .padding(16)
        }
        .tabBarRoom()
        .background(ScreenBackground())
        .navigationTitle("Body weight")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: weights, initial: true) { fill() }
        .onChange(of: unit) { fill() }
        .sheet(isPresented: $editsGoal) { WeightGoalView(goal: model.profile.weightGoal, now: weights.last?.weight, unit: unit) }
    }

    /// The last entry of each day.
    private func fill() {
        let days = Dictionary(weights.map { (LocalDay($0.date, in: .current), unit.value(ofKilograms: $0.weight.kilograms)) }) { _, last in last }
        points = days.map { ProgressPoint(day: $0.key, value: $0.value) }.sorted { $0.day < $1.day }
    }
}

private struct WeightGoalView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var aim: BodyWeightGoal.Aim
    @State private var target: Weight
    @State private var range: Int
    @State private var error: String?

    init(goal: BodyWeightGoal?, now: Weight?, unit: WeightUnit) {
        _aim = State(initialValue: goal?.aim ?? .lose)
        _target = State(initialValue: goal?.target ?? now ?? Weight(hundredths: unit == .kg ? 7_500 : 16_500, unit: unit))
        _range = State(initialValue: goal?.range.map { $0.hundredths / 100 } ?? 0)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    Picker("Goal", selection: $aim) {
                        ForEach(BodyWeightGoal.Aim.allCases, id: \.self) { Text($0.title) }
                    }
                    .pickerStyle(.segmented)
                    WeightPicker(weight: $target)
                    ValueStepper(title: "Range", value: range == 0 ? "Off" : "± \(range) \(target.unit.rawValue)", range: 0...10, step: 1, amount: $range).card()
                    if model.profile.weightGoal != nil { Button("Remove goal") { save(nil) }.buttonStyle(SecondaryButtonStyle()) }
                }
                .padding(16)
            }
            .background(ScreenBackground())
            .navigationTitle("Weight goal")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save(BodyWeightGoal(aim: aim, target: target, range: range == 0 ? nil : Weight(hundredths: range * 100, unit: target.unit))) }
                }
            }
        }
        .errorAlert($error)
    }

    private func save(_ goal: BodyWeightGoal?) {
        var profile = model.profile
        profile.weightGoal = goal
        do {
            try model.save(profile)
            dismiss()
        } catch { self.error = error.localizedDescription }
    }
}
