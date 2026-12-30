import Foundation

/// Finds the FLEX exercise for a name from another app. It only matches when
/// every word fits. Anything less is offered to the user, never chosen for them.
public struct ExerciseMatcher: Sendable {
    private let byWords: [Set<String>: Exercise]
    private let byName: [String: Exercise]
    private let all: [(words: Set<String>, exercise: Exercise)]

    /// `remembered` holds the user's earlier picks, by name.
    public init(_ library: [Exercise], remembered: [String: UUID] = [:]) {
        let library = library.filter { $0.archivedAt == nil }
        all = library.map { (Self.words($0.name), $0) }
        byWords = Dictionary(all.map { ($0.words, $0.exercise) }) { first, _ in first }
        var names = Dictionary(library.map { ($0.name.lowercased(), $0) }) { first, _ in first }
        for (old, new) in Self.known { if names[old] == nil, let exercise = names[new.lowercased()] { names[old] = exercise } }
        let byId = Dictionary(library.map { ($0.id, $0) }) { first, _ in first }
        for (name, id) in remembered { if let exercise = byId[id] { names[name.lowercased()] = exercise } }
        byName = names
    }

    public func match(_ name: String) -> Exercise? {
        byName[name.lowercased()] ?? byWords[Self.words(name)]
    }

    /// Close ones for the user to pick from, best first.
    public func close(to name: String, limit: Int = 5) -> [Exercise] {
        let words = Self.words(name)
        guard !words.isEmpty else { return [] }
        return all.compactMap { item in
            let shared = Double(item.words.intersection(words).count), score = shared / Double(item.words.union(words).count)
            return score >= 0.34 ? (score, item.exercise) : nil
        }
        .sorted { ($1.0, $0.1.name) < ($0.0, $1.1.name) }.prefix(limit).map(\.1)
    }

    /// A new exercise of the user's own, so nothing in the file is lost.
    public static func newExercise(_ name: String) -> Exercise {
        let words = words(name)
        let kind: EquipmentKind = if words.contains("barbell") || words.contains("ez") { .barbell }
            else if words.contains("dumbbell") { .dumbbell }
            else if !words.isDisjoint(with: ["machine", "cable", "smith", "plate"]) { .machine }
            else if words.contains("band") { .band }
            else if words.contains("bodyweight") || words.contains("assisted") { .bodyweight }
            else { .other }
        return Exercise(name: name, defaultEquipment: kind)
    }

    static func words(_ name: String) -> Set<String> {
        let plain = String(name.lowercased().map { $0.isLetter || $0.isNumber ? $0 : " " })
        var words: Set<String> = []
        for var word in plain.split(separator: " ").map(String.init) {
            if word.count > 3, word.hasSuffix("s"), !word.hasSuffix("ss") { word.removeLast() }
            words.formUnion(same[word] ?? [word])
        }
        return words.subtracting(["the", "with", "on", "a", "and", "of", "an"])
    }

    private static let same: [String: [String]] = [
        "db": ["dumbbell"], "bb": ["barbell"], "kb": ["kettlebell"], "pushup": ["push", "up"], "pullup": ["pull", "up"], "chinup": ["chin", "up"],
        "situp": ["sit", "up"], "flye": ["fly"], "bicep": ["biceps"], "tricep": ["triceps"], "weighted": ["weighted"], "rdl": ["romanian", "deadlift"],
        "ohp": ["overhead", "press"], "bodyweight": ["bodyweight"], "stepup": ["step", "up"],
    ]

