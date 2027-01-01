import Foundation

/// A routine, a program or one workout in a small file for another FLEX user (S43). It holds
/// no weights, gyms, machines, dates or history, because those are personal.
public struct PlanFile: Codable, Equatable, Sendable {
    public static let currentVersion = 4
    /// Version 2 added workout types, and version 4 a workout by itself. Older files still open.
    public static let fileExtension = "flexplan"
    /// A plan is a few kilobytes. Anything much larger is something else.
    public static let largestFile = 5_000_000

    public var format = "flex-plan"
    /// Only as new as it needs to be, so an older FLEX opens what it can.
    public var formatVersion = 3
    public var program: Program?
    public var routines: [Routine]
    public var workouts: [Workout]
    /// Every exercise in the plan, so the user's own ones travel too.
    public var exercises: [Exercise]

    public enum ReadError: Error, Equatable {
        case notAPlan, tooLarge
        /// The file comes from a later version of FLEX.
        case tooNew
    }

    public init(_ routine: Routine, workouts: [Workout], exercises: [Exercise]) {
        self.init(program: nil, routines: [routine], workouts: workouts, exercises: exercises)
    }

    public init(_ program: Program, routines: [Routine], workouts: [Workout], exercises: [Exercise]) {
        let used = Set(program.phases.flatMap(\.weeks).compactMap(\.routineId))
        self.init(program: program, routines: routines.filter { used.contains($0.id) }, workouts: workouts, exercises: exercises)
    }

    /// One workout by itself (S66).
    public init(_ workout: Workout, exercises: [Exercise]) {
        self.init(program: nil, routines: [], workouts: [workout], exercises: exercises)
        formatVersion = 4
    }

    private init(program: Program?, routines: [Routine], workouts: [Workout], exercises: [Exercise]) {
        let workoutIds = Set(routines.flatMap(\.workoutIds)), used = routines.isEmpty && program == nil ? workouts : workouts.filter { workoutIds.contains($0.id) }
        let planned = used.flatMap(\.blocks).flatMap(\.exercises)
        let ids = Set(planned.map(\.exerciseId) + planned.compactMap(\.backupExerciseId))
        (self.program, self.routines, self.workouts) = (program, routines, used)
        self.exercises = exercises.filter { ids.contains($0.id) }
        clean()
    }

    public var name: String { program?.name ?? routines.first?.name ?? workouts.first?.name ?? "" }

    public func encoded() throws -> Data { try FlexJSON.encode(self) }

    /// The file may come from anyone, so nothing in it is trusted.
    public init(data: Data) throws {
        struct Header: Decodable { var format: String, formatVersion: Int }
        guard data.count <= Self.largestFile else { throw ReadError.tooLarge }
        guard let header = try? FlexJSON.decode(Header.self, from: data), header.format == "flex-plan", header.formatVersion >= 1 else { throw ReadError.notAPlan }
        guard header.formatVersion <= Self.currentVersion else { throw ReadError.tooNew }
        guard let plan = try? FlexJSON.decode(PlanFile.self, from: data) else { throw ReadError.notAPlan }
        self = plan
        guard !routines.isEmpty || (program == nil && workouts.count == 1), routines.count <= 100, workouts.count <= 300, exercises.count <= 1_000,
              routines.allSatisfy({ $0.days.count <= 60 }), workouts.allSatisfy({ $0.blocks.count <= 60 && $0.blocks.allSatisfy { $0.exercises.count <= 60 && $0.exercises.allSatisfy { $0.targets.count <= 100 } } }),
              (program?.phases.flatMap(\.weeks).count ?? 0) <= 520,
              Set(routines.map(\.id)).count == routines.count, Set(workouts.map(\.id)).count == workouts.count, Set(exercises.map(\.id)).count == exercises.count
        else { throw ReadError.notAPlan }
        clean()
    }

