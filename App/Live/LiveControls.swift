import FlexCore
import SwiftUI
import UIKit

/// A large number between − and +. Tap it to type. Its digits roll when it
/// changes (S7), and stay still with Reduce Motion on.
struct NumberField: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// For VoiceOver, such as "Set 1 weight".
    let name: String
    let value: String
    /// After the value for VoiceOver, such as "pounds".
    let unit: String
    var font = Font.flexSet
    let onStep: (Int) -> Void
    let onType: (String) -> Void
    @State private var isTyping = false
    @State private var typed = ""
    @FocusState private var hasFocus: Bool

    var body: some View {
        HStack(spacing: 4) {
            step("minus", "Less: \(name)", -1)
            Group {
                if isTyping {
                    TextField(value, text: $typed)
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.center)
                        .focused($hasFocus)
                        .onAppear { hasFocus = true }
                        .onChange(of: typed) { _, text in if !text.isEmpty { onType(text) } }
                        .onChange(of: hasFocus) { _, isOn in if !isOn { isTyping = false } }
                        .accessibilityLabel(name)
                } else {
                    Button {
                        typed = ""
                        isTyping = true
                    } label: {
                        Text(value)
                            .contentTransition(reduceMotion ? .identity : .numericText())
                            .animation(reduceMotion ? nil : .snappy(duration: 0.25), value: value)
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(name)
                    .accessibilityValue("\(value) \(unit)")
                    .accessibilityHint("Type a number")
                }
            }
            .font(font)
            .foregroundStyle(Theme.text)
            .lineLimit(1)
            .minimumScaleFactor(0.4)
            step("plus", "More: \(name)", 1)
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility1) // already very large
    }

    private func step(_ symbol: String, _ label: String, _ change: Int) -> some View {
        Button {
            isTyping = false
            onStep(change)
        } label: {
            Image(systemName: symbol)
                .font(.title3)
                .foregroundStyle(Theme.text)
                .frame(width: 48, height: 48)
                .background(Theme.surfaceRaised, in: .circle)
        }
        .buttonStyle(.plain)
        .buttonRepeatBehavior(.enabled)
        .accessibilityLabel(label)
    }
}

@MainActor
func closeKeyboard() {
    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
}

/// RPE or RIR as chips, with a color and a plain sentence (S33).
struct EffortPicker: View {
    let scale: EffortScale
    /// For VoiceOver, such as "Set 1".
    let name: String
    let rpe: Double?
    let onPick: (Double?) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    ForEach(Effort.choices, id: \.self) { choice in
                        let isPicked = rpe == choice
                        Button { onPick(isPicked ? nil : choice) } label: {
                            Text(scale.short(choice))
                                .font(.flexHeadline)
                                .monospacedDigit()
                                .foregroundStyle(isPicked ? Effort.color(choice) : Theme.text)
                                .frame(minWidth: 44, minHeight: 44)
                                .background(isPicked ? Theme.surfaceSelected : Theme.surfaceRaised, in: .capsule)
                                .overlay { Capsule().strokeBorder(Effort.color(choice), lineWidth: isPicked ? 2 : 0) }
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("\(name) \(scale.text(choice))")
                        .accessibilityValue(Effort.sentence(choice))
                        .accessibilityAddTraits(isPicked ? .isSelected : [])
                    }
                }
            }
            .scrollIndicators(.hidden)
            // Most sets are a 6 or more, so those show first.
            .defaultScrollAnchor(rpe.map { $0 < 5 } == true ? .leading : .trailing)
            Text(rpe.map { "\(scale.text($0)) · \(Effort.sentence($0))" } ?? (scale == .rir ? "Reps in reserve" : "Effort (RPE)"))
                .font(.flexFootnote)
                .foregroundStyle(rpe.map(Effort.color) ?? Theme.textSecondary)
        }
    }
}

/// A note for a workout, an exercise or a set (M13).
struct NoteSheet: View {
    @Environment(\.dismiss) private var dismiss
    let title: String
    @State var text: String
    let onSave: (String) -> Void
    @FocusState private var hasFocus: Bool

