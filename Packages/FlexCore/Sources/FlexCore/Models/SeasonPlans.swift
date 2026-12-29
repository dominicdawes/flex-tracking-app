import Foundation

/// A ready-made plan that builds to a date (S2). The rules come from
/// docs/Program_periodization.md: plan backward from the date, shorten the base
/// first, halve the sets in the last week and keep the weight.
public struct SeasonPlan: Identifiable, Sendable {
    public static let fewestWeeks = 4, mostWeeks = 16

    public let id: String
    public let name: String
    public let suits: String
    public let details: String
    /// What the date is called: "Meet", "Race".
    public let event: String
    /// Said before the plan is added. Nil when there is nothing special.
    public let caution: String?
    let base: PlanPreset
    let build: PlanPreset
    let peak: PlanPreset
    let rules: [PhaseType: ProgressionRule]

    public struct Week: Equatable, Identifiable, Sendable {
        /// From 1.
        public var id: Int
        public var phase: PhaseType
    }

    public struct Made: Equatable, Sendable {
        public var program: Program
        public var routines: [Routine]
        public var workouts: [Workout]
    }

    public enum Fit: Equatable, Sendable {
        case fits(weeks: Int)
        /// The date is too close.
        case tooSoon
    }

    /// Whole weeks that end on the event.
    public static func fit(until event: LocalDay, from today: LocalDay) -> Fit {
        let weeks = (event - today + 1) / 7
        return weeks < fewestWeeks ? .tooSoon : .fits(weeks: min(weeks, mostWeeks))
    }

    /// Taper, then peak, then build, then base with what is left. A long plan
    /// gets a light week between base and build.
    public static func phases(weeks count: Int) -> [Week] {
        let count = min(max(count, fewestWeeks), mostWeeks), taper = 1, peak = count >= 8 ? 2 : 1
        var left = count - taper - peak
        let recovery = left >= 6 ? 1 : 0
        left -= recovery
        // Under eight weeks there may be no base at all.
        let build = left <= 3 ? left - (left > 2 ? 1 : 0) : (left + 1) / 2
        let base = left - build
        let all = [(PhaseType.base, base), (.recovery, recovery), (.build, build), (.peak, peak), (.taper, taper)].flatMap { Array(repeating: $0.0, count: $0.1) }
        return all.enumerated().map { Week(id: $0.offset + 1, phase: $0.element) }
    }

    /// `event` is the last day of the last week. `ids` finds exercises by name.
    public func made(weeks count: Int, event: Date, ids: [String: UUID], takenRoutines: Set<String> = [], takenPrograms: Set<String> = [], calendar: Calendar = .current) -> Made {
        let weeks = Self.phases(weeks: count), used = Set(weeks.map(\.phase))
        var routines: [PhaseType: Routine] = [:], workouts: [Workout] = [], taken = takenRoutines, order: [Routine] = []
        let eventWeekday = calendar.component(.weekday, from: event)
        for phase in [PhaseType.base, .recovery, .build, .peak, .taper] where used.contains(phase) {
            let preset = phase == .base || phase == .recovery ? base : phase == .build ? build : peak
            var (routine, made) = preset.made(ids: ids)
            let isLight = phase == .recovery || phase == .taper, title = phase.title ?? ""
            for index in made.indices {
                if isLight { made[index].halveSets() }
                made[index].name = "\(name) \(title.lowercased()): \(made[index].name)"
            }
            routine.name = Routine.freeName("\(name) \(title.lowercased())", taken: taken)
            taken.insert(routine.name)
            routine.details = Self.details(of: phase)
            routine.sourcePreset = "\(Self.sourcePrefix)\(id)-\(phase.rawValue)"
            routine.progression = rules[phase]
            if phase == .taper {
                // Two free days before the event, and the event itself.
                routine.days.removeAll { (eventWeekday - $0.weekday + 7) % 7 < 3 }
                let kept = Set(routine.workoutIds)
                made.removeAll { !kept.contains($0.id) }
            }
            routines[phase] = routine
            order.append(routine)
            workouts += made
        }
        var draft = ProgramDraft(start: calendar.date(byAdding: .day, value: 1 - weeks.count * 7, to: event) ?? event, weeks: weeks.count)
        draft.name = Routine.freeName(name, taken: takenPrograms)
        (draft.details, draft.target) = (details, event)
        for week in weeks {
            draft.plan([week.id], phase: week.phase)
            draft.plan([week.id], routineId: routines[week.phase]?.id)
        }
        var program = draft.program
        (program.sourcePreset, program.createdBy) = ("\(Self.sourcePrefix)\(id)", .flex)
        return Made(program: program, routines: order, workouts: workouts)
    }

