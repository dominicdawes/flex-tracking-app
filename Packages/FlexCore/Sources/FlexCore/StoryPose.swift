import Foundation

/// The figure on the muscle look of a story (C12). Always seen a little from the side.
public enum StoryPose: String, CaseIterable, Sendable {
    /// The classical statue, for ordinary lifting.
    case statue
    /// A runner, for sprints, intervals and cardio.
    case sprint
    /// A barbell caught on the shoulders, for CrossFit and Olympic lifts.
    case clean
    /// A lunge with a sandbag, for strength mixed with running.
    case hybrid
    /// On one hand and one knee, with a dumbbell held out.
    case pilates
    /// The second warrior, for stretching, yoga and mobility.
    case stretch

    /// Plain rules, most specific first: what the user called the workout, then
    /// how its blocks run, then what its exercises are.
    init(activity: Activity?, blocks: [BlockType], exercises: [String]) {
        let kinds = exercises.map(Kind.init)
        func share(_ kind: Kind) -> Double { kinds.isEmpty ? 0 : Double(kinds.count { $0 == kind }) / Double(kinds.count) }
        /// More than half of the blocks.
        func mostly(_ types: BlockType...) -> Bool { blocks.count(where: types.contains) * 2 > blocks.count }

        switch activity {
        case .pilates: self = .pilates; return
        case .flexibility, .recovery: self = .stretch; return
        default: break
        }
        if share(.pilates) > 0.5 { self = .pilates; return }
        if share(.stretch) > 0.5 { self = .stretch; return }
        if share(.olympic) >= 1.0 / 3 || mostly(.emom, .amrap) { self = .clean; return }
        switch activity {
        case .crossTraining, .mixedCardio: self = .hybrid; return
        case .running, .cycling, .rowing, .stairClimbing, .jumpRope, .elliptical, .hiit: self = .sprint; return
        default: break
        }
        if mostly(.hyrox, .fct, .circuit) { self = .hybrid; return }
        if mostly(.hiit, .tabata, .tempoSprint) || share(.cardio) > 0.5 { self = .sprint; return }
        // One warm-up on the treadmill does not make a lifting day hybrid.
        self = share(.cardio) >= 1.0 / 3 ? .hybrid : .statue
    }

    /// What an exercise's name says about it.
    private enum Kind {
        case olympic, cardio, stretch, pilates, other

        init(_ name: String) {
            let words = Set(name.lowercased().split { !$0.isLetter && $0 != "'" }.map(String.init))
            func has(_ some: String...) -> Bool { !words.isDisjoint(with: some) }
            if has("pilates", "reformer") {
                self = .pilates
            } else if has("stretch", "yoga", "pose", "warrior", "mobility") {
                self = .stretch
            } else if has("clean", "cleans", "snatch", "snatches", "jerk", "jerks"), !has("grip") { // a clean-grip front squat is a squat
                self = .olympic
            } else if has("running", "runner", "runs", "jogging", "sprint", "sprints", "treadmill", "bike", "bicycling", "rowing", "erg", "elliptical", "stairmaster")
                || words.isSuperset(of: ["jump", "rope"]) || words.isSuperset(of: ["rope", "jumping"]) {
                self = .cardio
            } else {
                self = .other
            }
        }
    }
}

extension Session {
    /// Counts only what was done, unless nothing was.
    public var storyPose: StoryPose {
        let done = blocks.filter { $0.exercises.contains { !$0.sets.isEmpty } }
        let used = done.isEmpty ? blocks : done
        let exercises = used.flatMap(\.exercises)
        let trained = exercises.filter { !$0.sets.isEmpty }
        return StoryPose(activity: activity, blocks: used.map(\.type), exercises: (trained.isEmpty ? exercises : trained).map(\.name))
    }
}

extension Workout {
    /// From its type and blocks, because a workout does not hold its exercises' names.
    public var storyPose: StoryPose { StoryPose(activity: activity ?? type.usualActivity, blocks: blocks.map(\.type), exercises: []) }
}
