import FlexCore
import SwiftUI

/// Apple Health in Profile: the switch, and what FLEX can read (M8).
struct HealthView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("weightUnit") private var unit = WeightUnit.lb
    @State private var summary: HealthSummary?
    @State private var isAsking = false
    @State private var error: String?

    private struct Reload: Equatable { let isOn: Bool, isActive: Bool }

    var body: some View {
        List {
            Section {
                Toggle("Use Apple Health", isOn: Binding(get: { model.usesHealth }, set: { $0 ? turnOn() : model.stopUsingHealth() }))
                    .disabled(isAsking)
            } footer: {
                Text("FLEX saves each finished workout once, with its energy, distance and effort, and the body weight and body fat you type in. It shows the heart rate from your watch, strap or AirPods. What it reads stays in Apple Health and is never copied.")
                    .foregroundStyle(Theme.textSecondary)
            }
            .listRowBackground(Theme.surface)
            if model.usesHealth, let summary {
                if summary.isEmpty { nothing } else { filled(summary) }
            }
        }
        .flexList()
        .navigationTitle("Apple Health")
        .navigationBarTitleDisplayMode(.inline)
        .errorAlert($error)
        .task(id: Reload(isOn: model.usesHealth, isActive: scenePhase == .active)) {
            guard model.usesHealth, scenePhase == .active else { return }
            try? await model.health.askPermission() // iOS only asks about what is new since the last time
            let loaded = await model.health.summary()
            if !Task.isCancelled, summary != loaded { summary = loaded }
        }
    }

    private var nothing: some View {
        Section {
            Text("Nothing to show yet").foregroundStyle(Theme.text)
        } footer: {
            Text("Apple does not tell FLEX if reading is off. To check, open the Health app, tap your picture, then Apps, then FLEX.")
                .foregroundStyle(Theme.textSecondary)
        }
        .listRowBackground(Theme.surface)
    }

    @ViewBuilder
    private func filled(_ summary: HealthSummary) -> some View {
        Section {
            if let weighing = summary.weighing {
                let weight = weighing.weight(in: unit)
                LabeledContent("Body weight, \(weighing.date.formatted(.dateTime.month().day()))", value: "\(weight.text) \(weight.unit.rawValue)")
            }
            if let fat = summary.bodyFat { LabeledContent("Body fat", value: "\(fat.formatted(.number.precision(.fractionLength(0...1))))%") }
            if let steps = summary.stepsToday { LabeledContent("Steps today", value: steps.formatted()) }
            if let calories = summary.caloriesToday { LabeledContent("Active energy today", value: "\(calories.formatted()) cal") }
        }
        .listRowBackground(Theme.surface)
        if !summary.workouts.isEmpty {
            Section {
                ForEach(summary.workouts) { workout in
                    LabeledContent {
                        Text(clockText(workout.seconds)).monospacedDigit()
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(workout.name).foregroundStyle(Theme.text)
                            Text("\(workout.start.formatted(.dateTime.weekday().month().day())) · \(workout.source)")
                                .font(.flexFootnote).foregroundStyle(Theme.textSecondary)
                        }
                    }
                }
            } header: {
                Text("Workouts from other apps").foregroundStyle(Theme.textSecondary)
            }
            .listRowBackground(Theme.surface)
        }
    }

    private func turnOn() {
        isAsking = true
        Task {
            defer { isAsking = false }
            do { try await model.useHealth() } catch { self.error = error.localizedDescription }
        }
    }
}

/// What FLEX does with Apple Health, before it asks.
struct HealthReasons: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            ReasonRow("checkmark.circle", "Saves your workouts", "Each finished workout goes to Apple Health once, with its energy, distance and effort. So do the body weight and body fat you type in.")
            ReasonRow("heart", "Shows your heart rate", "For each set, from a watch, a strap or AirPods that measure it.")
            ReasonRow("figure.run", "Reads your body and activity", "Weight, body fat, steps, active energy and workouts. Only to show them. FLEX never copies or sends them.")
        }
        .card()
    }
}

/// What the location is for, before iOS asks.
struct LocationReasons: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            ReasonRow("mappin.and.ellipse", "Your gym on a story", "The name and rough coordinates, only on a story where you pick that look.")
            ReasonRow("building.2", "Finds your gym", "If you turn it on later, under My gyms.")
            ReasonRow("lock", "Stays on this iPhone", "FLEX sends it to nobody. It leaves only in a picture you share.")
        }
        .card()
    }
}

private struct ReasonRow: View {
    let symbol: String, title: String, detail: String

    init(_ symbol: String, _ title: String, _ detail: String) {
        (self.symbol, self.title, self.detail) = (symbol, title, detail)
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 16) {
            Image(systemName: symbol).foregroundStyle(Theme.accentText).frame(width: 24).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.flexHeadline).foregroundStyle(Theme.text)
                Text(detail).font(.flexSubheadline).foregroundStyle(Theme.textSecondary)
            }
        }
        .accessibilityElement(children: .combine)
    }
}
