import Foundation

/// How a target grows from one workout to the next (S39).
public struct ProgressionRule: Codable, Hashable, Sendable {
    public enum Kind: String, Codable, CaseIterable, Sendable {
        case linear, greyskull, double, triple, time

        public var title: String {
            switch self {
            case .linear: "Linear"
            case .greyskull: "Greyskull LP"
            case .double: "Double"
            case .triple: "Triple"
            case .time: "Time"
            }
        }

        public var help: String {
            switch self {
            case .linear: "Adds weight after every set hits its reps."
            case .greyskull: "Do as many reps as you can on the last set. Hit the target to add weight, or double it for a bigger step."
            case .double: "Adds reps up to the top of a range, then adds weight and goes back to the bottom."
            case .triple: "Adds reps, then sets, then weight."
            case .time: "Adds seconds. Good for planks, hangs and carries."
            }
        }

        public var usesRange: Bool { self == .double || self == .triple }
    }

    public var kind: Kind
    /// Nil is 5 lb or 2.5 kg.
    public var step: Weight?
    public var lowReps = 8
    public var highReps = 12
    public var mostSets = 5
    public var stepSeconds = 5
    /// How much to take off after three misses in a row.
    public var deloadPercent = 10

    public init(_ kind: Kind) { self.kind = kind }

    public static let missesForStall = 3

    public func step(in unit: WeightUnit) -> Weight {
        step?.converted(to: unit) ?? Weight(hundredths: unit == .lb ? 500 : 250, unit: unit)
    }

    /// "Double, 8 to 12 reps, +5 lb"
    public func summary(in unit: WeightUnit) -> String {
        if kind == .time { return "\(kind.title), +\(stepSeconds) s" }
        let step = step ?? step(in: unit)
        let range = kind.usesRange ? "\(lowReps) to \(highReps) reps, " : ""
        return "\(kind.title), \(range)+\(step.text) \(step.unit.rawValue)"
    }
}

/// How one exercise went before, with the plan it had then.
private struct Attempt {
    let planned: [SetTarget]
    let done: [SetLog]

    /// Nil when nothing says how it went.
    init?(_ exercise: SessionExercise) {
        planned = exercise.targets.filter { $0.type == .working }
        done = exercise.sets.filter { $0.type == .working }
        guard !planned.isEmpty, !done.isEmpty else { return nil }
    }

    /// Each side on its own. The weaker one counts.
    static func reps(_ set: SetLog) -> Int { set.leftReps.map { min($0, max(0, (set.reps ?? 0) - $0)) } ?? set.reps ?? 0 }

    var reps: [Int] { done.map(Self.reps) }
    var top: Weight? { done.compactMap { $0.load?.selected }.max { $0.kilograms < $1.kilograms } }

    /// A set that was skipped is a miss.
    func hits(_ value: (SetLog) -> Int, _ goal: (SetTarget) -> Int?) -> Bool {
        planned.allSatisfy { target in
            guard let goal = goal(target) else { return true }
            return done.first { $0.id == target.id }.map { value($0) >= goal } ?? false
        }
    }

    var hitReps: Bool { hits(Self.reps) { $0.reps } }
    var hitTime: Bool { hits({ $0.seconds ?? 0 }) { $0.seconds } }
}

