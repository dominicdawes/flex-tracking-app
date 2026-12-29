/// FLEX's own flame for streaks (S46), drawn in dots like the body.
public enum DotFlame {
    public struct Dot: Hashable, Sendable {
        /// The middle of the dot, in columns and rows.
        public let column: Int
        public let row: Int
        /// The brighter heart of the flame.
        public let isCore: Bool
    }

    private static let picture = [
        "........#.......",
        ".......##.......",
        ".......###......",
        "......####......",
        "......#####.....",
        ".....######.....",
        "....#######..#..",
        "....########.##.",
        "..#.###########.",
        ".##.############",
        ".###############",
        "########o#######",
        "#######ooo######",
        "######oooo######",
        "######ooooo#####",
        ".####oooooo####.",
        ".####oooooo####.",
        "..###oooooo###..",
        "...###oooo###...",
        ".....######.....",
    ]

    public static let columns = 16
    public static let rows = picture.count

    public static let dots: [Dot] = picture.enumerated().flatMap { row, line in
        line.enumerated().compactMap { column, mark in mark == "." ? nil : Dot(column: column, row: row, isCore: mark == "o") }
    }

    /// How much of the flame burns, from the bottom. A week that is done fills it.
    public static func lit(_ streak: Streak, on day: LocalDay) -> Double {
        switch streak.mood(on: day) {
        case .none: 0
        case .safe: 1
        case .danger: 0.3
        case .going: 0.55 + 0.35 * Double(streak.days.count) / Double(max(streak.planned, 1))
        }
    }
}
