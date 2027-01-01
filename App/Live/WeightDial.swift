import FlexCore
import SwiftUI

/// The weight of the open set: a large number over a ruler (M6). Tap the number to type
/// one on the keypad.
struct WeightDial: View {
    /// "Set 1 weight"
    let name: String
    let weight: Weight
    let setup: LoadSetup
    /// "lb", or "lb each · 110 lb together"
    let caption: String
    /// In hundredths.
    let onChange: (Int) -> Void
    /// Under the needle while the ruler moves. The set follows when it pauses, because
    /// each change redraws every row, and one of a finished set is saved.
    @State private var turning: Int?
    @State private var saving: Task<Void, Never>?

    var body: some View {
        let scale = WeightScale(setup, now: weight.hundredths), shown = turning ?? weight.hundredths
        VStack(spacing: 2) {
            NumberField(name: name, value: Weight(hundredths: shown, unit: weight.unit).text, unit: weight.unit.rawValue, rolls: turning == nil) { text in
                guard let typed = Weight(text: text.replacingOccurrences(of: ",", with: "."), unit: weight.unit), typed.hundredths >= 0 else { return }
                drop()
                onChange(typed.hundredths)
            }
            Text(caption).font(.flexFootnote).foregroundStyle(Theme.textSecondary).multilineTextAlignment(.center).padding(.bottom, 10)
            MarkRuler(marks: marks(scale), place: scale.place(of: shown)) { index in
                closeKeyboard()
                guard scale.sizes[index] != turning else { return }
                turning = scale.sizes[index]
                saving?.cancel()
                saving = Task {
                    try? await Task.sleep(for: .milliseconds(150))
                    if !Task.isCancelled { save() }
                }
            } onStop: { save() }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(name) ruler")
                .accessibilityValue("\(Weight(hundredths: shown, unit: weight.unit).text) \(weight.unit.rawValue)")
                .accessibilityAdjustableAction { direction in
                    drop()
                    onChange(setup.turning(weight.hundredths, by: direction == .increment ? 1 : -1))
                }
                .sensoryFeedback(.selection, trigger: turning) { _, new in new != nil }
        }
        .onDisappear(perform: save) // the set can close while the ruler glides
    }

    private func marks(_ scale: WeightScale) -> [MarkRuler.Mark] {
        scale.sizes.indices.map { MarkRuler.Mark(label: scale.labeled.contains($0) ? Weight(hundredths: scale.sizes[$0], unit: weight.unit).text : nil) }
    }

    private func save() {
        guard let picked = turning else { return }
        drop()
        if picked != weight.hundredths { onChange(picked) }
    }

    private func drop() {
        saving?.cancel()
        turning = nil
    }
}
