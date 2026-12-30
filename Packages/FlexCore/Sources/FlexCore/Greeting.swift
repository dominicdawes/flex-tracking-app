import Foundation

/// The large title of Dash: a hello or a nudge that fits the time of day.
public struct Greeting: Equatable, Sendable {
    /// In the normal font, then in italics: "Afternoon" and "pilates?"
    public let lead: String
    public let accent: String
    /// Two halves of one word, as in "Lift" and "maxxing".
    public let isOneWord: Bool
    /// Who it suits. Nil suits everyone.
    public let theme: Theme?

    public var text: String { lead + (isOneWord ? "" : " ") + accent }

    public enum Theme: CaseIterable, Sendable {
        case lifting, pilates, hybrid, recovery, cardio

        /// The answers to "What are you training for?" that ask for it.
        var goals: Set<Goal> {
            switch self {
            case .lifting: [.buildMuscle, .getStronger]
            case .pilates: [.pilates]
            case .hybrid: [.hybrid]
            case .recovery: [.recovery]
            case .cardio: [.conditioning, .sport, .hybrid]
            }
        }
    }

    public enum Part: CaseIterable, Sendable {
        case morning, afternoon, evening, night

        public init(hour: Int) {
            switch hour {
            case 5..<12: self = .morning
            case 12..<17: self = .afternoon
            case 17..<21: self = .evening
            default: self = .night
            }
        }
    }

    init(_ lead: String, _ accent: String, _ theme: Theme? = nil, isOneWord: Bool = false) {
        (self.lead, self.accent, self.theme, self.isOneWord) = (lead, accent, theme, isOneWord)
    }

    /// For any time of the day.
    public static let maxxing = [
        Greeting("Lift", "maxxing", .lifting, isOneWord: true), Greeting("Pilates", "maxxing", .pilates, isOneWord: true),
        Greeting("Hybrid", "maxxing", .hybrid, isOneWord: true), Greeting("Recovery", "maxxing", .recovery, isOneWord: true),
    ]

    /// The first is the plain hello.
    public static func all(_ part: Part) -> [Greeting] { timed(part) + maxxing }

    private static func timed(_ part: Part) -> [Greeting] {
        switch part {
        case .morning: [
            Greeting("Good", "morning"), Greeting("Rise and", "lift", .lifting), Greeting("Morning", "miles?", .cardio), Greeting("Sunrise", "squats?", .lifting),
            Greeting("Coffee, then", "cardio", .cardio), Greeting("Early", "gains"), Greeting("Fresh", "legs?", .lifting), Greeting("Morning", "mobility?", .recovery),
        ]
        case .afternoon: [
            Greeting("Good", "afternoon"), Greeting("Afternoon", "pilates?", .pilates), Greeting("Afternoon", "session?"), Greeting("Lunch break", "lift?", .lifting),
            Greeting("Midday", "miles?", .cardio), Greeting("Beat the", "slump"), Greeting("Chalk", "up", .lifting), Greeting("Quick", "sprints?", .cardio),
        ]
        case .evening: [
            Greeting("Good", "evening"), Greeting("Evening", "session?"), Greeting("After-work", "lift?", .lifting), Greeting("Sunset", "sprints?", .cardio),
            Greeting("One more", "rep"), Greeting("Golden hour", "gains"), Greeting("Shake off", "today"), Greeting("Evening", "stretch?", .recovery),
        ]
        case .night: [
            Greeting("Late night", "session?"), Greeting("Night owl", "lift?", .lifting), Greeting("Stretch, then", "sleep", .recovery), Greeting("Rest up,", "champ"),
            Greeting("Recovery", "mode", .recovery), Greeting("Moonlight", "mobility?", .recovery), Greeting("Muscles grow", "now"), Greeting("Sleep is", "training"),
        ]
        }
    }

    /// Once today's workout is done, nobody needs a nudge.
    public static let done = [
        Greeting("Good work", "today"), Greeting("Well-earned", "rest"), Greeting("Gains", "secured"), Greeting("Session", "complete"),
    ]

    /// How often it comes up beside the others. A goal the user picked counts most, and
    /// sex adds a little. Nothing goes below 1, so everyone can see every greeting.
    func weight(for profile: Profile) -> Double {
        guard let theme else { return 1 }
        let isPicked = !theme.goals.isDisjoint(with: profile.goals)
        let lean = switch (theme, profile.sex) {
        case (.pilates, .female): 2.0
        case (.lifting, .male): 1.5
        default: 1.0
        }
        return (isPicked ? 4 : 1) * lean
    }

    /// Another one than last time. Every second one is the plain hello.
    public static func pick(
        hour: Int, for profile: Profile = Profile(), isDone: Bool = false, not last: Greeting? = nil, using random: inout some RandomNumberGenerator
    ) -> Greeting {
        let part = Part(hour: hour), hello = all(part)[0]
        if part != .night, isDone { return done.filter { $0 != last }.randomElement(using: &random) ?? hello }
        if last != hello, Bool.random(using: &random) { return hello }
        let choices = all(part).filter { $0 != last }, weights = choices.map { $0.weight(for: profile) }
        var spot = Double.random(in: 0..<weights.reduce(0, +), using: &random)
        for (choice, weight) in zip(choices, weights) {
            if spot < weight { return choice }
            spot -= weight
        }
        return hello
    }
}