    /// Takes out what is personal, and what could harm the next reader.
    private mutating func clean() {
        if var plan = program {
            (plan.isActive, plan.startDate, plan.targetDate, plan.sourcePreset) = (false, nil, nil, nil)
            (plan.createdBy, plan.visibility, plan.receivedAt) = (.user, .onlyMe, nil)
            (plan.name, plan.details) = (Self.line(plan.name), Self.paragraph(plan.details))
            program = plan
        }
        for index in routines.indices {
            (routines[index].isActive, routines[index].receivedAt) = (false, nil)
            (routines[index].sourcePreset, routines[index].isAdjusted, routines[index].createdBy, routines[index].visibility) = (nil, false, .user, .onlyMe)
            (routines[index].name, routines[index].details) = (Self.line(routines[index].name), Self.paragraph(routines[index].details))
            routines[index].rotation = routines[index].rotation.map { min(max($0, 1), 14) }
            routines[index].progression = routines[index].progression?.sane
            routines[index].days.removeAll { !(1...7).contains($0.weekday) }
        }
        for index in workouts.indices {
            (workouts[index].createdBy, workouts[index].visibility, workouts[index].gymId) = (.user, .onlyMe, nil)
            (workouts[index].favoritedAt, workouts[index].receivedAt) = (nil, nil)
            (workouts[index].name, workouts[index].notes) = (Self.line(workouts[index].name), Self.paragraph(workouts[index].notes))
            for block in workouts[index].blocks.indices {
                workouts[index].blocks[block].rounds = min(max(workouts[index].blocks[block].rounds, 1), 100)
                workouts[index].blocks[block].workSeconds = Self.time(workouts[index].blocks[block].workSeconds)
                workouts[index].blocks[block].restSeconds = Self.time(workouts[index].blocks[block].restSeconds)
                workouts[index].blocks[block].breakSeconds = Self.time(workouts[index].blocks[block].breakSeconds)
                workouts[index].blocks[block].options.roundRestSeconds = Self.time(workouts[index].blocks[block].options.roundRestSeconds)
                workouts[index].blocks[block].options.warmUpSeconds = Self.time(workouts[index].blocks[block].options.warmUpSeconds)
                workouts[index].blocks[block].options.coolDownSeconds = Self.time(workouts[index].blocks[block].options.coolDownSeconds)
                workouts[index].blocks[block].options.startDelaySeconds = Self.time(workouts[index].blocks[block].options.startDelaySeconds)
                for exercise in workouts[index].blocks[block].exercises.indices {
                    workouts[index].blocks[block].exercises[exercise].equipmentId = nil
                    workouts[index].blocks[block].exercises[exercise].goal = Self.line(workouts[index].blocks[block].exercises[exercise].goal)
                    workouts[index].blocks[block].exercises[exercise].targets = workouts[index].blocks[block].exercises[exercise].targets.map(Self.target)
                }
            }
        }
        for index in exercises.indices {
            exercises[index].name = Self.line(exercises[index].name)
            exercises[index].notes = exercises[index].notes.map(Self.paragraph)
            (exercises[index].equipmentId, exercises[index].archivedAt, exercises[index].alternates) = (nil, nil, [])
            exercises[index].bookmarkedAt = nil
            exercises[index].bar?.weight = nil
            exercises[index].progression = exercises[index].progression?.sane
            var seen: Set<Muscle> = []
            exercises[index].muscles.removeAll { !seen.insert($0.muscle).inserted }
        }
    }

    private static func target(_ target: SetTarget) -> SetTarget {
        var target = target
        target.load = nil
        target.reps = target.reps.map { min(max($0, 1), 1_000) }
        target.seconds = target.seconds.map { min(max($0, 1), 86_400) }
        target.meters = target.meters.map { $0.isFinite ? min(max($0, 1), 1_000_000) : 1 }
        target.calories = target.calories.map { min(max($0, 1), 10_000) }
        target.watts = target.watts.map { min(max($0, 1), 5_000) }
        target.easyWatts = target.easyWatts.map { min(max($0, 1), 5_000) }
        target.sides = target.sides == 2 && target.seconds != nil ? 2 : nil
        target.rpe = target.rpe.map { $0.isFinite ? min(max($0, 1), 10) : 10 }
        target.restSeconds = time(target.restSeconds)
        return target
    }