    static let sourcePrefix = "season-"

    static func details(of phase: PhaseType) -> String {
        switch phase {
        case .base: "More sets and reps, to build a base. Stop with 2 or 3 reps left."
        case .recovery: "The same exercises with half the sets, so you start the next phase fresh."
        case .build: "Heavier, with fewer reps. Stop with 1 or 2 reps left."
        case .peak: "The heaviest and most specific work, with long rests."
        case .taper: "Half the sets at the same weight, then rest before the day."
        case .general: ""
        }
    }

    public static func about(_ phase: PhaseType) -> String { details(of: phase) }

    /// Every exercise it needs, by name.
    public var exerciseNames: Set<String> { base.exerciseNames.union(build.exerciseNames).union(peak.exerciseNames) }
}

extension Routine {
    /// Part of a ready-made season plan, so its program shows it and the list of routines does not.
    public var isSeasonPart: Bool { isReadyMade && sourcePreset?.hasPrefix(SeasonPlan.sourcePrefix) == true }
}

extension Workout {
    /// Half the sets, rounded up. One long effort becomes half as long.
    mutating func halveSets() {
        for block in blocks.indices {
            if blocks[block].type.usesRounds { blocks[block].rounds = (blocks[block].rounds + 1) / 2 }
            for index in blocks[block].exercises.indices {
                let targets = blocks[block].exercises[index].targets
                if targets.count == 1 {
                    if let seconds = targets[0].seconds { blocks[block].exercises[index].targets[0].seconds = max(5, seconds / 2) }
                    if let meters = targets[0].meters { blocks[block].exercises[index].targets[0].meters = max(10, (meters / 2).rounded()) }
                } else {
                    blocks[block].exercises[index].targets = Array(targets.prefix((targets.count + 1) / 2))
                }
            }
        }
    }
}

// MARK: The plans

extension SeasonPlan {
    private typealias Plan = PlanPreset.Plan
    private typealias BlockPlan = PlanPreset.BlockPlan

    private static func phase(_ workouts: [PlanPreset.Plan], _ days: [(weekday: Int, workout: Int)]) -> PlanPreset {
        PlanPreset(id: "", name: "", details: "", suits: "", workouts: workouts, days: days)
    }

    private static func rule(_ kind: ProgressionRule.Kind, _ low: Int = 8, _ high: Int = 12) -> ProgressionRule {
        var rule = ProgressionRule(kind)
        (rule.lowReps, rule.highReps) = (low, high)
        return rule
    }

    public static let all: [SeasonPlan] = [hyrox, powerlifting, wrestling, bodybuilding, dunk]

