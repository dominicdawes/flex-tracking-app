import FlexCore
import SwiftUI

/// What was just recorded. It shows for a moment, so nobody has to wonder whether a tap counted.
struct Recorded: Equatable, Identifiable {
    /// Long enough to read, short enough not to wait for.
    /// Tests look about once a second, so it stays longer for them.
    static let time = Duration.milliseconds(LaunchOptions.current.usesDemoData ? 2400 : 1200)

    let id = UUID()
    /// "Set 1 recorded"
    let title: String
    let exercise: String
    /// "35 lb × 10 reps"
    let detail: String
}

/// Goes on to the next set, page or exercise: the old one leaves to the left and
/// fades, the new one comes from the right. With Reduce Motion they only fade.
enum SetTurn {
    static let seconds = 0.45

    static func animation(_ reduceMotion: Bool) -> Animation { reduceMotion ? .easeInOut(duration: seconds) : .smooth(duration: seconds) }

    static func transition(_ reduceMotion: Bool) -> AnyTransition {
        reduceMotion ? .opacity : .asymmetric(
            insertion: .move(edge: .trailing).combined(with: .opacity), removal: .move(edge: .leading).combined(with: .opacity)
        )
    }
}
