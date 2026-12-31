import Foundation

extension Muscle {
    public var title: String {
        switch self {
        case .erectorSpinae: "Erector spinae"
        case .lowerBack: "Lower back"
        case .middleBack: "Middle back"
        case .hipFlexors: "Hip flexors"
        case .rotatorCuff: "Rotator cuff"
        default: rawValue.capitalized
        }
    }

    /// The whole muscle, beside its parts: "Deltoids (general)"
    public var generalTitle: String { "\(self == .shoulders ? "Deltoids" : title) (general)" }
}

extension MusclePart {
    public var title: String {
        switch self {
        case .upperAbs: "Upper abs"
        case .lowerAbs: "Lower abs"
        case .obliques: "Obliques"
        case .upperChest: "Upper chest"
        case .middleChest: "Middle chest"
        case .lowerChest: "Lower chest"
        case .frontDelts: "Front delts"
        case .sideDelts: "Side delts"
        case .rearDelts: "Rear delts"
        case .tricepsLongHead: "Triceps long head"
        case .tricepsOuterHead: "Triceps outer head"
        case .wristFlexors: "Wrist flexors"
        case .wristExtensors: "Wrist extensors"
        case .upperTraps: "Upper traps"
        case .lowerTraps: "Lower traps"
        case .upperGlutes: "Glute medius"
        case .lowerGlutes: "Glute maximus"
        case .innerQuads: "Inner quads (VMO)"
        case .middleQuads: "Middle quads"
        case .outerQuads: "Outer quads"
        case .innerHamstrings: "Inner hamstrings"
        case .outerHamstrings: "Outer hamstrings"
        case .upperCalves: "Upper calves (gastrocnemius)"
        case .lowerCalves: "Lower calves (soleus)"
        }
    }
}

extension MuscleUse {
    /// "Quadriceps", or "Lower abs, Obliques" when only parts work.
    public var title: String {
        parts.isEmpty ? muscle.title : parts.map(\.title).joined(separator: ", ")
    }
}

extension SetLog {
    /// "8.9 s", "45 s" or "2 min 5 s"
    public var timeText: String? {
        guard let seconds else { return nil }
        return tenths.map { seconds < 60 ? "\(seconds).\($0) s" : durationText(seconds) } ?? durationText(seconds)
    }

    /// "8 reps", "60 m · 8.9 s" or "20 s · 7 cal · 410 W"
    public var amountText: String? {
        if let reps { return "\(reps) \(reps == 1 ? "rep" : "reps")" }
        let parts = [meters.map { "\(Int($0)) m" }, timeText, calories.map { "\($0) cal" }, watts.map { "\($0) W" }].compactMap(\.self)
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    /// "155 lb × 8 reps", "45 s" or "60 m · 8.9 s". The weight is the one the user picked.
    public var text: String {
        let weight = load.flatMap { $0.selected.hundredths == 0 ? nil : "\($0.selected.text) \($0.selected.unit.rawValue)" }
        return [weight, amountText].compactMap(\.self).joined(separator: " × ")
    }
}

extension MuscleRole {
    public var title: String { rawValue.capitalized }
}

extension ExerciseCategory {
    public var title: String {
        switch self {
        case .bodybuilding: "Bodybuilding"
        case .athletic: "Athletic"
        case .sportSpecific: "Sport-specific"
        case .recovery: "PT and recovery"
        }
    }
}

extension MovementPattern {
    public var title: String { rawValue.capitalized }
}

extension EquipmentKind {
    public var title: String { rawValue.capitalized }
}

extension SetType {
    public var title: String {
        switch self {
        case .warmUp: "Warm-up"
        case .working: "Working"
        case .drop: "Drop"
        case .restPause: "Rest-pause"
        }
    }
}

extension BlockType {
    public var title: String {
        switch self {
        case .straight: "Straight sets"
        case .pyramid: "Pyramid"
        case .superset: "Superset"
        case .triSet: "Tri-set"
        case .giantSet: "Giant set"
        case .circuit: "Circuit"
        case .hiit: "HIIT"
        case .tabata: "Tabata"
        case .tempoSprint: "Tempo sprints"
        case .emom: "EMOM"
        case .amrap: "AMRAP"
        case .hyrox: "Hyrox"
        case .fct: "FCT"
        }
    }

    public var explanation: String {
        switch self {
        case .straight: "All sets of one exercise, with rest between them"
        case .pyramid: "The reps change with each set"
        case .superset: "Two exercises back to back, then rest"
        case .triSet: "Three exercises back to back, then rest"
        case .giantSet: "Four or more exercises back to back, then rest"
        case .circuit: "A round of exercises, repeated"
        case .hiit: "Hard work and short rests, by the clock"
        case .tabata: "20 seconds on, 10 seconds off, 8 rounds"
        case .tempoSprint: "Short sprints with longer rests"
        case .emom: "Start a new round every minute"
        case .amrap: "As many rounds as possible before time runs out"
        case .hyrox: "A run, then a station, repeated"
        case .fct: "Four exercises in a row, then a long rest"
        }
    }
}

extension String {
    /// Whether every word of `search` is in here, in any order, ignoring case and accents.
    public func holdsEveryWord(of search: String) -> Bool {
        search.split(whereSeparator: \.isWhitespace).allSatisfy {
            range(of: $0, options: [.caseInsensitive, .diacriticInsensitive]) != nil
        }
    }
}

extension Exercise {
    /// What gyms call a machine that the library lists under one name.
    private static let otherNames = ["Fan Bike": "Air Bike, Assault Bike, Echo Bike"]

