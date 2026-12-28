import FlexCore
import SwiftUI

/// Body weight on a ruler (S18).
struct WeightPicker: View {
    @Binding var weight: Weight
    /// The weight before the unit was switched, so switching back does not drift.
    @State private var source: Weight?

    var body: some View {
        VStack(spacing: 24) {
            // Passing `switchUnit` itself crashes the compiler in Xcode 26.6.
            Picker("Weight unit", selection: Binding(get: { weight.unit }, set: { switchUnit(to: $0) })) {
                Text("Pounds").tag(WeightUnit.lb)
                Text("Kilograms").tag(WeightUnit.kg)
            }
            .pickerStyle(.segmented)
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                SteadyNumber(text: weight.text)
                Text(weight.unit.rawValue).font(.flexTitle).foregroundStyle(Theme.textSecondary)
            }
            .accessibilityHidden(true) // the ruler says it
            .padding(.top, 24)
            RulerView(ruler: WeightRuler(unit: weight.unit), weight: Binding(
                get: { weight },
                set: { weight = $0; source = nil }
            ))
            .id(weight.unit)
        }
    }

    private func switchUnit(to unit: WeightUnit) {
        guard unit != weight.unit else { return }
        let original = source ?? weight
        let ruler = WeightRuler(unit: unit)
        weight = original.unit == unit ? original : ruler.weight(at: ruler.tick(nearest: original))
        source = original
    }
}

private struct RulerView: View {
    let ruler: WeightRuler
    @Binding var weight: Weight
    @State private var position = ScrollPosition()
    /// Only the user's own scrolling changes the weight.
    @State private var isMoving = false
    private let spacing = 12.0

    var body: some View {
        GeometryReader { geometry in
            ScrollView(.horizontal) {
                LazyHStack(alignment: .top, spacing: 0) {
                    ForEach(ruler.ticks, id: \.self) { RulerMark(tick: $0, spacing: spacing) }
                }
                // Padding instead of content margins, which iOS leaves out when it
                // places the first position. Now the offset is the tick times the spacing.
                .padding(.horizontal, max(0, (geometry.size.width - spacing) / 2))
            }
            .scrollIndicators(.hidden)
            .scrollTargetBehavior(SnapToTicks(spacing: spacing))
            .scrollPosition($position)
            .onScrollPhaseChange { _, phase in isMoving = phase != .idle }
            .onScrollGeometryChange(for: Int.self) { [spacing] scroll in
                Int((scroll.contentOffset.x / spacing).rounded())
            } action: { _, index in
                if isMoving { pick(index) }
            }
            .overlay(alignment: .top) {
                Capsule().fill(Theme.accentText).frame(width: 3, height: 64).allowsHitTesting(false)
            }
        }
        .frame(height: 96)
        .dynamicTypeSize(...DynamicTypeSize.xLarge) // the number above shows the value large
        .onAppear(perform: showWeight)
        .onChange(of: weight) { if !isMoving { showWeight() } }
        .sensoryFeedback(.selection, trigger: weight)
        .accessibilityElement()
        .accessibilityLabel("Body weight")
        .accessibilityValue("\(weight.text) \(weight.unit == .lb ? "pounds" : "kilograms")")
        .accessibilityAdjustableAction { direction in
            let step = direction == .increment ? 1 : -1
            let tick = ruler.tick(nearest: weight) + step
            if ruler.ticks.contains(tick) { weight = ruler.weight(at: tick) }
        }
    }

    /// Scrolling only writes when it reaches another mark. A weight between
    /// marks, such as 160.2, stays as typed until the user moves the ruler.
    private func pick(_ index: Int) {
        let tick = min(max(ruler.ticks.lowerBound + index, ruler.ticks.lowerBound), ruler.ticks.upperBound)
        if tick != ruler.tick(nearest: weight) { weight = ruler.weight(at: tick) }
    }

    private func showWeight() {
        position.scrollTo(x: Double(ruler.tick(nearest: weight) - ruler.ticks.lowerBound) * spacing)
    }
}

/// Stops the ruler on a mark, never between two.
private struct SnapToTicks: ScrollTargetBehavior {
    let spacing: Double

    func updateTarget(_ target: inout ScrollTarget, context: TargetContext) {
        target.rect.origin.x = (target.rect.origin.x / spacing).rounded() * spacing
    }
}

private struct RulerMark: View {
    let tick: Int
    let spacing: Double

    var body: some View {
        let isWhole = tick % WeightRuler.ticksPerUnit == 0
        let isLabeled = tick % (5 * WeightRuler.ticksPerUnit) == 0
        VStack(spacing: 8) {
            Capsule()
                .fill(isLabeled ? Theme.text : Theme.textSecondary)
                .frame(width: isLabeled ? 2 : 1, height: isLabeled ? 48 : isWhole ? 32 : 18)
            if isLabeled {
                Text("\(tick / WeightRuler.ticksPerUnit)")
                    .font(.flexFootnote)
                    .foregroundStyle(Theme.textSecondary)
                    .fixedSize()
            }
        }
        .frame(width: spacing, height: 96, alignment: .top)
    }
}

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