extension SessionExercise {
    /// Sets the targets for today from how it went before, newest first, and
    /// says why. Without anything to go on, the plan stays as it is.
    public mutating func progress(by rule: ProgressionRule, past: [SessionExercise], setup: LoadSetup, canAddSets: Bool = true) {
        let places = targets.indices.filter { targets[$0].type == .working }
        guard !places.isEmpty else { return }
        let attempts = past.compactMap(Attempt.init)
        guard let last = attempts.first else {
            if rule.kind.usesRange, targets.allSatisfy({ $0.type != .working || $0.reps != nil }) {
                for place in places { targets[place].reps = rule.lowReps }
                reason = "Start with \(rule.lowReps) reps and work up to \(rule.highReps)"
            }
            return
        }
        if rule.kind == .time { return addTime(rule, last, attempts, places) }
        guard targets[places[0]].reps != nil else { return } // counted in time or distance

        let low = rule.lowReps, high = max(rule.highReps, low), reps = last.reps, least = reps.min() ?? 0
        let isComplete = last.done.count >= last.planned.count
        let same = Set(reps).count == 1 ? "\(reps.count) × \(least)" : reps.map(String.init).joined(separator: ", ")

        // Three misses in a row at one weight.
        let misses = attempts.prefix { !$0.hitReps && $0.top == last.top }.count
        if let top = last.top, top.hundredths > 0, misses >= ProgressionRule.missesForStall {
            keepWeights(of: last, in: places) { setup.lighter($0, byPercent: rule.deloadPercent) }
            if rule.kind.usesRange { for place in places { targets[place].reps = low } }
            reason = "−\(rule.deloadPercent)%: \(misses) misses in a row at \(top.text) \(top.unit.rawValue)"
            return
        }

        switch rule.kind {
        case .linear, .greyskull:
            guard last.hitReps else {
                keepWeights(of: last, in: places) { $0 }
                reason = "Same weight: you did \(same) last time"
                break
            }
            let final = last.planned.last, goal = final?.reps ?? 0
            let extra = final.flatMap { planned in last.done.first { $0.id == planned.id } }.map(Attempt.reps) ?? 0
            let isDouble = rule.kind == .greyskull && goal > 0 && extra >= goal * 2
            addWeight(rule, times: isDouble ? 2 : 1, last, places, setup, because: rule.kind == .linear ? "you hit \(same) last time" : "\(extra) reps on the last set, and \(goal) was the target")
        case .double, .triple:
            // A set below the target keeps it. Otherwise one more rep, up to the top.
            func setReps(_ count: Int) { for place in places { targets[place].reps = count } }
            keepWeights(of: last, in: places) { $0 }
            if !isComplete || (least < high && !last.hitReps) {
                let goal = min(max(last.planned.compactMap(\.reps).max() ?? low, low), high)
                setReps(goal)
                keepSets(last.planned.count, rule, canAddSets)
                reason = "Same target: you did \(same) last time"
            } else if least < high {
                let goal = max(least + 1, low)
                setReps(goal)
                keepSets(last.planned.count, rule, canAddSets)
                reason = goal == low ? "Start with \(low) reps and work up to \(high)" : "+1 rep: you hit \(same) last time"
            } else if rule.kind == .triple, canAddSets, last.planned.count < rule.mostSets {
                setReps(low)
                keepSets(last.planned.count + 1, rule, canAddSets)
                reason = "+1 set: you hit \(same) last time"
            } else {
                setReps(low)
                addWeight(rule, times: 1, last, places, setup, because: "you hit \(same) last time")
            }
        case .time: break
        }
    }

    private mutating func addTime(_ rule: ProgressionRule, _ last: Attempt, _ attempts: [Attempt], _ places: [Int]) {
        guard targets[places[0]].seconds != nil else { return }
        let planned = last.planned.compactMap(\.seconds).min() ?? 0, held = last.done.compactMap(\.seconds).min() ?? 0
        guard planned > 0 else { return }
        let misses = attempts.prefix { !$0.hitTime && $0.planned.compactMap(\.seconds).min() == planned }.count
        let next: Int
        if last.hitTime {
            next = max(planned, held) + rule.stepSeconds
            reason = "+\(next - planned) s: you held \(durationText(held)) last time"
        } else if misses >= ProgressionRule.missesForStall {
            next = max(5, planned * (100 - rule.deloadPercent) / 100 / 5 * 5)
            reason = "−\(planned - next) s: \(misses) misses in a row at \(durationText(planned))"
        } else {
            next = planned
            reason = "Same time: you held \(durationText(held)) last time"
        }
        for place in places { targets[place].seconds = next }
        keepWeights(of: last, in: places) { $0 }
    }

    private mutating func addWeight(_ rule: ProgressionRule, times: Int, _ last: Attempt, _ places: [Int], _ setup: LoadSetup, because why: String) {
        guard let top = last.top else {
            reason = "Add weight if you can: \(why)"
            return
        }
        let step = rule.step(in: top.unit), wanted = Weight(hundredths: step.hundredths * times, unit: top.unit)
        let next = setup.heavier(top, by: wanted), added = next.hundredths - top.hundredths
        guard added > 0 else {
            keepWeights(of: last, in: places) { $0 }
            reason = "Same weight: this is the heaviest one here"
            return
        }
        keepWeights(of: last, in: places) { setup.heavier($0, by: wanted) }
        reason = "+\(Weight(hundredths: added, unit: top.unit).text) \(top.unit.rawValue): \(why)"
    }

