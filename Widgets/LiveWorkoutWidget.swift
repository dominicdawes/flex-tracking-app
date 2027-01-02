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
                    Group {
                        if let rest = rest(card, isStale) {
                            VStack(alignment: .leading, spacing: 4) {
                                RestName(card: card)
                                RestClock(timer: rest, size: 44)
                            }
                        } else if card.canLog, let next = card.next {
                            VStack(alignment: .leading, spacing: 2) {
                                SetPlace(next: next)
                                SetName(next: next)
                            }
                        } else {
                            LiveCardText(card: card, isStale: isStale, showsWorkout: true)
                        }
                    }
                    .padding(.leading, inset)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Group {
                        if let rest = rest(card, isStale) {
                            VStack(alignment: .trailing, spacing: 4) {
                                RestLogged(card: card)
                                RestSteps(card: card, timer: rest)
                            }
                        } else if card.canLog, let next = card.next {
                            VStack(alignment: .trailing, spacing: 0) {
                                SetClock(card: card, isStale: isStale)
                                if card.canSkipExercise { NextExerciseButton(setId: next.id, height: 22) }
                            }
                        } else {
                            LiveCardTimer(card: card, isStale: isStale).font(.custom("InstrumentSerif-Regular", fixedSize: 38))
                        }
                    }
                    .padding(.trailing, inset)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    Group {
                        if let rest = rest(card, isStale) {
                            RestBottom(card: card, timer: rest)
                        } else if card.canLog, let next = card.next {
                            SetControls(next: next, isIsland: true)
                        } else {
                            LiveCardProgress(card: card)
                        }
                    }
                    .padding(.horizontal, inset)
                    .dynamicTypeSize(...DynamicTypeSize.large)
                }
            } compactLeading: {
                if rest(card, isStale) != nil {
                    Image(systemName: "stopwatch").fontWeight(.medium).foregroundStyle(Theme.infoText).accessibilityLabel("Rest")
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

    private func rest(_ card: LiveCard, _ isStale: Bool) -> LiveCard.Clock? { card.rests(isStale: isStale) ? card.timer : nil }

    /// The timer under way, or the whole workout's clock.
    @ViewBuilder
    private func small(_ card: LiveCard, _ isStale: Bool, width: CGFloat) -> some View {
        if let rest = rest(card, isStale) {
            CardClock(clock: rest, width: width).font(.flexCaption.weight(.medium)).foregroundStyle(Theme.text).accessibilityLabel("Rest")
        } else if card.timer != nil {
            LiveCardTimer(card: card, isStale: isStale, width: width).font(.flexCaption)
        } else {
            CardClock(clock: card.workout, width: width).font(.flexCaption).foregroundStyle(Theme.text).accessibilityLabel("Workout time")
        }
    }
}
