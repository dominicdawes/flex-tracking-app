import FlexCore
import SwiftUI
import WatchKit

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

    func errorAlert(_ message: Binding<String?>, title: String = "That could not be saved") -> some View {
        alert(title, isPresented: Binding(
            get: { message.wrappedValue != nil }, set: { if !$0 { message.wrappedValue = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(message.wrappedValue ?? "")
        }
    }

    /// Calls `onStep` as the Digital Crown turns, or a finger swipes up or down on
    /// the view. Only one view on the screen may have this on at a time. `isFast`
    /// makes fast turns count more, for numbers with a long way to go. Without
    /// `swipes`, use `swipeSteps` on the part that takes the finger.
    func crownSteps(isOn: Bool, isFast: Bool = true, swipes: Bool = true, onStep: @escaping (Int) -> Void) -> some View {
        modifier(CrownSteps(isOn: isOn, isFast: isFast, onStep: onStep)).swipeSteps(isOn: isOn && swipes, isFast: isFast, onStep: onStep)
    }

    /// Up is more, as with the Crown. Sideways swipes still turn the page.
    func swipeSteps(isOn: Bool, isFast: Bool = true, onStep: @escaping (Int) -> Void) -> some View {
        modifier(SwipeSteps(isOn: isOn, isFast: isFast, onStep: onStep))
    }
}

/// Reports differences, never a value, so a number that changes for another
/// reason cannot set off the Crown, and the Crown cannot loop.
private struct CrownSteps: ViewModifier {
    @Environment(WatchModel.self) private var model
    let isOn: Bool
    let isFast: Bool
    let onStep: (Int) -> Void
    @State private var turn = 0.0
    @State private var last = 0
    @State private var speed = TurnSpeed()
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
                let clicks = now - last
                last = now
                let steps = isFast ? speed.steps(clicks, at: ProcessInfo.processInfo.systemUptime) : clicks
                if isOn, !model.ignoresTouches { onStep(steps) }
            }
            .onAppear { hasCrown = isOn }
            .onChange(of: isOn) { hasCrown = isOn }
    }
}

extension EnvironmentValues {
    @Entry var turnPage = TurnPage()
}

/// Goes to the controls (-1) or the exercises (1) beside the workout. Always
/// equal, so that passing it on redraws nothing.
struct TurnPage: Equatable {
    var page: Binding<WatchLiveView.Page>?

    static func == (_: Self, _: Self) -> Bool { true }

    @MainActor
    func callAsFunction(_ way: Int) { withAnimation { page?.wrappedValue = way < 0 ? .controls : .exercises } }
}

private struct SwipeSteps: ViewModifier {
    @Environment(\.turnPage) private var turnPage
    let isOn: Bool
    let isFast: Bool
    let onStep: (Int) -> Void
    /// Clicks counted since the finger went down.
    @State private var counted = 0
    /// Decided once for each swipe. Nil before that.
    @State private var isVertical: Bool?
    @State private var hasTurned = false
    @State private var speed = TurnSpeed()
    @GestureState private var isTouching = false

    func body(content: Content) -> some View {
        content
            .simultaneousGesture(
                DragGesture(minimumDistance: 6)
                    .updating($isTouching) { _, touching, _ in touching = true }
                    .onChanged { move($0) },
                including: isOn ? .all : .subviews
            )
            // Also when the system takes the swipe away, where onEnded is not called.
            .onChange(of: isTouching) { if !isTouching { (counted, isVertical, hasTurned, speed) = (0, nil, false, TurnSpeed()) } }
    }

    private func move(_ drag: DragGesture.Value) {
        let vertical = isVertical ?? (abs(drag.translation.height) > abs(drag.translation.width))
        if isVertical == nil { isVertical = vertical }
        guard isOn else { return }
        guard vertical else {
            // watchOS gives a sideways swipe to this gesture too, and not to the pages.
            if !hasTurned, abs(drag.translation.width) > 24 {
                hasTurned = true
                turnPage(drag.translation.width > 0 ? -1 : 1)
            }
            return
        }
        let now = Int(-drag.translation.height / TurnSpeed.pointsPerClick), clicks = now - counted
        guard clicks != 0 else { return }
        counted = now
        WKInterfaceDevice.current().play(.click)
        onStep(isFast ? speed.steps(clicks, at: drag.time.timeIntervalSinceReferenceDate) : clicks)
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
            .opacity(model.showsEffort ? 0 : 1) // the clock of the rest takes its place
            .animation(.easeInOut(duration: 0.2), value: model.showsEffort)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Heart rate")
            .accessibilityValue("\(Int(pulse.bpm.rounded())) beats a minute")
        }
    }
}

