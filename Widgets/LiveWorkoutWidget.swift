import ActivityKit
import FlexCore
import SwiftUI
import WidgetKit

/// The running workout on the Lock Screen and in the Dynamic Island (S5).
struct LiveWorkoutWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: WorkoutActivity.self) { context in
            LiveCardView(card: context.state, isStale: context.isStale)
                .activityBackgroundTint(Theme.background)
                .activitySystemActionForegroundColor(Theme.text)
        } dynamicIsland: { context in
            let card = context.state, isStale = context.isStale
            let inset: CGFloat = 10 // clear of the round corners, which cut into the first letter and the lowest buttons
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading, priority: 1) {
                    LiveCardText(card: card, isStale: isStale, top: .island).padding(.leading, inset)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    LiveCardSide(card: card, isStale: isStale).padding(.trailing, inset)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    LiveCardControls(card: card, isStale: isStale)
                        .padding(.horizontal, inset)
                        .padding(.bottom, card.turns(isStale: isStale) ? 0 : 4) // the ruler needs all 160 points
                        .dynamicTypeSize(...DynamicTypeSize.large)
                }
            } compactLeading: {
                if card.rests(isStale: isStale), let timer = card.timer, let end = timer.end, timer.pausedAt == nil {
                    ProgressView(timerInterval: timer.start...max(timer.start, end), countsDown: true) { EmptyView() } currentValueLabel: {
                        Image(systemName: "timer").font(.system(size: 9, weight: .semibold)).foregroundStyle(Theme.infoText)
                    }
                    .progressViewStyle(.circular)
                    .tint(Theme.infoText)
                    .frame(width: 24, height: 24)
                    .accessibilityLabel("Rest")
                } else {
                    FlexLogo(size: 20).accessibilityHidden(false).accessibilityLabel("FLEX workout")
                }
            } compactTrailing: {
                small(card, isStale, width: 44)
            } minimal: {
                small(card, isStale, width: 32)
            }
            .keylineTint(Theme.accent)
        }
    }

    /// The timer under way, or the whole workout's clock.
    @ViewBuilder
    private func small(_ card: LiveCard, _ isStale: Bool, width: CGFloat) -> some View {
        if card.timer != nil {
            LiveCardTimer(card: card, isStale: isStale, width: width).font(.flexCaption)
        } else {
            CardClock(clock: card.workout, width: width).font(.flexCaption).foregroundStyle(Theme.text).accessibilityLabel("Workout time")
        }
    }
}