    var body: some View {
        NavigationStack {
            Form {
                TextField("Note", text: $text, axis: .vertical)
                    .lineLimit(4...12)
                    .focused($hasFocus)
                    .listRowBackground(Theme.surface)
            }
            .flexList()
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        onSave(text.trimmingCharacters(in: .whitespacesAndNewlines))
                        dismiss()
                    }
                }
            }
            .onAppear { hasFocus = true }
        }
        .flexStyle()
        .presentationDetents([.medium, .large])
    }
}

/// Any rest up to 15 minutes, or no countdown (M12).
struct RestWheel: View {
    @Environment(\.dismiss) private var dismiss
    @State var seconds: Int
    let isBreak: Bool
    let onSave: (Int?) -> Void

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                Picker("Rest", selection: $seconds) {
                    Text("No timer, count up").tag(0)
                    ForEach(Array(stride(from: 5, through: RestTimer.longest, by: 5)), id: \.self) { Text(durationText($0)).tag($0) }
                }
                .pickerStyle(.wheel)
                Text(isBreak ? "For this break today." : "For every set of this block today.").font(.flexFootnote).foregroundStyle(Theme.textSecondary)
            }
            .padding(16)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(ScreenBackground())
            .navigationTitle("Rest")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Set rest") {
                        onSave(seconds == 0 ? nil : seconds)
                        dismiss()
                    }
                }
            }
        }
        .flexStyle()
        .presentationDetents([.medium, .large])
    }
}

/// Settings for the live workout (S32, S33, S36, S49).
struct LiveSettings: View {
    @AppStorage("effortScale") private var effort = EffortScale.rpe
    @AppStorage("liveButtons") private var showsButtons = false
    @AppStorage(AlertSetting.sound) private var sound = true
    @AppStorage(AlertSetting.speech) private var speech = true
    @AppStorage(AlertSetting.haptics) private var haptics = true
    @AppStorage(AlertSetting.warning) private var warning = true
    @AppStorage(AlertSetting.flash) private var flash = false
    @AppStorage(RestAlarm.setting) private var alarm = false
    @AppStorage(StreakWin.setting) private var celebrates = true
    @State private var isRefused = false

    var body: some View {
        Section {
            Picker("Effort", selection: $effort) {
                ForEach(EffortScale.allCases, id: \.self) { Text($0.title) }
            }
            Toggle("Show exercise buttons", isOn: $showsButtons)
            Toggle("Celebrate my streak", isOn: $celebrates)
        } header: {
            Text("Live workout").foregroundStyle(Theme.textSecondary)
        } footer: {
            Text("Exercise buttons are note, history, order and remove. When this is off, they are in a menu.\n\nThe celebration comes after the workout that finishes your week.")
                .foregroundStyle(Theme.textSecondary)
        }
        .listRowBackground(Theme.surface)
        Section {
            Toggle("Sound", isOn: $sound)
            Toggle("Say the exercise or rest", isOn: $speech)
            Toggle("Vibrate", isOn: $haptics)
            Toggle("Beep 3, 2, 1 before a change", isOn: $warning)
            Toggle("Flash when rest ends", isOn: $flash)
            Toggle("Alarm when rest ends", isOn: $alarm)
        } header: {
            Text("Timers").foregroundStyle(Theme.textSecondary)
        } footer: {
            Text(isRefused ? "Alarms are off for FLEX in the Settings app, so you get a notification instead." : "The alarm rings when your iPhone is locked, also on silent and in a Focus. You stop it like any alarm. Without it you get a notification.\n\nBeeps and the ding play even when your iPhone is on silent. The flash is one slow fade. With Reduce Motion on, it is a still banner.").foregroundStyle(Theme.textSecondary)
        }
        .listRowBackground(Theme.surface)
        .onChange(of: alarm) { _, isOn in
            guard !LaunchOptions.current.usesDemoData else { return }
            guard isOn else { return RestAlarm.turnOff() }
            Task {
                isRefused = await !RestAlarm.askPermission()
                if isRefused { alarm = false }
            }
        }
    }
}
