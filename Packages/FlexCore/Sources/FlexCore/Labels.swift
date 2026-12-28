import Foundation

extension Muscle {
    public var title: String {
        switch self {
        case .lowerBack: "Lower back"
        case .middleBack: "Middle back"
        default: rawValue.capitalized
        }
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

extension Exercise {
    /// Whether the name holds every word of `search`, ignoring case and accents.
    public func matches(_ search: String) -> Bool {
        search.split(whereSeparator: \.isWhitespace).allSatisfy {
            name.range(of: $0, options: [.caseInsensitive, .diacriticInsensitive]) != nil
        }
    }

    public func muscles(_ role: MuscleRole) -> [Muscle] {
        muscles.filter { $0.role == role }.map(\.muscle)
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
}

extension WorkoutType {
    public var title: String {
        switch self {
        case .lifting: "Lifting"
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
        case .sport: "Train for a sport"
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
