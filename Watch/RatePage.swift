import FlexCore
import SwiftUI
import WatchKit

/// Says that there is a second screen below the rest, for the effort of the last
/// set. A turn of the Crown, a swipe up or a tap opens it.
struct RateHint: View {
    @Environment(WatchModel.self) private var model
    let scale: EffortScale
    let rpe: Double?
    /// Only "Rate", where the line has more to say.
    var isShort = false
    let onOpen: () -> Void

    var body: some View {
        Button(action: onOpen) {
            HStack(spacing: 4) {
                Text(rpe.map(scale.text) ?? (isShort ? "Rate" : model.isLocked ? "Tap to rate" : "Turn dial to rate"))
                Image(systemName: "chevron.down").font(.system(size: 11, weight: .bold))
            }
            .font(.flexSubheadlineMedium)
            .foregroundStyle(rpe.map(Effort.color) ?? Theme.text)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .frame(minHeight: 26)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Rate effort")
        .accessibilityValue(rpe.map(scale.text) ?? "Not rated")
    }
}

/// The second screen of a rest: how hard the last set was. Tap or slide over the
/// bars, or turn the Crown. The rest runs on at the top.
struct RatePage: View {
    @Environment(WatchModel.self) private var model
    let live: LiveModel
    let rest: RestTimer
    let scale: EffortScale
    let isShown: Bool
    let onClose: () -> Void
    @State private var opened = Date.now

    var body: some View {
        let rpe = live.workout.log(rest.setId)?.rpe, color = rpe.map(Effort.color) ?? Theme.textSecondary
        GeometryReader { page in
            let isSmall = page.size.height < 175
            VStack(spacing: 0) {
                Button(action: onClose) {
                    HStack(spacing: 6) {
                        Image(systemName: "chevron.up").font(.system(size: 13, weight: .bold)).accessibilityHidden(true)
                        LiveClock(start: rest.start, size: 24, spoken: "Rest time") { date in
                            rest.remaining(at: date).map { $0 <= 3 } ?? false ? Theme.warningText : Theme.infoText
                        } text: { date, _ in
                            rest.remaining(at: date).map(countdown) ?? clockText(Int(rest.elapsed(at: date) + 0.05))
                        }
                    }
                    .foregroundStyle(Theme.infoText)
                    .frame(maxWidth: .infinity, minHeight: 32)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .handGestureShortcut(.primaryAction, isEnabled: isShown)
                .accessibilityLabel("Back to the rest")
                Spacer(minLength: 0)
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(rpe.map(scale.short) ?? "–").font(.custom("InstrumentSerif-Regular", fixedSize: isSmall ? 46 : 60)).foregroundStyle(color)
                    Text(scale == .rir ? "RIR" : "RPE").font(.flexSubheadlineMedium).foregroundStyle(Theme.textSecondary)
                }
                .frame(height: isSmall ? 40 : 54)
                .accessibilityHidden(true) // the bars say it
                Text(rpe.map(Effort.sentence) ?? "Tap a bar or turn the dial")
                    .font(.flexFootnote).foregroundStyle(Theme.text).lineLimit(1).minimumScaleFactor(0.7)
                Spacer(minLength: 4)
                EffortBars(scale: scale, rpe: rpe) { set($0) }
                    .frame(height: page.size.height * 0.36)
                    .padding(.bottom, 4)
            }
            .padding(.horizontal, 8)
            .frame(width: page.size.width, height: page.size.height)
            .contentShape(.rect)
        }
        .crownSteps(isOn: isShown && !model.isLocked, isFast: false, swipes: false) { steps in
            // The turn that opened this screen must not also rate the set.
            if opened.timeIntervalSinceNow < -0.6 { live.turn(.effort, of: rest.setId, by: steps) }
        }
        .swipeSteps(isOn: isShown, isFast: false) { if $0 < 0 { onClose() } }
    }

    private func set(_ choice: Double) {
        guard live.workout.log(rest.setId)?.rpe != choice else { return }
        WKInterfaceDevice.current().play(.click)
        live.rate(rest.setId, choice)
    }
}

/// Eight slanted bars, taller as it gets harder.
private struct EffortBars: View {
    let scale: EffortScale
    let rpe: Double?
    let onPick: (Double) -> Void

    var body: some View {
        let choices = Effort.choices
        GeometryReader { box in
            HStack(alignment: .bottom, spacing: 3) {
                ForEach(Array(choices.enumerated()), id: \.element) { index, choice in
                    let isLit = rpe.map { choice <= $0 } ?? false
                    SlantedBar()
                        .fill(isLit ? Effort.color(rpe ?? choice) : Theme.surfaceSelected)
                        .frame(height: box.size.height * (0.4 + 0.6 * Double(index) / Double(choices.count - 1)))
                }
            }
            .frame(width: box.size.width, height: box.size.height, alignment: .bottom)
            .contentShape(.rect)
            // Before the page's own swipe, so that sliding over the bars does not turn the page.
            .highPriorityGesture(DragGesture(minimumDistance: 0).onChanged { touch in
                let index = Int(touch.location.x / box.size.width * Double(choices.count))
                onPick(choices[min(max(index, 0), choices.count - 1)])
            })
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Effort")
        .accessibilityValue(rpe.map { "\(scale.text($0)), \(Effort.sentence($0))" } ?? "Not rated")
        .accessibilityAdjustableAction { direction in
            let place = rpe.flatMap { now in choices.lastIndex { $0 <= now } }
            switch direction {
            case .increment: onPick(choices[min((place ?? -1) + 1, choices.count - 1)])
            case .decrement: onPick(choices[max((place ?? 1) - 1, 0)])
            @unknown default: break
            }
        }
    }
}

private struct SlantedBar: Shape {
    func path(in box: CGRect) -> Path {
        let lean = min(box.width * 0.35, box.height)
        return Path { path in
            path.move(to: CGPoint(x: box.minX, y: box.minY + lean))
            path.addLine(to: CGPoint(x: box.maxX, y: box.minY))
            path.addLine(to: CGPoint(x: box.maxX, y: box.maxY))
            path.addLine(to: CGPoint(x: box.minX, y: box.maxY))
            path.closeSubpath()
        }
    }
}
