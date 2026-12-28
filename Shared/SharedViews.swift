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