    /// Common names in Hevy, Strong and FitNotes that use other words than FLEX's library.
    static let known: [String: String] = [
        "bench press (barbell)": "Barbell Bench Press - Medium Grip", "flat barbell bench press": "Barbell Bench Press - Medium Grip", "barbell bench press": "Barbell Bench Press - Medium Grip",
        "bench press": "Barbell Bench Press - Medium Grip", "incline bench press (barbell)": "Barbell Incline Bench Press - Medium Grip",
        "incline barbell bench press": "Barbell Incline Bench Press - Medium Grip", "incline bench press (dumbbell)": "Incline Dumbbell Press",
        "flat dumbbell bench press": "Dumbbell Bench Press", "incline dumbbell bench press": "Incline Dumbbell Press", "decline bench press (barbell)": "Decline Barbell Bench Press",
        "bench press - close grip (barbell)": "Close-Grip Barbell Bench Press", "chest press (machine)": "Machine Bench Press",
        "bent over row (barbell)": "Bent Over Barbell Row", "bent over one arm row (dumbbell)": "One-Arm Dumbbell Row", "dumbbell row": "One-Arm Dumbbell Row",
        "seated row (cable)": "Seated Cable Rows", "seated cable row - v grip (cable)": "Seated Cable Rows", "t bar row": "T-Bar Row with Handle",
        "lat pulldown (cable)": "Wide-Grip Lat Pulldown", "lat pulldown": "Wide-Grip Lat Pulldown", "lat pulldown - close grip (cable)": "Close-Grip Front Lat Pulldown",
        "straight arm lat pulldown (cable)": "Straight-Arm Pulldown", "pull up": "Pullups", "pull up (weighted)": "Weighted Pull Ups", "pull up (assisted)": "Band Assisted Pull-Up",
        "overhead press (barbell)": "Standing Military Press", "overhead press": "Standing Military Press", "strict military press (barbell)": "Standing Military Press",
        "overhead press (dumbbell)": "Dumbbell Shoulder Press", "seated overhead press (dumbbell)": "Dumbbell Shoulder Press", "shoulder press (dumbbell)": "Dumbbell Shoulder Press",
        "seated overhead press (barbell)": "Seated Barbell Military Press", "arnold press (dumbbell)": "Arnold Dumbbell Press",
        "shoulder press (machine)": "Machine Shoulder (Military) Press", "shoulder press (machine plates)": "Leverage Shoulder Press",
        "lateral raise (dumbbell)": "Side Lateral Raise", "lateral raise (cable)": "Cable Seated Lateral Raise", "lateral dumbbell raise": "Side Lateral Raise",
        "front raise (dumbbell)": "Front Dumbbell Raise", "reverse fly (machine)": "Reverse Machine Flyes", "rear delt reverse fly (machine)": "Reverse Machine Flyes",
        "reverse fly (dumbbell)": "Reverse Flyes", "face pull (cable)": "Face Pull", "shrug (barbell)": "Barbell Shrug", "shrug (dumbbell)": "Dumbbell Shrug",
        "chest fly (dumbbell)": "Dumbbell Flyes", "incline chest fly (dumbbell)": "Incline Dumbbell Flyes", "cable fly crossovers": "Cable Crossover",
        "deadlift (barbell)": "Barbell Deadlift", "deadlift": "Barbell Deadlift", "romanian deadlift (barbell)": "Romanian Deadlift", "romanian deadlift (dumbbell)": "Stiff-Legged Dumbbell Deadlift",
        "squat (barbell)": "Barbell Squat", "squat": "Barbell Squat", "front squat (barbell)": "Front Barbell Squat", "squat (bodyweight)": "Bodyweight Squat", "squat (dumbbell)": "Dumbbell Squat",
        "hack squat (machine)": "Hack Squat", "leg press (machine)": "Leg Press", "leg press horizontal (machine)": "Leg Press", "leg extension (machine)": "Leg Extensions", "leg extension machine": "Leg Extensions",
        "lying leg curl (machine)": "Lying Leg Curls", "seated leg curl (machine)": "Seated Leg Curl", "hip thrust (barbell)": "Barbell Hip Thrust",
        "lunge (dumbbell)": "Dumbbell Lunges", "lunge (barbell)": "Barbell Lunge", "walking lunge (dumbbell)": "Dumbbell Lunges", "bulgarian split squat": "Split Squat with Dumbbells",
        "standing calf raise (machine)": "Standing Calf Raises", "standing calf raise (barbell)": "Standing Barbell Calf Raise", "standing calf raise (dumbbell)": "Standing Dumbbell Calf Raise",
        "seated calf raise (machine)": "Seated Calf Raise", "bicep curl (barbell)": "Barbell Curl", "bicep curl (cable)": "Standing Biceps Cable Curl", "hammer curl (dumbbell)": "Hammer Curls",
        "hammer curl (cable)": "Cable Hammer Curls - Rope Attachment", "ez bar biceps curl": "EZ-Bar Curl", "preacher curl (barbell)": "Preacher Curl", "preacher curl (machine)": "Machine Preacher Curls",
        "concentration curl": "Concentration Curls", "triceps pushdown (cable - straight bar)": "Triceps Pushdown", "triceps rope pushdown": "Triceps Pushdown - Rope Attachment",
        "triceps pushdown (cable)": "Triceps Pushdown", "skullcrusher (barbell)": "EZ-Bar Skullcrusher", "skullcrusher (dumbbell)": "Lying Dumbbell Tricep Extension", "triceps dip": "Dips - Triceps Version",
        "chest dip": "Dips - Chest Version", "hanging leg raise": "Hanging Leg Raise", "crunch": "Crunches", "crunch (machine)": "Ab Crunch Machine", "cable crunch": "Cable Crunch",
        "russian twist": "Russian Twist", "treadmill": "Running, Treadmill", "running (treadmill)": "Running, Treadmill", "running": "Running, Outdoor", "rowing (machine)": "Rowing, Stationary",
        "rowing machine": "Rowing, Stationary", "elliptical trainer": "Elliptical Trainer", "cycling (indoor)": "Bicycling, Stationary",
        "air bike": "Fan Bike", "assault bike": "Fan Bike", "echo bike": "Fan Bike",
    ]
}