/// Moves something from 0 to 1 in the time a timer has, without steps. The system gets
/// one long animation instead of a new picture many times a second, which a real Watch
/// held back to one a second. It is a clock and not decoration, so Reduce Motion keeps
/// it. With the wrist down, watchOS draws once a second at most.
struct SteadyRise<Content: View>: View {
    @Environment(\.isLuminanceReduced) private var isDimmed
    let start: Date
    /// Nil when there is no end to reach. It then stays at `open`.
    let seconds: Int?
    let isPaused: Bool
    /// Another side of a stretch starts again from 0.
    var side = 0
    var open = 0.0
    let left: (Date) -> TimeInterval?
    @ViewBuilder let content: (Double) -> Content

    var body: some View {
        if isDimmed {
            TimelineView(.periodic(from: start, by: 1)) { content(part(at: $0.date)) }
        } else {
            // Made anew when the wrist comes up, so it starts from the right place.
            Rise(key: .init(start: start, seconds: seconds, isPaused: isPaused, side: side), part: part, left: left, content: content)
        }
    }

    private func part(at date: Date) -> Double {
        guard let seconds, let left = left(date) else { return open }
        return min(max(1 - left / Double(max(seconds, 1)), 0), 1)
    }

    private struct Rise: View {
        struct Key: Equatable {
            let start: Date
            let seconds: Int?
            let isPaused: Bool
            let side: Int
        }

        @Environment(\.scenePhase) private var phase
        let key: Key
        let part: (Date) -> Double
        let left: (Date) -> TimeInterval?
        let content: (Double) -> Content
        @State private var shown: Double?
        /// A new view each time. SwiftUI adds a change to an animation that runs instead
        /// of ending it, so a paused fill would jump down and go on.
        @State private var round = 0

        var body: some View {
            content(shown ?? part(.now)).id(round)
                .onChange(of: key, initial: true) { run() }
                .onChange(of: phase) { if phase == .active { run() } } // the app may have slept
        }

        private func run() {
            var still = Transaction()
            still.disablesAnimations = true
            withTransaction(still) { (shown, round) = (part(.now), round + 1) }
            guard !key.isPaused, key.seconds != nil else { return }
            // In the next turn, or it would be merged with the line above and jump to the end.
            Task { @MainActor in
                guard let left = left(.now), left > 0 else { return }
                // More time left than the whole takes: it has not started yet, as during "Ready".
                let length = min(left, Double(key.seconds ?? 0))
                withAnimation(.linear(duration: length).delay(left - length)) { shown = 1 }
            }
        }
    }
}

/// Rises from the bottom of the screen, and fills it when the time is up.
/// Draw it inside `SteadyRise`, so that it rises without steps.
struct RisingFill: View {
    /// How much of the time has passed. 1 is full.
    let part: Double
    let color: Color
    /// Where it starts, as a part of the height, when something covers the bottom.
    var floor = 0.0

    var body: some View {
        GeometryReader { screen in
            // Moved, not resized: the system can do that without laying out the page.
            UnevenRoundedRectangle(topLeadingRadius: 26, topTrailingRadius: 26)
                .fill(color.opacity(0.28))
                .offset(y: screen.size.height * (1 - floor) * (1 - part))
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

/// A set's effort, changed with the Crown.
struct EffortChip: View {
    let scale: EffortScale
    let rpe: Double?
    let empty: String

    var body: some View {
        Text(rpe.map(scale.text) ?? empty)
            .font(.flexSubheadlineMedium)
            .foregroundStyle(rpe.map(Effort.faceColor) ?? Theme.textSecondary)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .padding(.horizontal, 12)
            .frame(minHeight: 30)
            .background(Theme.surfaceRaised, in: .capsule)
            .accessibilityLabel("Effort")
            .accessibilityValue(rpe.map(scale.text) ?? "Not rated")
    }
}

/// Where the user is on pages above each other. Beside the Crown, which turns them.
struct PageDots: View {
    let count: Int
    /// 0 is the first page. In between while they scroll.
    let place: Double

    var body: some View {
        VStack(spacing: 4) {
            ForEach(0..<count, id: \.self) { index in
                Circle().fill(Theme.text.opacity(1 - 0.6 * min(abs(place - Double(index)), 1))).frame(width: 6, height: 6)
            }
        }
        .accessibilityHidden(true) // the buttons to the other page say it
    }
}

/// A margin at the sides, wider on the larger screens with their round corners. Fills still reach the edge.
struct SideRoom: ViewModifier {
    func body(content: Content) -> some View {
        let height = WKInterfaceDevice.current().screenBounds.height
        content.safeAreaPadding(.horizontal, height > 235 ? 6 : height > 205 ? 4 : 1)
    }
}

/// Uses the room that watchOS leaves empty between the heart rate and the page, and between
/// the page and its dots. The larger the screen, the more there is.
struct TallPage: ViewModifier {
    func body(content: Content) -> some View {
        let height = WKInterfaceDevice.current().screenBounds.height
        content
            .modifier(SideRoom())
            .padding(.top, height > 235 ? -10 : height > 205 ? -6 : -3)
            .padding(.bottom, height > 235 ? -20 : height > 205 ? -13 : -8)
    }
}
