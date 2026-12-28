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
        screen.flatMap(AppTab.init(rawValue:)) ?? .dash
    }

    private static func value(after flag: String, in arguments: [String]) -> String? {
        guard let index = arguments.firstIndex(of: flag),
              arguments.indices.contains(index + 1),
              !arguments[index + 1].hasPrefix("-")
        else { return nil }
        return arguments[index + 1]
    }
}
