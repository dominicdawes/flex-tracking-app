import Foundation

/// One word of gym language, explained (S68).
public struct GymTerm: Hashable, Identifiable, Sendable {
    public enum Group: String, CaseIterable, Sendable {
        case foundational, combinations, intensity, volume, tempo, intervals, effort, planning

        public var title: String { rawValue.capitalized }

        public var about: String {
            switch self {
            case .foundational: "The sets that most workouts are made of."
            case .combinations: "How sets and exercises follow each other."
            case .intensity: "Ways to make a set harder without a heavier weight."
            case .volume: "How much work you do."
            case .tempo: "How long each part of a rep takes, in seconds."
            case .intervals: "Work and rest by the clock."
            case .effort: "How hard a set feels, and how close it is to your limit."
            case .planning: "How weeks fit together."
            }
        }
    }

    public struct Point: Hashable, Sendable {
        /// An SF Symbol.
        public let symbol: String
        public let title: String
        public let text: String
    }

    public let id: String
    /// At most five letters, for the tile.
    public let short: String
    public let name: String
    public let group: Group
    public let summary: String
    public let details: String
    public let points: [Point]

    public static func terms(in group: Group) -> [GymTerm] { all.filter { $0.group == group } }
    /// A block of a workout is always in here.
    public static func term(for block: BlockType) -> GymTerm? { all.first { $0.id == block.rawValue } }
}

extension GymTerm {
    private static func term(
        _ id: String, _ short: String, _ name: String, _ group: Group, _ summary: String, _ details: String, _ points: (String, String, String)...
    ) -> GymTerm {
        GymTerm(id: id, short: short, name: name, group: group, summary: summary, details: details, points: points.map { Point(symbol: $0.0, title: $0.1, text: $0.2) })
    }