    private static let powerlifting: SeasonPlan = {
        /// `sets` × `reps` on the three lifts. Helpers get fewer sets as the weight goes up.
        func week(_ sets: Int, _ reps: Int, helpers: Int, rest: Int) -> PlanPreset {
            phase([
                Plan(name: "Squat", type: .lifting, blocks: PlanPreset.straight(PlanPreset.lift("Barbell Squat", sets, reps), rest: rest)
                    + PlanPreset.straight(PlanPreset.lift("Romanian Deadlift", helpers, 8), PlanPreset.lift("Leg Press", helpers, 10), PlanPreset.timed("Plank", helpers, 40))),
                Plan(name: "Bench", type: .lifting, blocks: PlanPreset.straight(PlanPreset.lift("Barbell Bench Press - Medium Grip", sets, reps), rest: rest)
                    + PlanPreset.straight(PlanPreset.lift("Bent Over Barbell Row", helpers, 8), PlanPreset.lift("Dumbbell Shoulder Press", helpers, 10))),
                Plan(name: "Deadlift", type: .lifting, blocks: PlanPreset.straight(PlanPreset.lift("Barbell Deadlift", max(sets - 1, 2), reps), rest: rest)
                    + PlanPreset.straight(PlanPreset.lift("Wide-Grip Lat Pulldown", helpers, 10), PlanPreset.lift("Lying Leg Curls", helpers, 12))),
                Plan(name: "Bench, second day", type: .lifting, blocks: PlanPreset.straight(PlanPreset.lift("Close-Grip Barbell Bench Press", sets, reps + 1), rest: rest)
                    + PlanPreset.straight(PlanPreset.lift("Seated Cable Rows", helpers, 10), PlanPreset.lift("Face Pull", helpers, 15), rest: 90)),
            ], [(2, 0), (3, 1), (5, 2), (6, 3)])
        }
        return SeasonPlan(
            id: "powerlifting", name: "Powerlifting", suits: "A meet, or testing your maxes", details: "Squat, bench and deadlift on four days, from sets of 8 to heavy doubles.",
            event: "Meet", caution: "Use a spotter or safety bars for heavy squats and benches.",
            base: week(4, 8, helpers: 3, rest: 150), build: week(5, 5, helpers: 3, rest: 180), peak: week(5, 2, helpers: 2, rest: 240),
            rules: [.base: rule(.linear), .build: rule(.linear)]
        )
    }()

    private static let wrestling: SeasonPlan = {
        func strength(_ sets: Int, _ reps: Int) -> [PlanPreset.Plan] {
            [
                Plan(name: "Legs and pull", type: .lifting, blocks: PlanPreset.straight(
                    PlanPreset.lift("Barbell Squat", sets, reps), PlanPreset.lift("Pullups", sets, 6), PlanPreset.lift("Romanian Deadlift", 3, 8)
                ) + PlanPreset.straight(PlanPreset.distance("Farmer's Walk", 3, 40), rest: 90)),
                Plan(name: "Hips and push", type: .lifting, blocks: PlanPreset.straight(
                    PlanPreset.lift("Power Clean", sets, min(reps, 4)), PlanPreset.lift("Barbell Bench Press - Medium Grip", sets, reps), PlanPreset.lift("Bent Over Barbell Row", 3, 8)
                ) + PlanPreset.straight(PlanPreset.lift("Hanging Leg Raise", 3, 10), rest: 60)),
            ]
        }
        func intervals(_ name: String, _ rounds: Int, _ work: Int, _ rest: Int) -> PlanPreset.Plan {
            Plan(name: name, type: .hiit, blocks: [
                BlockPlan(type: .hiit, rounds: rounds, workSeconds: work, restSeconds: rest, exercises: [
                    PlanPreset.timed("Burpees", rounds, work), PlanPreset.timed("Mountain Climbers", rounds, work), PlanPreset.timed("Freehand Jump Squat", rounds, work),
                ]),
            ])
        }
        return SeasonPlan(
            id: "wrestling", name: "Wrestling", suits: "A tournament or the start of a season",
            details: "Two strength days and one or two conditioning days, beside your mat practice.", event: "Tournament",
            caution: "This plan has no weight cut. Ask your coach or a doctor before you cut weight.",
            base: phase(strength(4, 8) + [intervals("Conditioning", 4, 30, 30)], [(2, 0), (4, 2), (6, 1)]),
            build: phase(strength(4, 5) + [intervals("Conditioning", 5, 40, 20)], [(2, 0), (3, 2), (5, 1), (7, 2)]),
            peak: phase(strength(3, 3) + [intervals("Match pace", 3, 60, 30)], [(2, 0), (4, 2), (5, 1)]),
            rules: [.base: rule(.linear), .build: rule(.linear)]
        )
    }()