    /// Whether the name, or another name for the same machine, holds every word
    /// of `search`, ignoring case and accents.
    public func matches(_ search: String) -> Bool {
        name.holdsEveryWord(of: search) || Self.otherNames[name]?.holdsEveryWord(of: search) == true
    }

    public func muscles(_ role: MuscleRole) -> [Muscle] {
        muscles.filter { $0.role == role }.map(\.muscle)
    }

    /// The same muscles in words, down to their parts.
    public func muscleTitles(_ role: MuscleRole) -> [String] {
        muscles.filter { $0.role == role }.map(\.title)
    }

    public func role(of muscle: Muscle) -> MuscleRole? {
        muscles.first { $0.muscle == muscle }?.role
    }

    /// Steps a muscle from unused to primary, secondary, auxiliary and back.
    public mutating func cycle(_ muscle: Muscle) {
        guard let index = muscles.firstIndex(where: { $0.muscle == muscle }) else {
            muscles.append(MuscleUse(muscle, .primary))
            return
        }
        switch muscles[index].role {
        case .primary: muscles[index].role = .secondary
        case .secondary: muscles[index].role = .auxiliary
        case .auxiliary: muscles.remove(at: index)
        }
    }

    /// Uses every part of a muscle, and picks the muscle if it was not in use.
    public mutating func useWhole(_ muscle: Muscle) {
        guard let index = muscles.firstIndex(where: { $0.muscle == muscle }) else { return muscles.append(MuscleUse(muscle, .primary)) }
        muscles[index].parts = []
    }

    /// Picks or drops one part of a muscle. All of the parts, or none, is the whole muscle.
    public mutating func toggle(_ part: MusclePart) {
        guard let index = muscles.firstIndex(where: { $0.muscle == part.muscle }) else {
            muscles.append(MuscleUse(part.muscle, .primary, parts: [part]))
            return
        }
        var picked = Set(muscles[index].parts)
        if picked.remove(part) == nil { picked.insert(part) }
        let all = part.muscle.parts
        muscles[index].parts = picked.count == all.count ? [] : all.filter(picked.contains)
    }
}

extension WorkoutType {
    public var title: String {
        switch self {
        case .lifting: "Lifting"
        case .hybrid: "Hybrid training"
        case .sportSpecific: "Sport-specific"
        case .mobility: "Mobility"
        case .pilates: "Pilates"
        case .recovery: "Recovery"
        case .hiit: "HIIT"
        case .sprints: "Sprints"
        case .circuit: "Circuit"
        }
    }
}

extension Goal {
    public var title: String {
        switch self {
        case .buildMuscle: "Build muscle"
        case .getStronger: "Get stronger"
        case .loseFat: "Lose fat"
        case .conditioning: "Improve conditioning"
        case .hybrid: "Hybrid training"
        case .sport: "Train for a sport"
        case .pilates: "Pilates"
        case .recovery: "Mobility and recovery"
        case .stayHealthy: "Stay healthy"
        }
    }
}

extension Workout {
    /// "2 blocks · 5 exercises"
    public var summary: String {
        func count(_ number: Int, _ word: String) -> String { "\(number) \(word)\(number == 1 ? "" : "s")" }
        return count(blocks.count, "block") + " · " + count(blocks.reduce(0) { $0 + $1.exercises.count }, "exercise")
    }
}

extension StationOrder {
    public var title: String { self == .rotating ? "Rotate stations" : "Finish each station" }

    public var explanation: String {
        self == .rotating ? "One set of each exercise, then repeat" : "All sets of one exercise, then the next"
    }
}

extension Shuffle {
    public var title: String {
        switch self {
        case .off: "Off"
        case .once: "Once at the start"
        case .everyRound: "Every round"
        }
    }
}

extension Measure {
    public var title: String { rawValue.capitalized }
}

extension Activity {
    public var title: String {
        switch self {
        case .strength: "Strength training"
        case .functionalStrength: "Functional strength"
        case .core: "Core training"
        case .hiit: "HIIT"
        case .mixedCardio: "Mixed cardio"
        case .crossTraining: "Cross training"
        case .running: "Running"
        case .cycling: "Cycling"
        case .rowing: "Rowing"
        case .stairClimbing: "Stair climbing"
        case .jumpRope: "Jump rope"
        case .elliptical: "Elliptical"
        case .flexibility: "Flexibility"
        case .pilates: "Pilates"
        case .recovery: "Recovery"
        }
    }
}

extension TimelinePhase.Kind {
    public var title: String {
        switch self {
        case .startDelay: "Get ready"
        case .warmUp: "Warm-up"
        case .work: "Work"
        case .rest: "Rest"
        case .roundRest: "Round rest"
        case .coolDown: "Cool-down"
        }
    }
}

/// A clock: "0:45", "12:05" or "1:02:05".
public func clockText(_ seconds: Int) -> String {
    let seconds = max(0, seconds)
    let hours = seconds / 3600, minutes = seconds / 60 % 60
    let end = String(format: "%02d", seconds % 60)
    return hours > 0 ? "\(hours):\(String(format: "%02d", minutes)):\(end)" : "\(minutes):\(end)"
}

/// "45 s", "2 min" or "1 min 30 s".
public func durationText(_ seconds: Int) -> String {
    let (minutes, rest) = seconds.quotientAndRemainder(dividingBy: 60)
    return switch (minutes, rest) {
    case (0, _): "\(rest) s"
    case (_, 0): "\(minutes) min"
    default: "\(minutes) min \(rest) s"
    }
}
