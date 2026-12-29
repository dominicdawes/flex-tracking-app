import FlexCore
import SwiftUI

/// All the weight ever lifted, and the best estimated max of every lift (S41).
struct LiftsPage: View {
    @Environment(AppModel.self) private var model
    @AppStorage("weightUnit") private var unit = WeightUnit.lb
    let data: DashData

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Total lifted").font(.flexSubheadline).foregroundStyle(Theme.textSecondary)
                    Text(unit.text(kilograms: data.kilograms)).font(.flexReps).foregroundStyle(Theme.text)
                    Text("In \(data.workouts) \(data.workouts == 1 ? "workout" : "workouts"), without warm-ups").font(.flexSubheadline).foregroundStyle(Theme.textSecondary)
                }
                .card()
                .accessibilityElement(children: .combine)
                if !data.lifts.isEmpty {
                    NavigationLink(value: DashView.Route.balance) {
                        HStack(spacing: 12) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Strength balance").font(.flexTitle).foregroundStyle(Theme.text)
                                Text("Your lifts next to published ratios").font(.flexSubheadline).foregroundStyle(Theme.textSecondary)
                            }
                            .multilineTextAlignment(.leading)
                            Spacer(minLength: 0)
                            Image(systemName: "chevron.right").foregroundStyle(Theme.textSecondary).accessibilityHidden(true)
                        }
                        .card()
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                }
                Text("Best lifts").font(.flexTitle).foregroundStyle(Theme.text).padding(.top, 12).accessibilityAddTraits(.isHeader)
                Text(data.lifts.isEmpty ? "Log a set of 1 to 12 reps with a weight to see your estimated max." : "Estimated one-rep max, from sets of 1 to 12 reps.")
                    .font(.flexSubheadline).foregroundStyle(Theme.textSecondary)
                ForEach(data.lifts) { row($0) }
            }
            .padding(16)
        }
        .tabBarRoom()
        .background(ScreenBackground())
        .navigationTitle("Lifetime")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func row(_ lift: LiftBest) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(lift.name).foregroundStyle(Theme.text)
            HStack(alignment: .firstTextBaseline) {
                Text(unit.text(kilograms: lift.kilograms)).font(.flexTitle).foregroundStyle(Theme.text)
                Spacer(minLength: 8)
                if let percent = lift.percent(ofBodyWeight: model.bodyWeight?.weight) {
                    Text("\(percent)% of body weight").font(.flexSubheadline).foregroundStyle(Theme.textSecondary)
                }
            }
        }
        .card()
        .accessibilityElement(children: .combine)
    }
}
