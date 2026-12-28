import Foundation

/// Debug launch arguments used to open one screen for a screenshot:
/// `-FLEXDemo YES -FLEXScreen logs`.
public struct LaunchOptions: Equatable, Sendable {
    /// Load fixed sample data into a temporary database.
    public var usesDemoData = false
    /// The screen to open, or nil for the normal first screen.
    public var screen: String?

    public init() {}

    public init(arguments: [String]) {
        usesDemoData = Self.value(after: "-FLEXDemo", in: arguments)?.uppercased() == "YES"
        screen = Self.value(after: "-FLEXScreen", in: arguments)
    }

    /// The tab to open first. An unknown name falls back to Dash.
    public var initialTab: AppTab {
        if detail != nil { return .workouts }
        return screen.flatMap(AppTab.init(rawValue:)) ?? .dash
    }

    /// The screen to open on top of the first tab, if any.
    public var detail: DetailScreen? {
        screen.flatMap(DetailScreen.init(rawValue:))
    }

    private static func value(after flag: String, in arguments: [String]) -> String? {
        guard let index = arguments.firstIndex(of: flag),
              arguments.indices.contains(index + 1),
              !arguments[index + 1].hasPrefix("-")
        else { return nil }
        return arguments[index + 1]
    }
}

/// Screens inside a tab that screenshots can open directly.
/// Raw values are `FLEXScreen` names in scripts/screenshots.sh.
public enum DetailScreen: String, CaseIterable, Sendable {
    case library, exercise, profile, targets
    case newExercise = "new-exercise"
    case workout
    case workoutOrder = "workout-order"
    case blockTypes = "block-types"
}
