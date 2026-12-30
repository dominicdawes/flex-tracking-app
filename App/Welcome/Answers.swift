import FlexCore
import SwiftUI

/// What the user is typing, before it is saved. Used by the welcome and by Profile.
struct Answers: Equatable {
    var name: String
    var sex: Sex?
    var height: Height
    var weight: Weight
    /// Text, so a half-typed number is not lost. The picture is picked from it.
    var bodyFat: String
    var goals: Set<Goal>
    private let known: Set<WelcomeStep>

    @MainActor
    init(_ model: AppModel) {
        let unit = UserDefaults.standard.string(forKey: "weightUnit").flatMap(WeightUnit.init) ?? .local
        name = model.profile.name
        sex = model.profile.sex
        height = model.profile.height ?? .start(unit == .lb ? .inches : .centimeters)
        weight = model.bodyWeight?.weight ?? WeightRuler(unit: unit).start
        bodyFat = model.bodyFat.map { BodyFat.text($0.percent) } ?? ""
        goals = Set(model.profile.goals)
        var known = Set<WelcomeStep>()
        if !name.isEmpty { known.insert(.name) }
        if model.profile.height != nil { known.insert(.height) }
        if model.bodyWeight != nil { known.insert(.weight) }
        if model.bodyFat != nil { known.insert(.bodyFat) }
        if !goals.isEmpty { known.insert(.goals) }
        self.known = known
    }

    var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }

    var percent: Double? { BodyFat.percent(typed: bodyFat) }

    func isReady(_ step: WelcomeStep) -> Bool {
        switch step {
        case .name: !trimmedName.isEmpty
        case .height, .weight, .health, .location: true
        case .bodyFat: percent != nil
        case .goals: !goals.isEmpty
        }
    }

    /// Says what a disabled button is waiting for.
    func missing(_ step: WelcomeStep) -> String? {
        guard !isReady(step) else { return nil }
        return switch step {
        case .name: "Type a name to continue."
        case .height, .weight, .health, .location: nil
        case .bodyFat: bodyFat.isEmpty ? "Pick a picture or type a number to continue." : "Type a number from 3 to 60."
        case .goals: "Pick at least one to continue."
        }
    }

    func summary(of step: WelcomeStep) -> String {
        guard known.contains(step) else { return "Not set" }
        return switch step {
        case .name: sex.map { "\(name), \($0.rawValue)" } ?? name
        case .height: height.text
        case .weight: "\(weight.text) \(weight.unit.rawValue)"
        case .bodyFat: "About \(bodyFat)%"
        case .goals: Goal.allCases.filter(goals.contains).map(\.title).formatted(.list(type: .and))
        case .health, .location: ""
        }
    }

    @MainActor
    func save(_ step: WelcomeStep, to model: AppModel) throws {
        var profile = model.profile
        switch step {
        case .name: (profile.name, profile.sex) = (trimmedName, sex)
        case .height: profile.height = height
        case .weight: return try model.save(weight)
        case .bodyFat:
            guard let percent else { return }
            return try model.saveBodyFat(percent)
        case .goals: profile.goals = Goal.allCases.filter(goals.contains)
        case .health, .location: return // iOS keeps the answer
        }
        try model.save(profile)
    }
}

extension WeightUnit {
    /// What people use where this iPhone is set to be.
    static var local: WeightUnit { Locale.current.measurementSystem == .us ? .lb : .kg }
}
