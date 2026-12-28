import FlexCore
import SwiftUI

/// The extra timing of a circuit or interval block, with every phase below (S49).
struct BlockOptionsView: View {
    let blockId: UUID
    @Binding var workout: Workout
    /// Kept, so that scrolling a long timeline does not work it out again.
    @State private var phases: [TimelinePhase] = []

    var body: some View {
        if let index = workout.blocks.firstIndex(where: { $0.id == blockId }) {
            let block = Binding(
                get: { workout.blocks.first { $0.id == blockId } ?? Block() },
                set: { changed in
                    if let index = workout.blocks.firstIndex(where: { $0.id == blockId }) { workout.blocks[index] = changed }
                }
            )
            List {
                if workout.blocks[index].type.hasStations { order(block) }
                Section {
                    if workout.blocks[index].type.hasStations {
                        OptionalTime(title: "Rest between stations", usual: 15, range: 0...900, seconds: block.restSeconds)
                        OptionalTime(title: "Rest between rounds", usual: 60, seconds: block.options.roundRestSeconds)
                    }
                    Picker("Start delay", selection: block.options.startDelaySeconds) {
                        Text("Off").tag(Int?.none)
                        ForEach([3, 5, 10, 15, 20, 30, 60], id: \.self) { Text(durationText($0)).tag(Int?.some($0)) }
                    }
                    OptionalTime(title: "Warm-up", usual: 300, range: 5...3600, seconds: block.options.warmUpSeconds)
                    OptionalTime(title: "Cool-down", usual: 180, range: 5...3600, seconds: block.options.coolDownSeconds)
                }
                .listRowBackground(Theme.surface)
                timeline
            }
            .listStyle(.insetGrouped)
            .flexList()
            .navigationTitle("Timing and order")
            .navigationBarTitleDisplayMode(.inline)
            .onChange(of: workout.blocks[index], initial: true) { _, changed in phases = changed.timeline }
        }
    }

    private func order(_ block: Binding<Block>) -> some View {
        Section {
            MenuPicker(title: "Order", picked: block.wrappedValue.options.order.title, selection: block.options.order) {
                ForEach(StationOrder.allCases, id: \.self) { Text($0.title) }
            }
            MenuPicker(title: "Shuffle", picked: block.wrappedValue.options.shuffle.title, selection: block.options.shuffle) {
                ForEach(Shuffle.allCases, id: \.self) { Text($0.title) }
            }
        } footer: {
            Text(block.wrappedValue.options.order.explanation).foregroundStyle(Theme.textSecondary)
        }
        .listRowBackground(Theme.surface)
    }

    @ViewBuilder
    private var timeline: some View {
        if phases.isEmpty {
            Text("Add exercises to see the timeline.")
                .foregroundStyle(Theme.textSecondary)
                .listRowBackground(Color.clear)
        } else {
            Section {
                TimelineBar(phases: phases).frame(height: 28).accessibilityHidden(true)
                ForEach(Array(phases.enumerated()), id: \.offset) { TimelineRow(phase: $0.element) }
            } header: {
                LabeledContent {
                    Text(PlannedLength(phases).text ?? "").foregroundStyle(Theme.text)
                } label: {
                    Text("Timeline").foregroundStyle(Theme.textSecondary)
                }
                .font(.flexHeadline)
                .textCase(nil)
            }
            .listRowBackground(Theme.surface)
        }
    }
}

private struct TimelineRow: View {
    @Environment(AppModel.self) private var model
    let phase: TimelinePhase

    var body: some View {
        HStack(spacing: 12) {
            Circle().fill(phase.kind.color).frame(width: 10, height: 10).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(name).foregroundStyle(Theme.text)
                if phase.kind == .work, let round = phase.round {
                    Text("Round \(round)").font(.flexFootnote).foregroundStyle(Theme.textSecondary)
                }
            }
            Spacer(minLength: 0)
            Text(phase.isEstimate ? "about \(durationText(phase.seconds))" : durationText(phase.seconds))
                .monospacedDigit()
                .foregroundStyle(Theme.textSecondary)
        }
        .accessibilityElement(children: .combine)
    }

    private var name: String {
        phase.exerciseId.flatMap(model.exercise)?.name ?? phase.kind.title
    }
}

/// Every phase in proportion to its length.
private struct TimelineBar: View {
    let phases: [TimelinePhase]

    var body: some View {
        Canvas { context, size in
            let total = Double(max(1, phases.reduce(0) { $0 + $1.seconds }))
            var x = 0.0
            for phase in phases {
                let width = Double(phase.seconds) / total * size.width
                let bar = CGRect(x: x, y: 0, width: max(0.5, width - 1), height: size.height)
                context.fill(Path(roundedRect: bar, cornerRadius: min(3, width / 3)), with: .color(phase.kind.color))
                x += width
            }
        }
    }
}

extension TimelinePhase.Kind {
    /// The ring timer's colors in docs/DESIGN.md.
    var color: Color {
        switch self {
        case .work: Theme.accentText
        case .rest, .roundRest: Theme.infoText
        case .startDelay, .warmUp, .coolDown: Theme.textSecondary
        }
    }
}
