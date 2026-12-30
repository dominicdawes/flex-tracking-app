import FlexCore
import SwiftUI

/// Asks one question at a time (S22). Each answer is saved before the next
/// question, so quitting halfway loses nothing and returns to the same step.
struct WelcomeView: View {
    static let doneKey = "welcomeDone"
    static let stepKey = "welcomeStep"

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage("weightUnit") private var unit = WeightUnit.lb
    @State private var step: WelcomeStep
    @State private var answers: Answers
    @State private var error: String?
    @State private var isAsking = false
    private let model: AppModel
    private let onDone: () -> Void

    init(model: AppModel, onDone: @escaping () -> Void) {
        self.model = model
        self.onDone = onDone
        let saved = UserDefaults.standard.string(forKey: Self.stepKey).flatMap(WelcomeStep.init)
        _step = State(initialValue: LaunchOptions.current.welcomeStep ?? saved ?? .name)
        _answers = State(initialValue: Answers(model))
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                if step == .name { PoseView(pose: .classic, muscles: .statue).frame(height: 220).environment(\.bodySex, answers.sex ?? .male) }
                AnswerForm(step: step, answers: $answers)
            }
                .padding(16)
                .id(step)
                .transition(.opacity)
        }
        .scrollBounceBehavior(.basedOnSize)
        .scrollDismissesKeyboard(.interactively)
        // As the keyboard lifts the buttons, SwiftUI moves the field to this edge: above the buttons and their fade.
        .safeAreaPadding(.bottom, 40)
        .safeAreaInset(edge: .top, spacing: 0) { header }
        .screenBackground { buttons }
        .errorAlert($error)
    }

    private var header: some View {
        VStack(spacing: 4) {
            HStack {
                Button { if let previous = step.previous { go(to: previous) } } label: {
                    Image(systemName: "chevron.left").frame(width: 44, height: 44)
                }
                .accessibilityLabel("Back")
                .opacity(step.previous == nil ? 0 : 1)
                .disabled(step.previous == nil)
                Spacer()
                Button("Set up later", action: finish).buttonStyle(TextButtonStyle(color: Theme.text))
            }
            .foregroundStyle(Theme.text)
            ProgressView(value: Double(step.number), total: Double(WelcomeStep.allCases.count))
                .accessibilityLabel("Step \(step.number) of \(WelcomeStep.allCases.count)")
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
        .background(Theme.background)
    }

    private var buttons: some View {
        VStack(spacing: 4) {
            if let missing = answers.missing(step) {
                Text(missing)
                    .font(.flexFootnote)
                    .foregroundStyle(Theme.textSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.bottom, 12)
            }
            // Choosing the function inside `action:` crashes the compiler in Xcode 26.6.
            Button(step == .health ? "Use Apple Health" : step == .location ? "Use my location" : "Continue") {
                switch step {
                case .health: useHealth()
                case .location: useLocation()
                default: save()
                }
            }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(!answers.isReady(step) || isAsking)
            Button(step.isPermission ? "Not now" : "Skip", action: advance)
                .font(.flexHeadline)
                .buttonStyle(TextButtonStyle(color: Theme.text, maxWidth: .infinity))
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
        .padding(.horizontal, 16)
        .padding(.top, 8)
    }

    private func save() {
        do {
            try answers.save(step, to: model)
            if step == .weight { unit = answers.weight.unit }
            advance()
        } catch {
            self.error = error.localizedDescription
        }
    }

    private func useHealth() {
        isAsking = true
        Task {
            defer { isAsking = false }
            do {
                try await model.useHealth()
                advance()
            } catch {
                self.error = error.localizedDescription
            }
        }
    }

    /// Whatever the answer is, the welcome goes on.
    private func useLocation() {
        isAsking = true
        Task {
            await model.finder.allow()
            isAsking = false
            advance()
        }
    }

    private func advance() {
        if let next = step.next { go(to: next) } else { finish() }
    }

    private func go(to next: WelcomeStep) {
        withAnimation(reduceMotion ? nil : .smooth(duration: 0.25)) { step = next }
        if !LaunchOptions.current.usesDemoData {
            UserDefaults.standard.set(next.rawValue, forKey: Self.stepKey)
        }
    }

    private func finish() {
        if !LaunchOptions.current.usesDemoData {
            UserDefaults.standard.set(true, forKey: Self.doneKey)
        }
        onDone()
    }
}

/// Changes one answer from Profile.
struct AnswerPage: View {
    @Environment(\.dismiss) private var dismiss
    @State private var answers: Answers
    @State private var error: String?
    private let step: WelcomeStep
    private let model: AppModel

    init(step: WelcomeStep, model: AppModel) {
        self.step = step
        self.model = model
        _answers = State(initialValue: Answers(model))
    }

    var body: some View {
        ScrollView {
            AnswerForm(step: step, answers: $answers).padding(16)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(ScreenBackground())
        .navigationTitle(step.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Save", action: save).disabled(!answers.isReady(step))
            }
        }
        .errorAlert($error)
    }

    private func save() {
        do {
            try answers.save(step, to: model)
            dismiss()
        } catch {
            self.error = error.localizedDescription
        }
    }
}
