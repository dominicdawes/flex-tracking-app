import FlexCore
import SwiftUI

/// A large number that does not shift as it changes. Instrument Serif has no
/// fixed-width digits, so each digit gets a slot as wide as 0, its widest.
struct SteadyNumber: View {
    let text: String
    var font = Font.flexNumber
    var color = Theme.text

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(text.enumerated()), id: \.offset) { _, character in
                if character.isNumber {
                    Text("0").hidden().overlay { Text(String(character)).fixedSize() }
                } else {
                    Text(String(character))
                }
            }
        }
        .font(font)
        .foregroundStyle(color)
        .lineLimit(1)
        .dynamicTypeSize(...DynamicTypeSize.accessibility1) // already very large
        .accessibilityElement()
        .accessibilityLabel(text)
    }
}

/// The phases of a workout or block as one colored bar.
struct TimelineBar: View {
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

extension Effort {
    /// The effort scale in docs/DESIGN.md.
    static func color(_ rpe: Double) -> Color {
        switch rpe {
        case ..<6.5: Theme.textSecondary
        case ..<7.5: Theme.muscleSecondary
        case ..<8.5: Theme.accentText
        case ..<9.5: Theme.strainHigh
        default: Theme.strainOver
        }
    }
}

extension View {
    /// Asks whether to throw away a workout that ends in its first minute.
    func shortQuestion(_ live: LiveModel?) -> some View {
        alert("Discard this workout?", isPresented: Binding(get: { live?.shortQuestion != nil }, set: { if !$0 { live?.shortQuestion = nil } })) {
            Button("Discard", role: .destructive) { live?.discard() }
            // Without a set there is nothing to save.
            if live?.workout.progress.done ?? 0 > 0 { Button("Finish and save") { live?.showsFinish = true } }
            Button("Keep training", role: .cancel) {}
        } message: {
            Text(live?.shortQuestion ?? "")
        }
    }

    /// Says that a workout without a single set cannot be saved.
    func emptyQuestion(_ live: LiveModel?) -> some View {
        alert("No workout detected", isPresented: Binding(get: { live?.asksAboutEmpty == true }, set: { if !$0 { live?.asksAboutEmpty = false } })) {
            Button("Resume") {} // first, because a cancel button goes last, below the edge
            Button("Discard", role: .destructive) { live?.discard() }
        } message: {
            Text("This can’t be saved because nothing was logged.")
        }
    }

    /// Asks whether the user is still training, after 15 quiet minutes.
    func quietQuestion(_ live: LiveModel?, onEnd: @escaping () -> Void = {}) -> some View {
        alert("Still training?", isPresented: Binding(get: { live?.asksIfDone == true }, set: { _ in })) {
            #if os(watchOS)
            Button(QuietAnswer.keep.title) { live?.answer(.keep) } // a cancel button goes last, below the edge
            #else
            Button(QuietAnswer.keep.title, role: .cancel) { live?.answer(.keep) }
            #endif
            Button(QuietAnswer.end.title) {
                live?.answer(.end)
                onEnd()
            }
            Button(QuietAnswer.mute.title) { live?.answer(.mute) }
        } message: {
            #if os(watchOS)
            Text(live?.workout.lastDone == nil ? "FLEX pauses soon." : "Or FLEX ends it at your last set.")
            #else
            Text("Nothing has happened for 15 minutes. After 30, FLEX \(live?.workout.lastDone == nil ? "pauses the workout" : "ends the workout at your last set").")
            #endif
        }
    }
}

extension WorkoutType {
    /// Stretching, or a yoga pose. The same on the iPhone and the Watch.
    static let activeRestSymbol = "figure.yoga"

    var symbol: String {
        switch self {
        case .lifting: "dumbbell.fill"
        case .hybrid: "figure.mixed.cardio"
        case .sportSpecific: "sportscourt.fill"
        case .mobility: "figure.flexibility"
        case .pilates: "figure.pilates"
        case .recovery: "figure.mind.and.body"
        case .hiit: "bolt.fill"
        case .sprints: "figure.run"
        case .circuit: "arrow.triangle.2.circlepath"
        }
    }
}
