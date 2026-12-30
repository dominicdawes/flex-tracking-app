import Foundation

/// The large title of Dash: a hello or a nudge that fits the time of day.
public struct Greeting: Equatable, Sendable {
    /// In the normal font, then in italics: "Afternoon" and "pilates?"
    public let lead: String
    public let accent: String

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

    init(_ lead: String, _ accent: String) {
        self.lead = lead
        self.accent = accent
    }

    /// The first is the plain hello.
    public static func all(_ part: Part) -> [Greeting] {
        switch part {
        case .morning: [
            Greeting("Good", "morning"), Greeting("Rise and", "lift"), Greeting("Morning", "miles?"), Greeting("Sunrise", "squats?"),
            Greeting("Coffee, then", "cardio"), Greeting("Early", "gains"), Greeting("Fresh", "legs?"), Greeting("Morning", "mobility?"),
        ]
        case .afternoon: [
            Greeting("Good", "afternoon"), Greeting("Afternoon", "pilates?"), Greeting("Afternoon", "session?"), Greeting("Lunch break", "lift?"),
            Greeting("Midday", "miles?"), Greeting("Beat the", "slump"), Greeting("Chalk", "up"), Greeting("Quick", "sprints?"),
        ]
        case .evening: [
            Greeting("Good", "evening"), Greeting("Evening", "session?"), Greeting("After-work", "lift?"), Greeting("Sunset", "sprints?"),
            Greeting("One more", "rep"), Greeting("Golden hour", "gains"), Greeting("Shake off", "today"), Greeting("Evening", "stretch?"),
        ]
        case .night: [
            Greeting("Late night", "session?"), Greeting("Night owl", "lift?"), Greeting("Stretch, then", "sleep"), Greeting("Rest up,", "champ"),
            Greeting("Recovery", "mode"), Greeting("Moonlight", "mobility?"), Greeting("Muscles grow", "now"), Greeting("Sleep is", "training"),
        ]
        }
    }

    /// Once today's workout is done, nobody needs a nudge.
    public static let done = [
        Greeting("Good work", "today"), Greeting("Well-earned", "rest"), Greeting("Gains", "secured"), Greeting("Session", "complete"),
    ]

    /// Another one than last time. Every second one is the plain hello.
    public static func pick(hour: Int, isDone: Bool = false, not last: Greeting? = nil, using random: inout some RandomNumberGenerator) -> Greeting {
        let part = Part(hour: hour), hello = all(part)[0]
        if part != .night, isDone { return done.filter { $0 != last }.randomElement(using: &random) ?? hello }
        if last != hello, Bool.random(using: &random) { return hello }
        return all(part).filter { $0 != last }.randomElement(using: &random) ?? hello
    }
}