    /// Set by set, so a pyramid stays a pyramid. New sets take the last one's weight.
    private mutating func keepWeights(of last: Attempt, in places: [Int], _ change: (Weight) -> Weight) {
        let loads = last.done.map { $0.load?.selected }
        for (index, place) in places.enumerated() {
            guard let load = index < loads.count ? loads[index] : loads.last ?? nil else { continue }
            targets[place].load = change(load)
        }
    }

    /// Only the triple rule changes how many sets there are.
    private mutating func keepSets(_ count: Int, _ rule: ProgressionRule, _ canAddSets: Bool) {
        guard rule.kind == .triple, canAddSets else { return }
        while targets.count(where: { $0.type == .working }) < min(count, rule.mostSets), let place = targets.lastIndex(where: { $0.type == .working }) {
            var next = targets[place]
            next.id = UUID()
            targets.insert(next, at: place + 1)
        }
    }
}

extension LoadSetup {
    /// The smallest change that can be loaded here.
    private var smallestStep: Int {
        guard kind == .barbell || usesPlates else { return 1 }
        return max(1, (plates.min() ?? step) * loading.count)
    }

    /// At least `step` more, as long as this gym has it.
    func heavier(_ now: Weight, by step: Weight) -> Weight {
        let more = step.converted(to: now.unit).hundredths
        if let choices, choices.unit == now.unit, !usesPlates {
            let next = choices.sizes.first { $0 >= now.hundredths + more } ?? choices.sizes.last ?? now.hundredths
            return Weight(hundredths: max(now.hundredths, next), unit: now.unit)
        }
        let size = now.unit == unit ? smallestStep : 1
        return Weight(hundredths: now.hundredths + (more + size - 1) / size * size, unit: now.unit)
    }

    func lighter(_ now: Weight, byPercent percent: Int) -> Weight {
        let wanted = now.hundredths * (100 - percent) / 100
        if let choices, choices.unit == now.unit, !usesPlates { return Weight(hundredths: min(now.hundredths, choices.fitting(wanted)), unit: now.unit) }
        let size = max(now.unit == unit ? smallestStep : 1, now.unit == .lb ? 500 : 250)
        return Weight(hundredths: now.hundredths - (now.hundredths - wanted + size - 1) / size * size, unit: now.unit)
    }
}

extension Session {
    /// Whether what happened in `other` says something about this plan: the same
    /// workout, or one that plans the same reps, such as squats on day A and B.
    private func compares(_ exercise: SessionExercise, with old: SessionExercise, in other: Session) -> Bool {
        if workoutId != nil, other.workoutId == workoutId { return true }
        func plan(_ exercise: SessionExercise) -> [Int?] { exercise.targets.filter { $0.type == .working }.map { $0.reps ?? $0.seconds } }
        return plan(exercise) == plan(old)
    }

    /// Works out today's targets of every exercise that has a rule. `past` is
    /// newest first. Intervals and circuits have clocks, not weights to add.
    public mutating func progress(rules: [UUID: ProgressionRule], past: [Session], setup: (SessionExercise) -> LoadSetup) {
        guard !rules.isEmpty else { return }
        let planned = self
        var seen: [UUID: Int] = [:]
        for block in blocks.indices where !blocks[block].type.isInterval {
            for index in blocks[block].exercises.indices {
                let exercise = blocks[block].exercises[index]
                guard let id = exercise.exerciseId, let rule = rules[id] else { continue }
                // The second time in one workout compares with the second time.
                let place = seen[id, default: 0]
                seen[id] = place + 1
                let earlier = past.compactMap { session -> SessionExercise? in
                    let all = session.blocks.flatMap(\.exercises).filter { $0.exerciseId == id }
                    guard all.indices.contains(place), all[place].equipmentId == exercise.equipmentId else { return nil }
                    return planned.compares(exercise, with: all[place], in: session) ? all[place] : nil
                }
                blocks[block].exercises[index].progress(by: rule, past: earlier, setup: setup(exercise), canAddSets: !blocks[block].type.usesRounds)
            }
        }
    }
}