    private static let bodybuilding: SeasonPlan = {
        func week(_ sets: Int, _ reps: Int) -> PlanPreset {
            phase([
                Plan(name: "Push", type: .lifting, blocks: PlanPreset.straight(
                    PlanPreset.lift("Barbell Bench Press - Medium Grip", sets, reps), PlanPreset.lift("Incline Dumbbell Press", 3, reps + 2), PlanPreset.lift("Dumbbell Shoulder Press", 3, reps + 2)
                ) + [PlanPreset.superset(PlanPreset.lift("Side Lateral Raise", sets, 15), PlanPreset.lift("Triceps Pushdown", sets, 12))]),
                Plan(name: "Pull", type: .lifting, blocks: PlanPreset.straight(
                    PlanPreset.lift("Bent Over Barbell Row", sets, reps), PlanPreset.lift("Wide-Grip Lat Pulldown", 3, reps + 2), PlanPreset.lift("Seated Cable Rows", 3, reps + 2)
                ) + [PlanPreset.superset(PlanPreset.lift("Face Pull", sets, 15), PlanPreset.lift("Barbell Curl", sets, 10))]),
                Plan(name: "Legs", type: .lifting, blocks: PlanPreset.straight(
                    PlanPreset.lift("Barbell Squat", sets, reps), PlanPreset.lift("Romanian Deadlift", 3, reps + 2), PlanPreset.lift("Leg Press", 3, 12)
                ) + [PlanPreset.superset(PlanPreset.lift("Leg Extensions", sets, 15), PlanPreset.lift("Lying Leg Curls", sets, 12))]
                    + PlanPreset.straight(PlanPreset.lift("Standing Calf Raises", 4, 12), rest: 60)),
            ], [(2, 0), (3, 1), (4, 2), (5, 0), (6, 1), (7, 2)])
        }
        return SeasonPlan(
            id: "bodybuilding", name: "Bodybuilding", suits: "A show or a photo shoot", details: "Every muscle twice a week on six days. The weight stays on the bar until the end.",
            event: "Show", caution: "This plan covers training only. Losing more than 1% of your body weight a week costs muscle.",
            base: week(3, 10), build: week(4, 8), peak: week(4, 8),
            rules: [.base: rule(.double, 10, 12), .build: rule(.double, 8, 10)]
        )
    }()

    private static let hyrox: SeasonPlan = {
        func run(_ name: String, minutes: Int) -> PlanPreset.Plan { Plan(name: name, type: .sprints, blocks: PlanPreset.straight(PlanPreset.timed("Running, Outdoor", 1, minutes * 60))) }
        func intervals(_ rounds: Int, _ minutes: Int) -> PlanPreset.Plan {
            Plan(name: "Run intervals", type: .sprints, blocks: [
                BlockPlan(type: .hiit, rounds: rounds, workSeconds: minutes * 60, restSeconds: 90, exercises: [PlanPreset.timed("Running, Treadmill", rounds, minutes * 60)]),
            ])
        }
        func strength(_ sets: Int, _ reps: Int) -> PlanPreset.Plan {
            Plan(name: "Strength", type: .lifting, blocks: PlanPreset.straight(
                PlanPreset.lift("Barbell Squat", sets, reps), PlanPreset.lift("Seated Cable Rows", 3, 10), PlanPreset.lift("Barbell Walking Lunge", 3, 20)
            ) + PlanPreset.straight(PlanPreset.distance("Farmer's Walk", 3, 100), rest: 90))
        }
        func stations(_ name: String, _ rounds: Int, _ share: Double) -> PlanPreset.Plan {
            Plan(name: name, type: .circuit, blocks: [
                BlockPlan(type: .circuit, rounds: rounds, restSeconds: 60, exercises: [
                    PlanPreset.distance("Ski Erg", rounds, 1_000 * share), PlanPreset.distance("Sled Push", rounds, 50 * share), PlanPreset.distance("Sled Pull", rounds, 50 * share),
                    PlanPreset.distance("Burpee Broad Jump", rounds, 80 * share), PlanPreset.distance("Rowing, Stationary", rounds, 1_000 * share),
                    PlanPreset.distance("Farmer's Walk", rounds, 200 * share), PlanPreset.distance("Sandbag Lunge", rounds, 100 * share), PlanPreset.lift("Wall Ball", rounds, Int(100 * share)),
                ]),
            ])
        }
        return SeasonPlan(
            id: "hyrox", name: "Hyrox race", suits: "A Hyrox race", details: "Mostly running, with one strength day and the race stations.", event: "Race", caution: nil,
            base: phase([run("Easy run", minutes: 40), strength(4, 8), run("Long run", minutes: 60), stations("Stations, short", 2, 0.25)], [(2, 0), (3, 1), (5, 3), (7, 2)]),
            build: phase([run("Easy run", minutes: 45), strength(4, 6), intervals(6, 4), stations("Stations", 2, 0.5)], [(2, 0), (3, 1), (5, 2), (7, 3)]),
            peak: phase([run("Easy run", minutes: 40), strength(3, 5), intervals(5, 5), stations("Race stations", 1, 1)], [(2, 0), (3, 1), (5, 2), (7, 3)]),
            rules: [.base: rule(.linear), .build: rule(.linear)]
        )
    }()