    private static func time(_ seconds: Int?) -> Int? { seconds.map { min(max($0, 0), 86_400) } }

    /// One line, without characters that hide or turn text around.
    private static func line(_ text: String) -> String {
        String(paragraph(text).split(whereSeparator: \.isNewline).joined(separator: " ").prefix(200))
    }

    private static func paragraph(_ text: String) -> String {
        let kept = text.unicodeScalars.filter { scalar in
            scalar == "\n" || scalar == "\u{200D}" || ![.control, .format, .surrogate, .privateUse, .unassigned].contains(scalar.properties.generalCategory)
        }
        return String(String(String.UnicodeScalarView(kept)).trimmingCharacters(in: .whitespacesAndNewlines).prefix(4_000))
    }
}

extension ProgressionRule {
    /// Within what the picker allows.
    var sane: ProgressionRule {
        var rule = self
        rule.step = step.map { Weight(hundredths: min(max($0.hundredths, 1), 100_000), unit: $0.unit) }
        rule.lowReps = min(max(lowReps, 1), 50)
        rule.highReps = min(max(highReps, rule.lowReps), 50)
        rule.mostSets = min(max(mostSets, 1), 10)
        rule.stepSeconds = min(max(stepSeconds, 1), 600)
        rule.deloadPercent = min(max(deloadPercent, 5), 30)
        return rule
    }
}

// MARK: Adding it

extension PlanFile {
    /// What goes into the database, with new ids everywhere.
    public struct Copies: Equatable, Sendable {
        public var program: Program?
        public var routines: [Routine] = []
        public var workouts: [Workout] = []
        /// Exercises this iPhone does not have.
        public var exercises: [Exercise] = []

        public init(program: Program? = nil, routines: [Routine] = [], workouts: [Workout] = [], exercises: [Exercise] = []) {
            (self.program, self.routines, self.workouts, self.exercises) = (program, routines, workouts, exercises)
        }
    }

    /// Exercises of the plan that are not in `library`, by id or by name.
    public func newExercises(for library: [Exercise]) -> [Exercise] { matched(with: library).new }

    private func matched(with library: [Exercise]) -> (ids: [UUID: UUID], new: [Exercise]) {
        let known = Set(library.map(\.id)), matcher = ExerciseMatcher(library)
        var ids: [UUID: UUID] = [:], new: [Exercise] = []
        for exercise in exercises {
            if known.contains(exercise.id) {
                ids[exercise.id] = exercise.id
            } else if let same = matcher.match(exercise.name) {
                ids[exercise.id] = same.id
            } else {
                var own = exercise
                if own.name.isEmpty { own.name = "Exercise" }
                own.createdBy = .user
                own.dropUnusedGear()
                ids[own.id] = own.id
                new.append(own)
            }
        }
        return (ids, new)
    }

