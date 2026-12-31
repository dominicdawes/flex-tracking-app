import FlexCore
import SwiftUI
import WatchKit

private extension RestTimer {
    /// How much of the rest is over, from 0 to 1. A rest without an end stays at 0.
    func passed(at date: Date) -> Double { remaining(at: date).map { 1 - $0 / Double(max(seconds ?? 1, 1)) } ?? 0 }
}

/// The rest, and below it the effort of the set just done. Both are one page that
/// scrolls: the clock shrinks and stays at the top, and the rest of the screen
/// blurs out while the effort blurs in.
struct RestPages: View {
    let live: LiveModel
    let rest: RestTimer
    let isShown: Bool
    @State private var corrects = false

    var body: some View {
        let isHandover = live.changesActivity(after: rest.setId)
        let sprint = !isHandover && live.face(ofSet: rest.setId) == .effort ? live.workout.exercise(ofSet: rest.setId) : nil
        if sprint != nil, corrects || live.asksForResult(rest.setId) {
            ResultPage(
                live: live, setId: rest.setId, title: "Recover", isShown: isShown, start: rest.start,
                clock: { restText(rest, at: $0) },
                part: { rest.passed(at: $0) }
            ) { corrects = false }
        } else {
            RestScroll(live: live, rest: rest, isShown: isShown) { isFront, onRate in
                if isHandover {
                    HandoverPage(live: live, rest: rest, isShown: isFront, onRate: onRate)
                } else if let sprint {
                    RecoverPage(live: live, rest: rest, exercise: sprint, isShown: isFront, onRate: onRate) { corrects = true }
                } else {
                    RestPage(live: live, rest: rest, isShown: isFront, onRate: onRate)
                }
            }
        }
    }
}

/// What is left, or the time so far of a rest without an end.
func restText(_ rest: RestTimer, at date: Date) -> String {
    rest.remaining(at: date).map(countdown) ?? clockText(Int(rest.elapsed(at: date) + 0.05))
}

private func isEnding(_ rest: RestTimer, at date: Date) -> Bool { rest.remaining(at: date).map { $0 <= 3 } ?? false }

/// Keeps room for the clock, which is drawn above the pages so that it can stay
/// while they scroll.
struct ClockSpot: View {
    fileprivate struct Place: Equatable {
        var size: CGFloat
        var middle: CGFloat
    }

    fileprivate struct Key: PreferenceKey {
        static let defaultValue: Place? = nil
        static func reduce(value: inout Place?, nextValue: () -> Place?) { value = value ?? nextValue() }
    }

    fileprivate static let space = "rest"

    let size: CGFloat
    var height: CGFloat?

    var body: some View {
        GeometryReader { box in
            Color.clear.preference(key: Key.self, value: Place(size: size, middle: box.frame(in: .named(Self.space)).midY))
        }
        .frame(height: height ?? size * 0.92)
        .accessibilityHidden(true)
    }
}

/// "Rest", in amber for the last three seconds.
struct RestTitle: View {
    let rest: RestTimer
    var word = "Rest"
    var font = Font.flexHeadline

    var body: some View {
        TimelineView(.periodic(from: rest.start, by: 1)) { context in
            Text(rest.isPaused ? "\(word), paused" : word).font(font).lineLimit(1).minimumScaleFactor(0.7)
                .foregroundStyle(isEnding(rest, at: context.date) ? Theme.warningText : Theme.infoText)
        }
    }
}

/// Moves the pages with the Crown or a finger. There is one place, from 0 to 1, and
/// everything on the screen follows it, so nothing can jump. The Crown is silent
/// while it scrolls, and clicks once it rates.
private struct RestScroll<Page: View>: View {
    @Environment(WatchModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.turnPage) private var turnPage
    @AppStorage("effortScale") private var scale = EffortScale.rpe
    let live: LiveModel
    let rest: RestTimer
    let isShown: Bool
    @ViewBuilder let page: (_ isFront: Bool, _ onRate: @escaping () -> Void) -> Page