    private static let dunk: SeasonPlan = {
        func contrast(_ rounds: Int, _ reps: Int) -> [PlanPreset.Plan] {
            [
                Plan(name: "Contrast, squat", type: .lifting, blocks: [
                    BlockPlan(type: .fct, rounds: rounds, restSeconds: 240, exercises: [
                        PlanPreset.lift("Barbell Squat", rounds, reps), PlanPreset.lift("Front Box Jump", rounds, reps), PlanPreset.lift("Weighted Jump Squat", rounds, reps),
                        PlanPreset.lift("Band-Assisted Jump", rounds, reps),
                    ]),
                ] + PlanPreset.straight(PlanPreset.lift("Romanian Deadlift", 3, 6), PlanPreset.lift("Standing Calf Raises", 3, 12))),
                Plan(name: "Contrast, hinge", type: .lifting, blocks: [
                    BlockPlan(type: .fct, rounds: rounds, restSeconds: 240, exercises: [
                        PlanPreset.lift("Trap Bar Deadlift", rounds, reps), PlanPreset.lift("Standing Long Jump", rounds, reps), PlanPreset.lift("One-Arm Kettlebell Swings", rounds, 6),
                        PlanPreset.lift("Band-Assisted Jump", rounds, reps),
                    ]),
                ] + PlanPreset.straight(PlanPreset.lift("Dumbbell Lunges", 3, 8))),
            ]
        }
        let upper = Plan(name: "Upper body", type: .lifting, blocks: PlanPreset.straight(
            PlanPreset.lift("Barbell Bench Press - Medium Grip", 3, 6), PlanPreset.lift("Pullups", 3, 6), PlanPreset.lift("Dumbbell Shoulder Press", 3, 8)
        ))
        return SeasonPlan(
            id: "dunk", name: "Dunk training", suits: "Jumping higher by a date", details: "Leg strength first, then French Contrast, then short and fast jumps.", event: "Dunk day",
            caution: "Jump on a surface that gives a little, and stop when your knees or shins hurt. You need some months of squatting first.",
            base: phase([
                Plan(name: "Squat strength", type: .lifting, blocks: PlanPreset.straight(
                    PlanPreset.lift("Barbell Squat", 4, 6), PlanPreset.lift("Dumbbell Lunges", 3, 10), PlanPreset.lift("Standing Calf Raises", 4, 10), rest: 150
                ) + PlanPreset.straight(PlanPreset.lift("Front Box Jump", 3, 3), rest: 90)),
                Plan(name: "Hinge strength", type: .lifting, blocks: PlanPreset.straight(
                    PlanPreset.lift("Trap Bar Deadlift", 4, 5), PlanPreset.lift("Romanian Deadlift", 3, 8), PlanPreset.lift("Seated Calf Raise", 4, 12), rest: 150
                )),
                upper,
            ], [(2, 0), (4, 2), (6, 1)]),
            build: phase(contrast(5, 3) + [upper], [(2, 0), (4, 2), (6, 1)]),
            peak: phase(contrast(5, 2) + [upper], [(2, 0), (4, 2), (6, 1)]),
            rules: [.base: rule(.linear)]
        )
    }()
}