    public static let all: [GymTerm] = [
        // Foundational
        term("warmUp", "WRM", "Warm-up set", .foundational, "Light sets before the real work",
             "One or more easy sets of the same exercise. Each one is a little heavier, until you are close to your working weight.",
             ("thermometer.medium", "Easy on purpose", "Stop long before you get tired"), ("arrow.up.right", "Go up in steps", "Fewer reps as the weight rises")),
        term("working", "WRK", "Working set", .foundational, "The sets that count",
             "A set at the weight and reps you planned. These sets make you stronger, and your records and volume come from them.",
             ("target", "Hit the planned reps", "With the same form on every one"), ("timer", "Rest in between", "Long enough to do the next set well")),
        term("backOff", "BO", "Back-off set", .foundational, "Lighter sets after your heaviest one",
             "After the top set, take some weight off, often 10 to 20 percent, and do more reps. You get extra work in without another set at your limit.",
             ("arrow.down.right", "Less weight", "So your form stays clean"), ("plus", "More reps", "Good practice while you are tired")),
        term("peak", "PK", "Peak set", .foundational, "The heaviest set of the day",
             "Also called a top set. You build up to it, give it your best, and everything after it is lighter.",
             ("mountain.2.fill", "One is enough", "All other sets lead up to it or come down from it"), ("person.2.fill", "Stay safe", "Use safety bars or a spotter when it is heavy")),

        // Combinations
        term("straight", "STR", "Straight sets", .combinations, "All sets of one exercise, then the next",
             "You finish every set of an exercise, with a rest after each one, before you move on. It is the simplest way to train, and the best one for heavy lifts.",
             ("timer", "Rest after every set", "Your strength comes back each time"), ("chart.line.uptrend.xyaxis", "Easy to follow", "The same exercise makes progress easy to see"),
             ("arrow.left.arrow.right", "Or a superset?", "Straight sets for strength, supersets to save time")),
        term("superset", "SS", "Superset", .combinations, "Two exercises back to back, then rest",
             "Do a set of the first exercise, go straight to the second, and rest after both. That is one round.",
             ("clock.arrow.circlepath", "Saves time", "One muscle rests while the other works"), ("arrow.left.arrow.right", "Pair opposites", "Such as a push and a pull, so that neither gets in the way"),
             ("scalemass", "Expect less weight", "On heavy lifts, straight sets work better")),
        term("triSet", "TRI", "Tri-set", .combinations, "Three exercises back to back, then rest",
             "Like a superset, with a third exercise. Often all three are for the same muscle, or for three different ones to save time.",
             ("3.circle.fill", "Three, then rest", "One rest for the whole round")),
        term("giantSet", "GNT", "Giant set", .combinations, "Four or more exercises, then rest",
             "A long chain of exercises without a rest between them. It gets a lot of work done in little time, and your heart rate goes up too.",
             ("dumbbell", "Go lighter", "You get tired long before the last exercise"), ("mappin.and.ellipse", "Keep it close", "Pick exercises that are near each other")),
        term("pyramid", "PYR", "Pyramid", .combinations, "The weight goes up as the reps go down",
             "Each set is heavier and shorter than the one before, such as 12, 10, 8 and 6 reps. A reverse pyramid starts with the heaviest set.",
             ("triangle.fill", "A built-in warm-up", "The first sets prepare you for the last")),
        term("circuit", "CIR", "Circuit", .combinations, "A round of exercises, repeated",
             "You go from station to station with little rest, then start again from the first one. Good for fitness, and for a full-body workout in a short time.",
             ("repeat", "Count rounds", "Not sets of each exercise")),
        term("fct", "FCT", "French contrast", .combinations, "Heavy and fast lifts in turn",
             "Four exercises in a row for the same movement: a heavy lift, a jump, a lighter fast lift, and a jump with help. Then a long rest. It trains power.",
             ("hare.fill", "Every rep fast", "Stop when you slow down"), ("timer", "Rest for minutes", "Power needs fresh legs")),

        // Intensity
        term("drop", "DRP", "Drop set", .intensity, "Take weight off and keep going",
             "When you cannot do another good rep, lower the weight by about a fifth and go on right away. You can do that once or twice.",
             ("arrow.down", "Drop, don't rest", "Only as long as it takes to change the weight"), ("gearshape.fill", "Easy on machines", "One move of the pin is enough"),
             ("1.circle.fill", "Last set only", "It tires you more than it looks")),
        term("restPause", "RPS", "Rest-pause set", .intensity, "A few breaths, then a few more reps",
             "Do a set until you are nearly done, rest for 10 to 20 seconds, and do a few more reps with the same weight. Repeat once or twice.",
             ("equal", "The same weight", "Only the reps get fewer"), ("lungs.fill", "A very short rest", "Count your breaths")),
        term("cluster", "CS", "Cluster set", .intensity, "One heavy set in small parts",
             "Split a heavy set into groups of one to three reps, with 10 to 30 seconds between them. You lift a heavy weight more often than you could in one go.",
             ("scalemass.fill", "Stay heavy", "The weight does not change"), ("timer", "Pause inside the set", "Put the weight down each time"), ("sparkles", "Clean reps", "Every one looks like the first")),
        term("vma", "VMA", "Variable muscle action", .intensity, "End the set with a hold",
             "Do your reps, then hold the weight still at the hardest point for as long as you can. The muscle lifts, lowers and holds in one set.",
             ("hand.raised.fill", "Find the hard point", "Often halfway, where the weight feels heaviest")),
        term("midRange", "MID", "Mid-range hold, then reps", .intensity, "Hold halfway, then lift",
             "Also called mid-range iso dynamic. Hold the weight in the middle of the movement for some seconds, and go straight into full reps.",
             ("pause.fill", "Hold first", "Without moving or bouncing"), ("arrow.up.arrow.down", "Then move", "Full reps with the same weight")),
        term("preFatigue", "PFI", "Pre-fatigue hold, then max reps", .intensity, "Hold until you can't, then all the reps you have",
             "Also called a pre-fatigue yielding iso. Hold a weight until it starts to sink, then do as many good reps as you can.",
             ("dumbbell", "Use a light weight", "The hold makes it feel much heavier"), ("figure.strengthtraining.functional", "Pick a safe exercise", "A machine or cable, not a heavy barbell")),

        // Volume
        term("density", "DNS", "Density set", .volume, "A total of reps, with short rests",
             "Pick a medium weight and a total, such as 50 reps. Do as many as you can, rest briefly, and go on in small sets until you get there.",
             ("timer", "Keep rests short", "Next time, try to finish sooner"), ("checkmark.seal.fill", "Good reps only", "Stop a small set before your form goes")),
        term("volume", "VOL", "Training volume", .volume, "Sets, reps and weight together",
             "The amount of work in a workout or a week. FLEX counts sets for each muscle, and the total weight you lifted.",
             ("calendar", "Look at the week", "One workout says little"), ("stairs", "Add slowly", "A big jump makes you sore, not stronger")),
        term("frequency", "FRQ", "Frequency", .volume, "How often you train a muscle",
             "The number of times a week a muscle gets work. Two shorter times are often easier to do well than one very long one.",
             ("2.circle.fill", "Twice is a good start", "Then see how you recover")),

        // Tempo
        term("eccentric", "ECC", "Eccentric", .tempo, "The way down",
             "The part where the muscle gets longer under load, such as lowering the bar to your chest. You are strongest here, so control it.",
             ("arrow.down", "Don't let it drop", "Slow lowering makes a light weight work")),
        term("concentric", "CON", "Concentric", .tempo, "The way up",
             "The part where the muscle gets shorter, such as pressing the bar away. In a tempo, X means as fast as you can.",
             ("arrow.up", "Push with intent", "Even when a heavy bar moves slowly")),
        term("isometric", "ISO", "Isometric", .tempo, "A hold without moving",
             "The muscle works, but nothing moves. A plank and a wall sit are isometric, and so is a pause in a rep.",
             ("pause.fill", "Keep breathing", "It is easy to forget in a hold")),
        term("tut", "TUT", "Time under tension", .tempo, "How long a set lasts",
             "The seconds your muscle works in one set. Ten reps of 4 seconds are 40 seconds. A slower tempo makes the set longer with less weight.",
             ("stopwatch.fill", "Not a goal by itself", "Hard sets matter more than long ones")),

        // Intervals
        term("hiit", "HIIT", "High-intensity intervals", .intervals, "Hard work and short rests",
             "You work hard for 20 seconds to a few minutes, recover, and repeat. It trains your heart and lungs in little time.",
             ("flame.fill", "Really hard", "You could not keep it up for long"), ("calendar", "Not every day", "It needs recovery, like heavy lifting")),
        term("tabata", "TAB", "Tabata", .intervals, "20 seconds on, 10 off, 8 times",
             "Four minutes in all. It is named after Izumi Tabata, the scientist who studied it.",
             ("bolt.fill", "All out", "The short rest is not meant to be enough")),
        term("tempoSprint", "TMP", "Tempo sprints", .intervals, "Short sprints with longer rests",
             "Runs at a fast but controlled speed, with enough rest to run the next one just as well.",
             ("speedometer", "Not your top speed", "About three quarters of it")),
        term("emom", "EMOM", "Every minute on the minute", .intervals, "A new round every minute",
             "Start your reps when the minute starts. What is left of the minute is your rest, so a faster round gives a longer rest.",
             ("clock.fill", "Leave some rest", "If you need the whole minute, do fewer reps")),
        term("amrap", "AMRAP", "As many as possible", .intervals, "As many rounds or reps as you can",
             "AMRAP. In a block, you repeat the round until the time is up. In a single set, it means as many good reps as you can.",
             ("tortoise.fill", "Start calmly", "An even pace beats a fast start")),
        term("hyrox", "HYX", "Hyrox", .intervals, "A run, then a station, repeated",
             "An indoor race: eight runs of 1 kilometer, each followed by a station such as the sled push, rowing or wall balls.",
             ("figure.run", "Running is half of it", "Train on tired legs")),

        // Effort
        term("rpe", "RPE", "Rate of perceived exertion", .effort, "How hard it felt, from 1 to 10",
             "A 10 is everything you had. An 8 means you could have done about two more reps. FLEX asks for it after a set.",
             ("8.circle.fill", "Most sets at 7 to 9", "Hard enough to get stronger"), ("heart.fill", "It follows your day", "The same weight can be a 7 today and a 9 tomorrow")),
        term("rir", "RIR", "Reps in reserve", .effort, "How many reps you had left",
             "The other way to say the same: 2 in reserve is about RPE 8. You can pick either one in Settings.",
             ("questionmark.circle.fill", "Guess honestly", "You get better at it with practice")),
        term("failure", "FAIL", "Training to failure", .effort, "Until you can't do another rep",
             "The set ends because the next rep does not go up. You do not need it on every set to grow, and it takes longer to recover from.",
             ("exclamationmark.triangle.fill", "Never alone under a bar", "Use safety bars or a spotter"), ("1.circle.fill", "Save it", "For last sets and smaller exercises")),
        term("oneRepMax", "1RM", "One-rep max", .effort, "The most you can lift once",
             "Plans often give a weight as a percentage of it. FLEX estimates yours from your normal sets, so you never need to test it.",
             ("function", "An estimate", "Most exact from sets of up to about 10 reps")),

        // Planning
        term("overload", "PO", "Progressive overload", .planning, "A little more over time",
             "Your body gets used to what you do. To keep getting stronger, add a rep, a little weight or a set as soon as it gets easier.",
             ("plus.circle.fill", "One thing at a time", "Reps first, then weight, is a good order")),
        term("split", "SPL", "Split", .planning, "Which muscles on which day",
             "How you divide the week, such as push, pull and legs, or upper and lower body. A full-body plan trains everything each time.",
             ("calendar", "Match it to your week", "The best split is one you can keep")),
        term("deload", "DLD", "Deload", .planning, "An easier week, on purpose",
             "A week with less weight or fewer sets, so that you recover and come back stronger. Many plans have one every four to eight weeks.",
             ("bed.double.fill", "You lose nothing", "Strength stays through an easy week")),
        term("taper", "TPR", "Taper", .planning, "Less work before the big day",
             "In the last one or two weeks before a race or a meet, you do fewer sets and stay fast or heavy. You arrive fresh.",
             ("flag.checkered", "Less, not easier", "Cut the sets, keep the quality")),
        term("activeRest", "ACT", "Active rest", .planning, "An easy day that still moves",
             "A walk, a slow ride, yoga or stretching on a day without training. It should leave you with more energy than before.",
             ("figure.walk", "Able to talk", "If you can't chat, it is too hard")),
    ]
}