    public func copies(library: [Exercise], takenRoutines: Set<String>, takenPrograms: Set<String>, now: Date = .now) -> Copies {
        let (ids, new) = matched(with: library)
        var copies = Copies(exercises: new), workoutIds: [UUID: UUID] = [:], routineIds: [UUID: UUID] = [:], taken = takenRoutines
        copies.workouts = workouts.map { workout in
            var copy = workout.copied()
            copy.receivedAt = now
            if copy.name.isEmpty { copy.name = "Workout" }
            for block in copy.blocks.indices {
                // An exercise that is not in the file has no name to show.
                copy.blocks[block].exercises = copy.blocks[block].exercises.compactMap { planned in
                    guard let id = ids[planned.exerciseId] else { return nil }
                    var planned = planned
                    planned.exerciseId = id
                    planned.backupExerciseId = planned.backupExerciseId.flatMap { ids[$0] }
                    return planned
                }
            }
            copy.blocks.removeAll(where: \.exercises.isEmpty)
            workoutIds[workout.id] = copy.id
            return copy
        }
        copies.routines = routines.map { routine in
            var copy = routine
            (copy.id, copy.receivedAt) = (UUID(), now)
            copy.name = Routine.freeName(routine.name.isEmpty ? "Routine" : routine.name, taken: taken)
            taken.insert(copy.name)
            copy.days = routine.days.compactMap { day in
                guard let old = day.workoutId else { return RoutineDay(weekday: day.weekday, workoutId: nil) }
                return workoutIds[old].map { RoutineDay(weekday: day.weekday, workoutId: $0) }
            }
            routineIds[routine.id] = copy.id
            return copy
        }
        if var plan = program {
            (plan.id, plan.receivedAt) = (UUID(), now)
            plan.name = Routine.freeName(plan.name.isEmpty ? "Program" : plan.name, taken: takenPrograms)
            plan.phases = plan.phases.map { phase in
                ProgramPhase(type: phase.type, weeks: phase.weeks.map { ProgramWeek(number: $0.number, routineId: $0.routineId.flatMap { routineIds[$0] }) })
            }
            copies.program = plan
        }
        return copies
    }
}

// MARK: On paper

/// One line of the printed plan.
public struct PlanLine: Equatable, Sendable {
    public enum Style: Sendable { case title, heading, name, text }

    public var style: Style
    public var text: String
    /// On the right, such as "3 × 8".
    public var value: String

    public init(_ style: Style, _ text: String, _ value: String = "") {
        self.style = style
        self.text = text
        self.value = value
    }
}

extension PlanFile {
    /// Everything on the printed page, in order.
    public func lines(weekdays: [String]) -> [PlanLine] {
        let names = Dictionary(exercises.map { ($0.id, $0.name) }) { first, _ in first }
        let known = Dictionary(workouts.map { ($0.id, $0) }) { first, _ in first }
        var lines = [PlanLine(.title, name)]
        let details = program?.details ?? routines.first?.details ?? ""
        if !details.isEmpty { lines.append(PlanLine(.text, details)) }
        if let program {
            let routineNames = Dictionary(routines.map { ($0.id, $0.name) }) { first, _ in first }
            lines.append(PlanLine(.heading, "Weeks"))
            for (index, week) in program.phases.flatMap({ phase in phase.weeks.map { (phase.type, $0) } }).enumerated() {
                let phase = week.0.title.map { " · \($0)" } ?? ""
                lines.append(PlanLine(.name, "Week \(index + 1)\(phase)", week.1.routineId.flatMap { routineNames[$0] } ?? "Rest"))
            }
        }
        for routine in routines {
            lines.append(PlanLine(.heading, program == nil ? (routine.rotation == nil ? "Week" : "Order") : routine.name))
            for (index, day) in routine.days.enumerated() {
                let when = routine.rotation == nil && weekdays.count == 7 ? weekdays[day.weekday - 1] : "\(index + 1)"
                lines.append(PlanLine(.name, when, day.workoutId.map { known[$0]?.name ?? "Workout" } ?? "Active rest"))
            }
        }
        for workout in workouts {
            if !routines.isEmpty { lines.append(PlanLine(.heading, workout.name)) } // alone, its name is the title
            for (index, block) in workout.blocks.enumerated() {
                if index > 0, let pause = workout.blocks[index - 1].breakSeconds { lines.append(PlanLine(.text, pause > 0 ? "\(durationText(pause)) break" : "No break")) }
                if block.type != .straight { lines.append(PlanLine(.text, block.type.title)) }
                for exercise in block.exercises {
                    let rest = block.restSeconds.map { ", rest \(durationText($0))" } ?? ""
                    lines.append(PlanLine(.name, names[exercise.exerciseId] ?? "Exercise", exercise.summary + rest))
                    if !exercise.goal.isEmpty { lines.append(PlanLine(.text, exercise.goal)) }
                }
            }
            if !workout.notes.isEmpty { lines.append(PlanLine(.text, workout.notes)) }
        }
        return lines
    }
}
