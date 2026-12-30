import FlexCore
import SwiftUI

/// One question and its control.
struct AnswerForm: View {
    let step: WelcomeStep
    @Binding var answers: Answers

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            VStack(alignment: .leading, spacing: 8) {
                DisplayTitle(lead: step.question.lead, accent: step.question.accent)
                Text(step.hint).foregroundStyle(Theme.textSecondary)
            }
            switch step {
            case .name:
                NameField(name: $answers.name)
                SexPicker(sex: $answers.sex)
            case .height: HeightPicker(height: $answers.height)
            case .weight: WeightPicker(weight: $answers.weight)
            case .bodyFat: BodyFatPicker(text: $answers.bodyFat, sex: answers.sex)
            case .goals: GoalPicker(goals: $answers.goals)
            case .health: HealthReasons()
            case .location: LocationReasons()
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct NameField: View {
    @Binding var name: String

    var body: some View {
        TextField("Name", text: $name)
            .textContentType(.givenName)
            .textInputAutocapitalization(.words)
            .autocorrectionDisabled()
            .submitLabel(.done)
            .font(.flexTitle)
            .padding(16)
            .frame(minHeight: 56)
            .background(Theme.surfaceRaised, in: .rect(cornerRadius: 16))
    }
}

/// Two pills. A second tap takes the answer back, because it can stay empty.
private struct SexPicker: View {
    @Binding var sex: Sex?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Sex").font(.flexHeadline).foregroundStyle(Theme.text)
            HStack(spacing: 12) {
                ForEach(Sex.allCases, id: \.self) { choice in
                    ChoicePill(title: choice.title, isPicked: sex == choice, fills: true) { sex = sex == choice ? nil : choice }
                }
            }
        }
    }
}

private struct HeightPicker: View {
    @Binding var height: Height

    var body: some View {
        VStack(spacing: 16) {
            Picker("Height unit", selection: Binding(
                get: { height.unit }, set: { height = height.picked(in: $0) }
            )) {
                Text("Feet").tag(HeightUnit.inches)
                Text("Centimeters").tag(HeightUnit.centimeters)
            }
            .pickerStyle(.segmented)
            if height.unit == .inches {
                HStack(spacing: 0) {
                    wheel("Feet", 3...7, unit: "ft", Binding(
                        get: { height.tenths / 120 }, set: { height.tenths = $0 * 120 + height.tenths % 120 }
                    ))
                    wheel("Inches", 0...11, unit: "in", Binding(
                        get: { height.tenths % 120 / 10 }, set: { height.tenths = height.tenths / 120 * 120 + $0 * 10 }
                    ))
                }
            } else {
                wheel("Centimeters", Height.choices(.centimeters), unit: "cm", Binding(
                    get: { height.tenths / 10 }, set: { height.tenths = $0 * 10 }
                ))
            }
        }
    }

    private func wheel(_ name: String, _ choices: ClosedRange<Int>, unit: String, _ value: Binding<Int>) -> some View {
        Picker(name, selection: value) {
            ForEach(choices, id: \.self) { Text("\($0) \(unit)").font(.flexTitle).tag($0) }
        }
        .pickerStyle(.wheel)
        .frame(maxWidth: .infinity)
        .dynamicTypeSize(...DynamicTypeSize.accessibility1) // a wheel row has a fixed height
    }
}

private struct GoalPicker: View {
    @Binding var goals: Set<Goal>

    var body: some View {
        VStack(spacing: 24) {
            DumbbellView().frame(maxWidth: .infinity, maxHeight: 220)
            FlowLayout(spacing: 12, isCentered: true) {
                ForEach(Goal.allCases, id: \.self) { goal in
                    ChoicePill(title: goal.title, isPicked: goals.contains(goal)) { goals.formSymmetricDifference([goal]) }
                }
            }
        }
    }
}

private struct ChoicePill: View {
    let title: String
    let isPicked: Bool
    var fills = false
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 8) {
                // Color is never the only signal.
                if isPicked { Image(systemName: "checkmark").font(.flexSubheadlineMedium).accessibilityHidden(true) }
                Text(title).font(.flexHeadline).multilineTextAlignment(.leading)
            }
            .foregroundStyle(isPicked ? Theme.background : Theme.text)
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
            .frame(maxWidth: fills ? .infinity : nil, minHeight: 48)
            .background(isPicked ? Theme.text : Theme.surfaceRaised, in: .rect(cornerRadius: 24))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isPicked ? .isSelected : [])
    }
}
