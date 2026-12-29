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
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading, priority: 1) {
                    LiveCardText(card: card, isStale: isStale).padding(.leading, 4)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    LiveCardTimer(card: card, isStale: isStale, width: 84).font(.custom("InstrumentSerif-Regular", fixedSize: 32))
                }
                DynamicIslandExpandedRegion(.bottom) {
                    LiveCardButtons(card: card, isStale: isStale).padding(.top, 4)
                }
            } compactLeading: {
                Image(systemName: "dumbbell.fill").foregroundStyle(Theme.accentText).accessibilityLabel("FLEX workout")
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