    @State private var scroll = PageScroll()
    @State private var spot: ClockSpot.Place?
    /// The Crown changes the effort, no longer the page.
    @State private var rates = false
    @State private var turn = 0.0
    @State private var clicked = 0
    @State private var wait: Task<Void, Never>?
    @FocusState private var hasCrown: Bool
    /// Where the pages were when the finger went down. Nil without one.
    @State private var dragStart: Double?
    @State private var isVertical: Bool?
    @State private var hasTurned = false
    @GestureState private var isTouching = false

    var body: some View {
        let place = scroll.place, hasEffort = scale != .hidden
        GeometryReader { screen in
            let height = screen.size.height, small: CGFloat = height < 175 ? 24 : 28
            ZStack {
                page(isShown && place == 0) { go(toEnd: true) }
                    .frame(width: screen.size.width, height: height)
                    .modifier(Fading(part: place, shift: -height * 0.5, isStill: reduceMotion))
                    // A finger that scrolls must not also press the button it is on.
                    .disabled(dragStart != nil)
                    .allowsHitTesting(place == 0)
                    .accessibilityHidden(place > 0)
                if hasEffort {
                    EffortPanel(live: live, rest: rest, scale: scale)
                        .frame(width: screen.size.width, height: height)
                        .modifier(Fading(part: 1 - place, shift: height * 0.5, isStill: reduceMotion))
                        .allowsHitTesting(place == 1)
                        .accessibilityHidden(place < 1)
                    if place == 1 { back.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).transition(.opacity) }
                }
                if let spot {
                    LiveClock(start: rest.start, size: spot.size, scale: 1 + (small / spot.size - 1) * place, spoken: rest.isPaused ? "Rest time, paused" : "Rest time") {
                        isEnding(rest, at: $0) ? Theme.warningText : Theme.text
                    } text: { date, _ in restText(rest, at: date) }
                        // Laid out, not moved, so VoiceOver finds it where it is seen. It ends in the
                        // top left corner, where the heart rate was.
                        .fixedSize()
                        .padding(.top, spot.middle + (corner(screen).y - spot.middle) * place - spot.size * 0.46)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                        .offset(x: (corner(screen).x - screen.size.width / 2) * place)
                        .allowsHitTesting(false)
                }
            }
            .overlay(alignment: .topTrailing) {
                if hasEffort { PageDots(count: 2, place: place).padding(.top, 18).allowsHitTesting(false) }
            }
            .contentShape(.rect)
            .simultaneousGesture(drag(height), including: hasEffort ? .all : .subviews)
            .coordinateSpace(.named(ClockSpot.space))
        }
        // Read only while the page stands still, because it moves along with the scroll.
        .onPreferenceChange(ClockSpot.Key.self) { new in
            Task { @MainActor in if spot == nil || scroll.place == 0, let new { spot = new } }
        }
        .background {
            fill.opacity(1 - place)
            if hasEffort { EffortGlow(rpe: live.workout.log(rest.setId)?.rpe).opacity(place) }
        }
        .onChange(of: place > 0.5, initial: true) { model.showsEffort = place > 0.5 }
        .focusable(takesCrown)
        .focused($hasCrown)
        .focusEffectDisabled()
        .digitalCrownRotation($turn, from: -100_000, through: 100_000, by: 1, sensitivity: .low, isContinuous: false, isHapticFeedbackEnabled: rates)
        .digitalCrownAccessory(.hidden)
        .onChange(of: turn) { old, new in turned(from: old, to: new) }
        .onAppear {
            hasCrown = takesCrown
            if hasEffort, LaunchOptions.current.watchScreen == .rating { open() }
            #if DEBUG
            if LaunchOptions.current.watchScreen == .scrolling { scroll.move(to: 0.45) }
            #endif
        }
        .onChange(of: takesCrown) { hasCrown = takesCrown }
        .onChange(of: isTouching) { if !isTouching { endDrag(aim: nil) } }
        .onDisappear {
            wait?.cancel()
            model.showsEffort = false
        }
    }

    private var takesCrown: Bool { isShown && !model.isLocked && scale != .hidden }

    private var fill: some View {
        TimelineView(.periodic(from: rest.start, by: 1)) { context in
            RisingFill(
                part: rest.passed(at: context.date), color: isEnding(rest, at: context.date) ? Theme.warningText : Theme.infoText,
                floor: live.changesActivity(after: rest.setId) ? 0.38 : 0 // what comes next covers the lower half
            )
        }
    }

    /// The middle of the small clock: in line with the time of day, above the page.
    private func corner(_ screen: GeometryProxy) -> CGPoint {
        let frame = screen.frame(in: .global), isSmall = frame.width < 180
        return CGPoint(x: isSmall ? 30 : 42, y: (isSmall ? 17 : 29) - frame.minY)
    }

    /// Beside the face, under the clock.
    private var back: some View {
        Button { go(toEnd: false) } label: {
            Image(systemName: "chevron.up").font(.system(size: 13, weight: .bold)).foregroundStyle(Theme.text)
                .frame(width: 40, height: 44)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .handGestureShortcut(.primaryAction, isEnabled: isShown && scroll.isAtEnd)
        .accessibilityLabel("Back to the rest")
    }

    // MARK: The Crown

    private func turned(from old: Double, to new: Double) {
        if rates {
            let now = Int(new.rounded()), steps = now - clicked
            guard steps != 0, takesCrown, !model.ignoresTouches else { return }
            clicked = now
            // There is nothing below "not rated", so turning back scrolls back.
            if steps < 0, live.workout.log(rest.setId)?.rpe == nil { return go(toEnd: false) }
            live.turn(.effort, of: rest.setId, by: steps)
        } else if takesCrown, !model.ignoresTouches, dragStart == nil {
            var next = scroll
            next.turn(by: new - old)
            withAnimation(reduceMotion ? nil : .interactiveSpring(duration: 0.12)) { scroll = next }
            settleSoon()
        }
    }

    /// Once the Crown rests, the pages do too. Only after that may it rate, so the
    /// end of the same turn cannot.
    private func settleSoon() {
        wait?.cancel()
        wait = Task {
            try? await Task.sleep(for: .milliseconds(150))
            guard !Task.isCancelled else { return }
            withAnimation(glide) { scroll.settle() }
            await startRating()
        }
    }

    private func startRating() async {
        guard scroll.isAtEnd else { return }
        try? await Task.sleep(for: .milliseconds(300))
        guard !Task.isCancelled, scroll.isAtEnd else { return }
        clicked = Int(turn.rounded())
        rates = true
    }

    private func go(toEnd isEnd: Bool) {
        rates = false
        withAnimation(glide) { scroll.go(toEnd: isEnd) }
        wait?.cancel()
        wait = Task { await startRating() }
    }

    /// At once, for a screenshot.
    private func open() {
        scroll.go(toEnd: true)
        wait = Task { await startRating() }
    }

    private var glide: Animation { reduceMotion ? .easeInOut(duration: 0.2) : .smooth(duration: 0.35) }

    // MARK: A finger

    private func drag(_ height: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 6)
            .updating($isTouching) { _, touching, _ in touching = true }
            .onChanged { touch in
                let vertical = isVertical ?? (abs(touch.translation.height) > abs(touch.translation.width))
                if isVertical == nil { isVertical = vertical }
                guard isShown else { return }
                guard vertical else {
                    // watchOS gives a sideways swipe to this gesture too, and not to the pages.
                    if !hasTurned, abs(touch.translation.width) > 24 {
                        hasTurned = true
                        turnPage(touch.translation.width > 0 ? -1 : 1)
                    }
                    return
                }
                // The lock is for sleeves and water. It still lets the user go back.
                guard !model.isLocked || scroll.place > 0 else { return }
                if dragStart == nil {
                    wait?.cancel()
                    rates = false
                    dragStart = scroll.place
                }
                scroll.move(to: (dragStart ?? 0) - touch.translation.height / (height * 0.7))
            }
            .onEnded { touch in
                endDrag(aim: dragStart.map { $0 - touch.predictedEndTranslation.height / (height * 0.7) })
            }
    }

    /// Also when the system takes the swipe away, where onEnded is not called.
    private func endDrag(aim: Double?) {
        let wasScrolling = dragStart != nil
        (dragStart, isVertical, hasTurned) = (nil, nil, false)
        guard wasScrolling else { return }
        withAnimation(glide) { scroll.settle(aim: aim) }
        wait?.cancel()
        wait = Task { await startRating() }
    }
}

