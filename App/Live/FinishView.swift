import FlexCore
import SwiftUI

/// What was done, how hard it felt, then Save.
struct FinishView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .headline) private var barHeight = 52.0
    @AppStorage("weightUnit") private var unit = WeightUnit.lb
    @AppStorage("effortScale") private var scale = EffortScale.rpe
    let live: LiveModel
    @State private var rpe: Double?
    @State private var notes: String
    @State private var asksToDiscard = false
    @State private var titleBottom: CGFloat = 0
    private let opened = Date()
    private let muscles: [MuscleUse]

    init(live: LiveModel) {
        self.live = live
        muscles = Training.muscleShares(of: live.session).uses()
        _notes = State(initialValue: live.session.notes)
    }

    var body: some View {
        let progress = live.workout.progress
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    if progress.done > 0 { PoseView(pose: .jump, muscles: muscles).frame(height: 240).frame(maxWidth: .infinity) }
                    DisplayTitle(lead: "Workout", accent: progress.done == 0 ? "empty" : "done").largeTitle(bottom: $titleBottom)
                    ViewThatFits(in: .horizontal) {
                        HStack(alignment: .top, spacing: 32) { facts(progress.done) }
                        VStack(alignment: .leading, spacing: 12) { facts(progress.done) }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .card()
                    if let end = live.endsAt {
                        Text("Ends at your last set, \(end.formatted(date: .omitted, time: .shortened)).").foregroundStyle(Theme.textSecondary)
                    }
                    if progress.done < progress.planned {
                        let left = progress.planned - progress.done
                        Text("\(left) planned \(left == 1 ? "set was" : "sets were") not done.").foregroundStyle(Theme.textSecondary)
                    }
                    if progress.done > 0 {
                        medals
                        exercises
                        if scale != .hidden {
                            VStack(alignment: .leading, spacing: 12) {
                                Text("How hard was it?").font(.flexTitle).foregroundStyle(Theme.text).accessibilityAddTraits(.isHeader)
                                EffortPicker(scale: .rpe, name: "Workout", rpe: rpe) { rpe = $0 }
                            }
                            .card()
                        }
                        TextField("Notes", text: $notes, axis: .vertical).lineLimit(2...8).card()
                    }
                    Button("Discard workout", role: .destructive) { asksToDiscard = true }
                        .foregroundStyle(Theme.errorText)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .confirmationDialog("Discard this workout?", isPresented: $asksToDiscard, titleVisibility: .visible) {
                            Button("Discard for good", role: .destructive) { live.discard() }
                        } message: {
                            Text(progress.done == 0 ? "Nothing was logged." : "Its \(progress.done) logged \(progress.done == 1 ? "set is" : "sets are") deleted. This cannot be undone.")
                        }
                }
                .padding(16)
                .headerPage()
            }
            .collapsingHeader(progress.done == 0 ? "Empty" : "Done", start: live.session.name, below: titleBottom)
            .scrollDismissesKeyboard(.interactively)
            .screenBackground {
                buttons(hasSets: progress.done > 0)
                    .dynamicTypeSize(...DynamicTypeSize.accessibility2)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
            }
            .navigationTitle(live.session.name)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Keep training") { dismiss() } }
            }
        }
        .flexStyle()
        // An alert on the screen below cannot show while this one is open.
        .errorAlert(Binding(get: { live.error }, set: { live.error = $0 }))
    }

    /// The story gets two thirds and the bright color, and Save the rest. Both save.
    @ViewBuilder
    private func buttons(hasSets: Bool) -> some View {
        if !hasSets {
            Button("Save workout", action: save).buttonStyle(PrimaryButtonStyle()).disabled(true)
        } else if typeSize.isAccessibilitySize {
            VStack(spacing: 8) {
                postButton
                Button("Save workout", action: save).buttonStyle(SecondaryButtonStyle())
            }
        } else {
            GeometryReader { bar in
                let third = (bar.size.width - 12) / 3
                HStack(spacing: 12) {
                    Button("Save", action: save).buttonStyle(SecondaryButtonStyle()).accessibilityLabel("Save workout").frame(width: third)
                    postButton
                }
            }
            .frame(height: barHeight)
        }
    }

    private var postButton: some View {
        Button { app.finishForStory(live, rpe: rpe, notes: trimmedNotes) } label: {
            HStack(spacing: 8) {
                Image(systemName: "plus.circle").font(.system(size: 22, weight: .semibold)).accessibilityHidden(true)
                Text("Post to story")
            }
        }
        .buttonStyle(PrimaryButtonStyle())
        .accessibilityHint("Saves the workout, then opens the picture")
    }

    private var trimmedNotes: String { notes.trimmingCharacters(in: .whitespacesAndNewlines) }

    private func save() { live.finish(rpe: rpe, notes: trimmedNotes) }

    @ViewBuilder
    private func facts(_ done: Int) -> some View {
        fact("Time", clockText(Int(live.workout.elapsed(at: live.endsAt ?? opened))))
        fact("Sets", "\(done)")
        fact("Volume", "\(Int(live.workout.volume(in: unit).rounded()).formatted()) \(unit.rawValue)")
    }

    private func fact(_ name: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(name).font(.flexFootnote).foregroundStyle(Theme.textSecondary)
            Text(value).font(.flexReps).foregroundStyle(Theme.text).dynamicTypeSize(...DynamicTypeSize.accessibility1)
        }
        .lineLimit(1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(name)
        .accessibilityValue(value)
    }

    @ViewBuilder
    private var medals: some View {
        let won = live.workout.allMedals
        if !won.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                Text("Records").font(.flexTitle).foregroundStyle(Theme.text).accessibilityAddTraits(.isHeader)
                ForEach(Array(won.enumerated()), id: \.offset) { _, record in
                    HStack(alignment: .firstTextBaseline, spacing: 12) {
                        Image(systemName: "medal.fill").foregroundStyle(Theme.accentText).accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(record.name).foregroundStyle(Theme.text)
                            Text(record.medals.map(\.title).joined(separator: " · ")).font(.flexFootnote).foregroundStyle(Theme.textSecondary)
                        }
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .card()
        }
    }

    private var exercises: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(live.workout.exercises.filter { !$0.sets.isEmpty }) { exercise in
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    Text(exercise.name).foregroundStyle(Theme.text)
                    Spacer(minLength: 0)
                    Text("\(exercise.sets.count) \(exercise.sets.count == 1 ? "set" : "sets")").monospacedDigit().foregroundStyle(Theme.textSecondary)
                }
                .accessibilityElement(children: .combine)
            }
        }
        .card()
    }
}
