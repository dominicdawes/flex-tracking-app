import FlexCore
import SwiftUI

/// What **Create** can make.
enum NewPlan: CaseIterable {
    case workout, routine, program

    var title: String {
        switch self {
        case .workout: "New workout"
        case .routine: "New routine"
        case .program: "New program"
        }
    }

    var detail: String {
        switch self {
        case .workout: "One session"
        case .routine: "One week that repeats"
        case .program: "Weeks that build to a date"
        }
    }
}

/// The one large button of the Workouts tab (S69). `CreateMenu` opens in its place.
struct CreateCard: View {
    @Environment(AppModel.self) private var model
    @State private var frame = CGRect.zero

    var body: some View {
        Button { model.createFrom = frame } label: { CreateLabel(isOpen: false) }
            .buttonStyle(.plain)
            .accessibilityLabel("Create")
            .accessibilityHint("A new program, routine or individual workout")
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { frame = $0 }
            .task {
                guard LaunchOptions.current.detail == .createMenu else { return }
                try? await Task.sleep(for: .seconds(1)) // where the card stands is known then
                model.createFrom = frame
            }
    }
}

private struct CreateLabel: View {
    let isOpen: Bool

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Create").font(.flexTitle)
                Text("New program or individual workout").font(.flexSubheadline).opacity(0.75)
            }
            .multilineTextAlignment(.leading)
            Spacer(minLength: 0)
            Image(systemName: "arrow.up.right").font(.title2).rotationEffect(.degrees(isOpen ? 90 : 0))
        }
        .foregroundStyle(Theme.onAccent)
        .padding(.horizontal, 22)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, minHeight: 72)
        .background(Theme.accent, in: .rect(cornerRadius: 28))
        .contentShape(.rect(cornerRadius: 28))
    }
}

/// Lies over the whole screen, which dims and blurs. The card stays where it was and
/// turns its arrow down, and the choices drop out from behind it.
struct CreateMenu: View {
    @Environment(\.accessibilityReduceMotion) private var isCalm
    /// Where the card stands on the screen.
    let card: CGRect
    /// Also blurs what is behind, in RootView.
    @Binding var isOpen: Bool
    /// Nil when the user closes it without a choice.
    let onEnd: (NewPlan?) -> Void
    @State private var height: CGFloat = 0
    @State private var isEnding = false

    var body: some View {
        GeometryReader { screen in
            // At the largest text sizes the card moves up, so that every choice fits.
            let top = isOpen ? min(card.minY, max(60, screen.size.height - height - 40)) : card.minY
            ZStack(alignment: .top) {
                Color.black.opacity(isOpen ? 0.66 : 0)
                    .contentShape(.rect)
                    .onTapGesture { end(nil) }
                    .accessibilityHidden(true)
                VStack(spacing: 12) {
                    Button { end(nil) } label: { CreateLabel(isOpen: isOpen) }
                        .accessibilityLabel("Close menu")
                        .zIndex(1)
                    ForEach(Array(NewPlan.allCases.enumerated()), id: \.element) { place, plan in
                        Button { end(plan) } label: { choice(plan) }
                            .opacity(isOpen ? 1 : 0)
                            .scaleEffect(isOpen || isCalm ? 1 : 0.9)
                            .offset(y: isOpen || isCalm ? 0 : -76 * CGFloat(place + 1))
                            .animation(motion?.delay(isOpen ? 0.05 * Double(place) : 0), value: isOpen)
                    }
                }
                .buttonStyle(.plain)
                .frame(width: card.width)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
                .offset(x: card.midX - screen.size.width / 2, y: top)
            }
        }
        .ignoresSafeArea()
        .environment(\.colorScheme, .dark) // the cover is dark in light mode too
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape) { end(nil) }
        .sensoryFeedback(.selection, trigger: isOpen)
        .onAppear { withAnimation(motion) { isOpen = true } }
    }

    private var motion: Animation? { isCalm ? .easeOut(duration: 0.15) : .spring(duration: 0.38, bounce: 0.2) }

    private func choice(_ plan: NewPlan) -> some View {
        VStack(spacing: 2) {
            Text(plan.title).font(.flexHeadline).foregroundStyle(.white)
            Text(plan.detail).font(.flexFootnote).foregroundStyle(.white.opacity(0.7))
        }
        .multilineTextAlignment(.center)
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .frame(maxWidth: 270, minHeight: 64)
        .background(Theme.surfaceRaised, in: .rect(cornerRadius: 24))
        .overlay { RoundedRectangle(cornerRadius: 24).strokeBorder(Theme.border) }
        .contentShape(.rect(cornerRadius: 24))
        .dynamicTypeSize(...DynamicTypeSize.accessibility3)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(plan.title)
        .accessibilityHint(plan.detail)
        .accessibilityAddTraits(.isButton)
    }

    private func end(_ plan: NewPlan?) {
        guard !isEnding else { return } // a double tap picks once
        isEnding = true
        withAnimation(isCalm ? motion : .easeOut(duration: 0.22)) { isOpen = false } completion: { onEnd(plan) }
    }
}
