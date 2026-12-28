/// The iPhone tabs, in the order they appear in the tab bar.
/// Raw values double as `FLEXScreen` names in scripts/screenshots.sh.
public enum AppTab: String, CaseIterable, Hashable, Sendable {
    case dash, workouts, start, logs, music
}