/// Moves away, blurs and fades as `part` goes from 0 to 1. With Reduce Motion it only fades.
private struct Fading: ViewModifier {
    let part: Double
    let shift: CGFloat
    let isStill: Bool

    func body(content: Content) -> some View {
        content
            .blur(radius: isStill ? 0 : part * 14)
            .opacity(1 - min(part * 1.5, 1))
            .offset(y: isStill ? 0 : shift * part)
    }
}

/// The rest between two sets.
private struct RestPage: View {
    @Environment(WatchModel.self) private var model
    @AppStorage("effortScale") private var scale = EffortScale.rpe
    let live: LiveModel
    let rest: RestTimer
    let isShown: Bool
    let onRate: () -> Void

    var body: some View {
        GeometryReader { page in
            let isSmall = page.size.width < 180 // 40 mm, where a second line would leave no room for the clock
            VStack(spacing: 0) {
                RestTitle(rest: rest).frame(height: isSmall ? 21 : 24)
                // The digits are 0.7 of their size, so at 40 mm they may nearly fill the room.
                // The clock takes what the text leaves, so a name on two lines makes it smaller and never touches it.
                GeometryReader { box in
                    ClockSpot(size: min(box.size.height / (isSmall ? 0.8 : 1.2), box.size.width / 2.4), height: box.size.height)
                }
                .frame(maxHeight: 92)
                Spacer(minLength: 6)
                VStack(spacing: 4) {
                    if let next { SlidingTitle(next, stillLines: isSmall ? 1 : 2).multilineTextAlignment(.center).font(.flexFootnote).foregroundStyle(Theme.text) }
                    if scale == .hidden, let range = model.heart?.sets[rest.setId] {
                        Text("Average \(range.average) bpm").font(.flexFootnote).foregroundStyle(Theme.textSecondary)
                    }
                    HStack(spacing: 8) {
                        if scale != .hidden {
                            RateHint(scale: scale, rpe: live.workout.log(rest.setId)?.rpe, isShort: true, onOpen: onRate).frame(maxWidth: .infinity)
                        }
                        MainButton(title: "Next", spoken: "Next set", isShown: isShown, fill: Theme.surfaceRaised, ink: Theme.text) { live.skipRest() }
                    }
                }
                .layoutPriority(1)
            }
            .padding(.horizontal, 8)
            .frame(width: page.size.width, height: page.size.height)
        }
    }

    /// "Next: 185 lb × 8" or "Next: Seated Cable Rows"
    private var next: String? {
        guard let id = live.workout.state.currentSetId, let exercise = live.workout.exercise(ofSet: id) else { return nil }
        guard exercise.id == live.workout.exercise(ofSet: rest.setId)?.id,
              let item = LiveSet.all(of: exercise, in: live).first(where: { $0.id == id })
        else { return "Next: \(exercise.name)" }
        return "Next: \([item.weight, item.amount].compactMap(\.self).joined(separator: " × "))"
    }
}
