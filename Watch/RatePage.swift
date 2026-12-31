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
            .foregroundStyle(rpe.map(Effort.faceColor) ?? Theme.text)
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

/// The lower page of a rest: how hard the last set was, as a face and a scale. Tap or slide
/// over the scale, or turn the Crown. The clock of the rest is above it.
struct EffortPanel: View {
    let live: LiveModel
    let rest: RestTimer
    let scale: EffortScale

    var body: some View {
        let rpe = live.workout.log(rest.setId)?.rpe
        GeometryReader { page in
            let isSmall = page.size.height < 175
            VStack(spacing: 0) {
                EffortFace(rpe: rpe, size: min(page.size.height * 0.43, 86))
                    .shadow(color: rpe.map { Effort.faceColor($0).opacity(0.5) } ?? .clear, radius: 14)
                Spacer(minLength: 4)
                VStack(spacing: isSmall ? 1 : 3) {
                    if let rpe {
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            Text(scale.short(rpe)).font(.custom("InstrumentSerif-Regular", fixedSize: isSmall ? 26 : 32))
                            Text(scale == .rir ? "RIR" : Effort.word(rpe)).font(isSmall ? .flexSubheadlineMedium : .flexHeadline)
                        }
                        .frame(height: isSmall ? 22 : 28)
                        Text(Effort.repsLeft(rpe)).font(.flexFootnote).opacity(0.75)
                    } else {
                        Text("How hard was it?").font(isSmall ? .flexSubheadlineMedium : .flexHeadline)
                        Text("Tap the scale or turn the dial").font(.flexFootnote).opacity(0.75)
                    }
                }
                .foregroundStyle(Theme.text)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .dynamicTypeSize(...DynamicTypeSize.xLarge)
                .accessibilityHidden(true) // the scale says it
                Spacer(minLength: isSmall ? 5 : 8)
                EffortBar(scale: scale, rpe: rpe) { set($0) }
                    .frame(height: isSmall ? 27 : 33)
                    .padding(.bottom, isSmall ? 3 : 6)
            }
            .padding(.horizontal, isSmall ? 6 : 10)
            .frame(width: page.size.width, height: page.size.height)
        }
    }

    private func set(_ choice: Double) {
        guard live.workout.log(rest.setId)?.rpe != choice else { return }
        WKInterfaceDevice.current().play(.click)
        live.rate(rest.setId, choice)
    }
}

/// The color of the effort, from the top of the screen down to black.
struct EffortGlow: View {
    let rpe: Double?

    var body: some View {
        let color = rpe.map(Effort.faceColor) ?? Theme.surfaceSelected
        LinearGradient(
            stops: [.init(color: color.opacity(0.75), location: 0), .init(color: color.opacity(0.3), location: 0.42), .init(color: .clear, location: 0.85)],
            startPoint: .top, endPoint: .bottom
        )
        .animation(.easeInOut(duration: 0.3), value: rpe)
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

/// The ten steps in one flat row, in groups that feel alike, with a dot for each.
private struct EffortBar: View {
    /// Round corners: at both ends of the row, and everywhere else.
    private static let (end, inner): (CGFloat, CGFloat) = (8, 5)
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let scale: EffortScale
    let rpe: Double?
    let onPick: (Double) -> Void

    var body: some View {
        let choices = Effort.choices, picked = rpe.map(Effort.step)
        GeometryReader { box in
            let gap: CGFloat = 3, cell = (box.size.width - gap * CGFloat(Effort.groups.count - 1)) / CGFloat(choices.count)
            HStack(spacing: gap) {
                ForEach(Array(Effort.groups.enumerated()), id: \.offset) { place, group in
                    HStack(spacing: 0) {
                        ForEach(group, id: \.self) { step in
                            Circle().fill(Theme.text.opacity(0.4)).frame(width: 4, height: 4).frame(width: cell, height: box.size.height)
                        }
                    }
                    .background(Theme.text.opacity(0.17), in: corners(isFirst: place == 0, isLast: place == Effort.groups.count - 1))
                }
            }
            .overlay(alignment: .leading) {
                if let picked {
                    let before = Effort.groups.firstIndex { $0.contains(picked) } ?? 0
                    corners(isFirst: picked == 0, isLast: picked == choices.count - 1).fill(Theme.text)
                        .frame(width: cell, height: box.size.height) // it touches the edges of its group
                        .offset(x: cell * CGFloat(picked) + gap * CGFloat(before))
                        .animation(reduceMotion ? nil : .snappy(duration: 0.2), value: picked)
                }
            }
            .contentShape(.rect)
            // Before the page's own swipe, so that sliding over the scale does not turn the page.
            .highPriorityGesture(DragGesture(minimumDistance: 0).onChanged { touch in
                let step = Int((touch.location.x / max(box.size.width, 1) * Double(choices.count)).rounded(.down))
                onPick(choices[min(max(step, 0), choices.count - 1)])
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

    private func corners(isFirst: Bool, isLast: Bool) -> UnevenRoundedRectangle {
        let first = isFirst ? Self.end : Self.inner, last = isLast ? Self.end : Self.inner
        return UnevenRoundedRectangle(topLeadingRadius: first, bottomLeadingRadius: first, bottomTrailingRadius: last, topTrailingRadius: last)
    }
}
