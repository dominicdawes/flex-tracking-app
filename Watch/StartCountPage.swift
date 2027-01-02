import FlexCore
import SwiftUI

/// "Ready", 3, 2, 1 in a lime ring, right after a workout starts. A tap anywhere skips it.
struct StartCountPage: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let count: StartCount
    let name: String
    let onCancel: () -> Void
    let onSkip: () -> Void
    /// Held still at "2" for a screenshot.
    private let still = LaunchOptions.current.watchScreen == .starting

    var body: some View {
        NavigationStack {
            Button(action: onSkip) { content.contentShape(.rect) }
                .buttonStyle(.plain)
                .accessibilityLabel("Start now")
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel the workout", systemImage: "xmark", action: onCancel)
                            .labelStyle(.iconOnly)
                            .foregroundStyle(Theme.text)
                            .tint(Theme.surfaceRaised)
                    }
                }
        }
    }

    private func now(_ date: Date) -> Date { still ? count.start + 2.4 : date }

    private var content: some View {
        GeometryReader { page in
            let ring = min(page.size.height - 28, page.size.width * 0.8)
            VStack(spacing: 0) {
                Spacer(minLength: 0)
                ZStack {
                    // Full during "Ready", then it empties without steps.
                    SteadyRise(start: count.start, seconds: StartCount.numbers, isPaused: still, left: { count.end.timeIntervalSince(now($0)) }) { part in
                        ZStack {
                            Circle().stroke(Theme.accent.opacity(0.22), lineWidth: 9)
                            Circle().trim(from: 0, to: 1 - part)
                                .stroke(Theme.accent, style: StrokeStyle(lineWidth: 9, lineCap: .round))
                                .rotationEffect(.degrees(-90))
                        }
                    }
                    .accessibilityHidden(true)
                    TimelineView(.periodic(from: count.start, by: 1)) { context in
                        // A little slack, so that no number is shown twice.
                        let text = (count.step(at: now(context.date) + 0.05) ?? .number(1)).text
                        Text(text)
                            .font(.custom("InstrumentSerif-Regular", fixedSize: text.count > 1 ? ring * 0.3 : ring * 0.66))
                            .foregroundStyle(Theme.text)
                            .contentTransition(reduceMotion ? .identity : .numericText(countsDown: true))
                            .animation(reduceMotion ? nil : .snappy(duration: 0.25), value: text)
                            .accessibilityLabel("Starts in")
                            .accessibilityValue(text)
                    }
                }
                .padding(4.5)
                .frame(width: ring, height: ring)
                Spacer(minLength: 4)
                Text(name).font(.flexSubheadlineMedium).foregroundStyle(Theme.text).lineLimit(1).minimumScaleFactor(0.7)
                    .frame(height: 22)
            }
            .padding(.horizontal, 8)
            .frame(width: page.size.width, height: page.size.height)
        }
        .ignoresSafeArea(edges: .bottom)
        .padding(.bottom, 6)
    }
}
