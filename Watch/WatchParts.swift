import FlexCore
import SwiftUI

/// The one main button of a screen.
struct WatchPrimaryStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.flexHeadline)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .foregroundStyle(isEnabled ? Theme.onAccent : Theme.textSecondary)
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(isEnabled ? Theme.accent : Theme.surfaceRaised, in: .capsule)
            .opacity(configuration.isPressed ? 0.8 : 1)
    }
}

struct WatchSecondaryStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.flexHeadline)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .foregroundStyle(Theme.text)
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(Theme.surfaceRaised, in: .capsule)
            .opacity(configuration.isPressed ? 0.8 : 1)
    }
}

extension View {
    func watchCard() -> some View {
        padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.surface, in: .rect(cornerRadius: 16))
            .contentShape(.rect)
    }

    func errorAlert(_ message: Binding<String?>) -> some View {
        alert("That could not be saved", isPresented: Binding(
            get: { message.wrappedValue != nil }, set: { if !$0 { message.wrappedValue = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(message.wrappedValue ?? "")
        }
    }

    /// Calls `onStep` for each click of the Digital Crown. Only one view on the
    /// screen may have this on at a time.
    func crownSteps(isOn: Bool, onStep: @escaping (Int) -> Void) -> some View {
        modifier(CrownSteps(isOn: isOn, onStep: onStep))
    }
}

/// Reports differences, never a value, so a number that changes for another
/// reason cannot set off the Crown, and the Crown cannot loop.
private struct CrownSteps: ViewModifier {
    let isOn: Bool
    let onStep: (Int) -> Void
    @State private var turn = 0.0
    @State private var last = 0
    @FocusState private var hasCrown: Bool

    func body(content: Content) -> some View {
        content
            .focusable(isOn)
            .focused($hasCrown)
            .focusEffectDisabled()
            .digitalCrownRotation($turn, from: -100_000, through: 100_000, by: 1, sensitivity: .low, isContinuous: false, isHapticFeedbackEnabled: true)
            .digitalCrownAccessory(.hidden)
            .onChange(of: turn) {
                let now = Int(turn.rounded())
                guard now != last else { return }
                let steps = now - last
                last = now
                if isOn { onStep(steps) }
            }
            .onAppear { hasCrown = isOn }
            .onChange(of: isOn) { hasCrown = isOn }
    }
}

/// "♥ 128", beside the clock.
struct PulseLabel: View {
    @Environment(WatchModel.self) private var model

    var body: some View {
        if let pulse = model.pulse {
            HStack(spacing: 4) {
                Image(systemName: "heart.fill").foregroundStyle(Theme.strainOver)
                Text("\(Int(pulse.bpm.rounded()))").monospacedDigit().foregroundStyle(Theme.text)
            }
            .font(.flexSubheadlineMedium)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Heart rate")
            .accessibilityValue("\(Int(pulse.bpm.rounded())) beats a minute")
        }
    }
}

/// Fills the screen from below and drains as the time runs out.
struct DrainingFill: View {
    /// 1 is full.
    let part: Double
    let color: Color

    var body: some View {
        GeometryReader { screen in
            Rectangle()
                .fill(color.opacity(0.28))
                .frame(height: screen.size.height * min(max(part, 0), 1))
                .frame(maxHeight: .infinity, alignment: .bottom)
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

/// A sheet with a grey close button. The one from watchOS is lime, like the main
/// button of the screen.
struct WatchSheet<Content: View>: View {
    @Environment(\.dismiss) private var dismiss
    let close: String
    @ViewBuilder let content: Content

    var body: some View {
        NavigationStack {
            content.toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(close, systemImage: "xmark") { dismiss() }
                        .labelStyle(.iconOnly)
                        .foregroundStyle(Theme.text)
                        .tint(Theme.surfaceRaised)
                }
            }
        }
    }
}

/// A countdown as large as the screen allows. `room` keeps space for the lines
/// below it, which must not redraw every second. The size comes from the
/// height, because the digits of SteadyNumber cannot shrink on their own.
struct BigClock: View {
    let title: String
    let text: String
    let titleColor: Color
    var color = Theme.text
    let room: CGFloat

    var body: some View {
        GeometryReader { page in
            let titleHeight: CGFloat = 24
            let height = min(max(page.size.height - room - titleHeight, 40), 92)
            VStack(spacing: 0) {
                Text(title).font(.flexHeadline).foregroundStyle(titleColor).lineLimit(1).minimumScaleFactor(0.7).frame(height: titleHeight)
                SteadyNumber(text: text, font: .custom("InstrumentSerif-Regular", fixedSize: min(height / 1.2, page.size.width / 2.4)), color: color)
                    .fixedSize()
                    .frame(height: height)
                Color.clear.frame(height: room)
            }
            .frame(width: page.size.width, height: page.size.height)
        }
    }
}

/// A set's effort, changed with the Crown.
struct EffortChip: View {
    let scale: EffortScale
    let rpe: Double?
    let empty: String

    var body: some View {
        Text(rpe.map(scale.text) ?? empty)
            .font(.flexSubheadlineMedium)
            .foregroundStyle(rpe.map(Effort.color) ?? Theme.textSecondary)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .padding(.horizontal, 12)
            .frame(minHeight: 30)
            .background(Theme.surfaceRaised, in: .capsule)
            .accessibilityLabel("Effort")
            .accessibilityValue(rpe.map(scale.text) ?? "Not rated")
    }
}
