import FlexCore
import SwiftUI

/// A stepper with its value beside its name.
struct ValueStepper: View {
    let title: String
    let value: String
    let range: ClosedRange<Int>
    let step: Int
    @Binding var amount: Int
    /// For VoiceOver, when the title alone does not say which set it belongs to.
    var spokenTitle: String?
    var titleColor = Theme.textSecondary

    var body: some View {
        // A stepper reads out everything in its label, so its name and value are
        // drawn beside it. Otherwise VoiceOver says both twice.
        HStack(spacing: 8) {
            LabeledContent {
                Text(value).monospacedDigit().foregroundStyle(Theme.text)
            } label: {
                Text(title).foregroundStyle(titleColor)
            }
            .accessibilityHidden(true)
            Stepper(spokenTitle ?? title, value: $amount, in: range, step: step)
                .labelsHidden()
                .accessibilityValue(value)
        }
    }
}

/// A name with a text field beside it. A tap anywhere on the row starts typing,
/// because the field itself is only as wide as its text. The field needs its own
/// accessibility label, because VoiceOver would otherwise say both names.
struct FieldRow<Field: View>: View {
    let title: String
    @ViewBuilder let field: Field
    @FocusState private var isTyping: Bool

    var body: some View {
        LabeledContent { field.focused($isTyping) } label: { Text(title).accessibilityHidden(true) }
            .frame(minHeight: 28)
            .contentShape(.rect)
            .simultaneousGesture(TapGesture().onEnded { isTyping = true })
    }
}

/// A menu of choices whose picked value wraps. The system one cuts off long
/// choices at large text sizes.
struct MenuPicker<Value: Hashable, Choices: View>: View {
    let title: String
    let picked: String
    @Binding var selection: Value
    @ViewBuilder let choices: Choices

    var body: some View {
        Menu {
            Picker(title, selection: $selection) { choices }.pickerStyle(.inline).labelsHidden()
        } label: {
            LabeledContent {
                HStack(spacing: 4) {
                    Text(picked).multilineTextAlignment(.leading)
                    Image(systemName: "chevron.up.chevron.down").font(.footnote).accessibilityHidden(true)
                }
                .foregroundStyle(Theme.accentText)
            } label: {
                Text(title).foregroundStyle(Theme.text)
            }
            .contentShape(.rect)
        }
        .accessibilityLabel(title)
        .accessibilityValue(picked)
    }
}

/// An icon beside text that lines up when it wraps. The system one lets the
/// second line slide under the icon.
struct WrappingLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            configuration.icon
            configuration.title.multilineTextAlignment(.leading)
        }
    }
}

extension LabelStyle where Self == WrappingLabelStyle {
    static var wrapping: WrappingLabelStyle { WrappingLabelStyle() }
}

/// A time that can be turned off. Off is nil.
struct OptionalTime: View {
    let title: String
    /// What it starts at when the user turns it on.
    let usual: Int
    var range = 5...900
    @Binding var seconds: Int?

    var body: some View {
        Toggle(title, isOn: Binding(
            get: { seconds != nil }, set: { isOn in seconds = isOn ? usual : nil }
        ))
        .foregroundStyle(Theme.text)
        if let seconds {
            ValueStepper(
                title: "\(title) time", value: durationText(seconds), range: range, step: seconds >= 60 ? 15 : 5,
                amount: Binding(get: { self.seconds ?? seconds }, set: { self.seconds = $0 })
            )
        }
    }
}

/// The top of a flow that asks one question at a time.
struct StepHeader<Trailing: View>: View {
    let step: Int
    let count: Int
    let onBack: (() -> Void)?
    @ViewBuilder let trailing: Trailing

    var body: some View {
        VStack(spacing: 4) {
            HStack {
                Button { onBack?() } label: {
                    Image(systemName: "chevron.left").frame(width: 44, height: 44)
                }
                .accessibilityLabel("Back")
                .opacity(onBack == nil ? 0 : 1)
                .disabled(onBack == nil)
                Spacer()
                trailing.frame(minWidth: 44, minHeight: 44)
            }
            .foregroundStyle(Theme.text)
            ProgressView(value: Double(step), total: Double(count))
                .accessibilityLabel("Step \(step) of \(count)")
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
        .background(Theme.background)
    }
}

/// Says what just happened, and lets the user take it back.
struct UndoMessage: Equatable {
    let id = UUID()
    let text: String
    let undo: () -> Void

    static func == (a: UndoMessage, b: UndoMessage) -> Bool { a.id == b.id }
}

extension View {
    func undoBanner(_ message: Binding<UndoMessage?>) -> some View {
        modifier(UndoBanner(message: message))
    }
}

private struct UndoBanner: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var usesVoiceOver
    @Binding var message: UndoMessage?

    func body(content: Content) -> some View {
        content
            .safeAreaInset(edge: .bottom) {
                if let message {
                    HStack(spacing: 12) {
                        Text(message.text).foregroundStyle(Theme.text)
                        Spacer(minLength: 0)
                        Button("Undo") {
                            message.undo()
                            self.message = nil
                        }
                        .font(.flexHeadline)
                        .foregroundStyle(Theme.accentText)
                        .frame(minWidth: 44, minHeight: 44)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 6)
                    .background(Theme.surfaceRaised, in: .rect(cornerRadius: 16))
                    .padding(.horizontal, 16)
                    .padding(.bottom, 8)
                    .transition(.opacity)
                }
            }
            .animation(reduceMotion ? nil : .smooth(duration: 0.2), value: message)
            .task(id: message?.id) {
                guard let message else { return }
                AccessibilityNotification.Announcement(message.text).post()
                try? await Task.sleep(for: .seconds(usesVoiceOver ? 20 : 6))
                if !Task.isCancelled { self.message = nil }
            }
    }
}
