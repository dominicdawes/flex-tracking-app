import Foundation

/// The app that a file came from (S8).
public enum OldApp: String, Codable, CaseIterable, Sendable {
    case hevy, strong, fitNotes, fitbod, other

    public var title: String {
        switch self {
        case .hevy: "Hevy"
        case .strong: "Strong"
        case .fitNotes: "FitNotes"
        case .fitbod: "Fitbod"
        case .other: "Another app"
        }
    }

    /// How to get the file out of it.
    public var help: String {
        switch self {
        case .hevy: "In Hevy, open Profile > Settings > Export & Import Data > Export Data, then Export Workouts."
        case .strong: "In Strong, open Settings, then Export Strong Data."
        case .fitNotes: "In FitNotes, open Settings, then export your workout data as a spreadsheet."
        case .fitbod: "In Fitbod, open your profile's settings, then export your workout data."
        case .other: "Any CSV file with a header works, if it has a date, an exercise, and a weight or reps. Name the columns Date, Workout, Exercise, Weight, Weight unit, Reps, Seconds and Notes."
        }
    }
}

/// The workouts in another app's file, before anything is saved (S8).
public struct HistoryImport: Sendable {
    public enum ReadError: Error, Equatable {
        case notATable
        case missing([String])
        /// The line of the file that makes no sense.
        case badRow(Int)
        case empty
    }

    struct OldSet: Sendable {
        var type: SetType
        var weight: Double?
        /// Nil when the file does not say.
        var unit: WeightUnit?
        var reps: Int?
        var seconds: Int?
        var meters: Double?
        var calories: Int?
        var watts: Int?
        /// Kilometers or miles, whichever goes with the unit the user picks.
        var distance: Double?
        var rpe: Double?
        var note: String
    }

    struct OldExercise: Sendable {
        var name: String
        var superset: String?
        var note = ""
        var sets: [OldSet] = []
    }

    struct OldWorkout: Sendable {
        /// The date as it is in the file, so the same workout gets the same ID each time.
        var key: String
        var name: String
        var start: Date
        var seconds: Double?
        var note = ""
        var exercises: [OldExercise] = []
    }

    public let app: OldApp
    /// Oldest first.
    let workouts: [OldWorkout]
    /// The weights have no unit, so the user has to say.
    public let needsUnit: Bool
    /// Every exercise name with its number of sets, most used first.
    public let names: [(name: String, sets: Int)]
    private let timeZone: TimeZone

    public var count: Int { workouts.count }
    public var setCount: Int { names.reduce(0) { $0 + $1.sets } }
    public var first: LocalDay { LocalDay(workouts[0].start, in: timeZone) }
    public var last: LocalDay { LocalDay(workouts[workouts.count - 1].start, in: timeZone) }

    // MARK: Reading

    private enum Field: CaseIterable {
        case date, clock, end, minutes, duration, workout, exercise, order, type, warmUp, weight, pounds, kilograms, unit, reps
        case distance, meters, kilometers, miles, distanceUnit, seconds, note, exerciseNote, workoutNote, rpe, superset
        /// FLEX's own.
        case calories, watts

        /// Lowercase, with only letters and digits.
        var names: [String] {
            switch self {
            case .date: ["date", "starttime", "workoutdate", "day"]
            case .clock: ["start", "time24"]
            case .end: ["endtime"]
            case .minutes: ["minutes"]
            case .duration: ["workoutduration", "duration"]
            case .workout: ["workoutname", "title", "workout", "routine"]
            case .exercise: ["exercisename", "exercisetitle", "exercise"]
            case .order: ["setorder"]
            case .type: ["settype"]
            case .warmUp: ["iswarmup", "warmup"]
            case .weight: ["weight"]
            case .pounds: ["weightlbs", "weightlb"]
            case .kilograms: ["weightkg", "weightkgs"]
            case .unit: ["weightunit", "unit"]
            case .reps: ["reps", "repetitions"]
            case .distance: ["distance"]
            case .meters: ["distancem", "meters", "distancemeters"]
            case .kilometers: ["distancekm"]
            case .miles: ["distancemiles"]
            case .distanceUnit: ["distanceunit"]
            case .seconds: ["seconds", "durationseconds", "durations", "time"]
            case .note: ["notes", "note", "comment", "setnote"]
            case .exerciseNote: ["exercisenotes"]
            case .workoutNote: ["workoutnotes", "workoutnote", "description"]
            case .rpe: ["rpe"]
            case .superset: ["supersetid"]
            case .calories: ["calories"]
            case .watts: ["watts"]
            }
        }
    }

    public init(_ data: Data, timeZone: TimeZone = .current, isDayFirst: Bool = false) throws {
        let table = try OldTable(data)
        let header = table.header.map { $0.lowercased().filter { $0.isLetter || $0.isNumber } }
        var columns: [Field: Int] = [:]
        for field in Field.allCases {
            columns[field] = field.names.lazy.compactMap { header.firstIndex(of: $0) }.first
        }
        var missing: [String] = []
        if columns[.date] == nil { missing.append("date") }
        if columns[.exercise] == nil { missing.append("exercise") }
        if [Field.weight, .pounds, .kilograms, .reps, .seconds].allSatisfy({ columns[$0] == nil }) { missing.append("weight or reps") }
        guard missing.isEmpty, let dateColumn = columns[.date], columns[.exercise] != nil else { throw ReadError.missing(missing) }

        self.timeZone = timeZone
        app = if columns[.superset] != nil || header.contains("exercisetitle") { .hevy }
            else if columns[.order] != nil, columns[.workout] != nil { .strong }
            else if header.contains("multiplier"), columns[.warmUp] != nil { .fitbod }
            else if header.contains("category"), columns[.workout] == nil { .fitNotes }
            else { .other }

        var dates = OldDates(table.rows.map { $0.cells[dateColumn] }, timeZone: timeZone, isDayFirst: isDayFirst)
        var workouts: [OldWorkout] = [], places: [String: Int] = [:], needsUnit = false
        for (line, cells) in table.rows {
            func text(_ field: Field) -> String { columns[field].map { cells[$0].trimmingCharacters(in: .whitespacesAndNewlines) } ?? "" }
            func number(_ field: Field) throws -> Double? {
                let text = text(field)
                if text.isEmpty { return nil }
                guard let value = Self.number(text) else { throw ReadError.badRow(line) }
                return value > 0 ? value : nil
            }
            let order = text(.order).lowercased(), exercise = Self.unguarded(text(.exercise))
            if order == "rest timer" { continue }
            guard var found = dates.read(cells[dateColumn]), !exercise.isEmpty else { throw ReadError.badRow(line) }
            if !found.hasTime, !text(.clock).isEmpty { // two columns
                guard let whole = dates.read("\(cells[dateColumn]) \(text(.clock))") else { throw ReadError.badRow(line) }
                found = whole
            }
            // Without a name, everything on one day is one workout.
            let name = Self.unguarded(text(.workout)), day = LocalDay(found.date, in: timeZone)
            let key = columns[.workout] == nil ? "\(day.number)" : "\(Int(found.date.timeIntervalSince1970))|\(name)"
            let place: Int
            if let known = places[key] { place = known } else {
                place = workouts.count
                places[key] = place
                var workout = OldWorkout(key: key, name: name.isEmpty ? "Workout" : name, start: found.date)
                if let end = dates.read(text(.end))?.date, end > found.date {
                    workout.seconds = end.timeIntervalSince(found.date)
                } else {
                    workout.seconds = try number(.minutes).map { $0 * 60 } ?? Self.seconds(text(.duration))
                }
                workouts.append(workout)
            }
            workouts[place].start = min(workouts[place].start, found.date)
            if workouts[place].note.isEmpty { workouts[place].note = Self.unguarded(text(.workoutNote)) }
            if !workouts[place].exercises.contains(where: { $0.name == exercise }) {
                workouts[place].exercises.append(OldExercise(name: exercise, superset: text(.superset).isEmpty ? nil : text(.superset), note: Self.unguarded(text(.exerciseNote))))
            }
            guard let index = workouts[place].exercises.firstIndex(where: { $0.name == exercise }) else { continue }
            if order == "note" { // Strong keeps a note on its own row
                workouts[place].exercises[index].note = Self.unguarded(text(.note))
                continue
            }

            var weight = try number(.weight), unit: WeightUnit?
            if weight != nil {
                switch text(.unit).lowercased() {
                case "kg", "kgs": unit = .kg
                case "lb", "lbs": unit = .lb
                default: needsUnit = true
                }
            } else if let kilograms = try number(.kilograms) {
                (weight, unit) = (kilograms, .kg)
            } else if let pounds = try number(.pounds) {
                (weight, unit) = (pounds, .lb)
            }
            var meters = try number(.meters), plainDistance: Double?
            if let kilometers = try number(.kilometers) { meters = kilometers * 1_000 } else if let miles = try number(.miles) { meters = miles * 1_609.344 }
            if let distance = try number(.distance) {
                switch text(.distanceUnit).lowercased() {
                case "km", "kilometers": meters = distance * 1_000
                case "mi", "miles": meters = distance * 1_609.344
                case "ft", "feet": meters = distance * 0.3048
                case "yd", "yards": meters = distance * 0.9144
                case "m", "meters": meters = distance
                default: (plainDistance, needsUnit) = (distance, true)
                }
            }
            let clock = text(.seconds)
            guard clock.isEmpty || Self.seconds(clock) != nil else { throw ReadError.badRow(line) }
            let set = OldSet(
                type: Self.type(text(.type), order: order, isWarmUp: ["true", "yes", "1"].contains(text(.warmUp).lowercased())), weight: weight, unit: unit,
                reps: try number(.reps).flatMap { $0 < 10_000 ? Int($0.rounded()) : nil }, seconds: Self.seconds(clock).flatMap { $0 > 0 ? Int($0.rounded()) : nil },
                meters: meters, calories: try number(.calories).flatMap { (1..<10_000).contains($0) ? Int($0) : nil },
                watts: try number(.watts).flatMap { (1..<10_000).contains($0) ? Int($0) : nil }, distance: plainDistance, rpe: try number(.rpe).flatMap { (1...10).contains($0) ? ($0 * 2).rounded() / 2 : nil }, note: Self.unguarded(text(.note))
            )
            guard (set.weight ?? 0) < 5_000 else { throw ReadError.badRow(line) }
            // A planned set that was never done.
            if set.weight == nil, set.reps == nil, set.seconds == nil, set.meters == nil, set.distance == nil, set.calories == nil { continue }
            workouts[place].exercises[index].sets.append(set)
        }
        for index in workouts.indices { workouts[index].exercises.removeAll { $0.sets.isEmpty } }
        self.workouts = workouts.filter { !$0.exercises.isEmpty }.sorted { ($0.start, $0.key) < ($1.start, $1.key) }
        self.needsUnit = needsUnit
        guard !self.workouts.isEmpty else { throw ReadError.empty }
        var counts: [String: Int] = [:]
        for exercise in self.workouts.flatMap(\.exercises) { counts[exercise.name, default: 0] += exercise.sets.count }
        names = counts.sorted { ($1.value, $0.key) < ($0.value, $1.key) }.map { ($0.key, $0.value) }
    }

    private static func type(_ text: String, order: String, isWarmUp: Bool) -> SetType {
        let type = text.lowercased().filter(\.isLetter)
        if isWarmUp || type == "warmup" || order == "w" { return .warmUp }
        if type == "dropset" || type == "drop" || order == "d" { return .drop }
        if type == "restpause" { return .restPause }
        return .working
    }

    /// "185", "7.93" or "7,93"
    static func number(_ text: String) -> Double? {
        let plain = text.contains(".") ? text.replacingOccurrences(of: ",", with: "") : text.replacingOccurrences(of: ",", with: ".")
        return Double(plain).flatMap { $0.isFinite ? $0 : nil }
    }

    /// "1h 43m", "38min", "0:01:30" or "90"
    static func seconds(_ text: String) -> Double? {
        if text.isEmpty { return nil }
        if text.contains(":") {
            let parts = text.split(separator: ":", omittingEmptySubsequences: false).map { Double($0) }
            guard (2...3).contains(parts.count), !parts.contains(where: { $0 == nil }) else { return nil }
            return parts.compactMap(\.self).reduce(0) { $0 * 60 + $1 }
        }
        if let plain = number(text) { return plain }
        var total = 0.0, digits = "", letter: Character?
        for character in text.lowercased() + " " {
            if character.isNumber || character == "." {
                if letter != nil { (digits, letter) = ("", nil) }
                digits.append(character)
            } else if character.isLetter, letter == nil {
                letter = character
                guard let value = Double(digits), let unit = ["h": 3_600.0, "m": 60, "s": 1][character] else { return nil }
                total += value * unit
            }
        }
        return letter == nil ? nil : total
    }

    /// FLEX's own spreadsheets put an apostrophe before text that looks like a formula.
    private static func unguarded(_ text: String) -> String {
        text.first == "'" && text.dropFirst().first.map { "=@+-".contains($0) } == true ? String(text.dropFirst()) : text
    }

    // MARK: Making sessions

    /// The sessions to save. The same file always makes the same IDs, so nothing
    /// is added twice. Every name needs an exercise in `exercises`.
    public func sessions(unit usual: WeightUnit, exercises: [String: Exercise]) -> [Session] {
        workouts.map { workout in
            let seed = "\(app.rawValue)|\(workout.key)", count = workout.exercises.reduce(0) { $0 + $1.sets.count }
            let length = min(max(workout.seconds ?? Double(count * 150), Double(count)), 86_400)
            var done = 0
            let made = workout.exercises.enumerated().map { index, old in
                let exercise = exercises[old.name]
                return (old.superset, SessionExercise(
                    id: Self.id("\(seed)|e\(index)"), exerciseId: exercise?.id, name: exercise?.name ?? old.name, muscles: exercise?.muscles ?? [], note: old.note,
                    sets: old.sets.enumerated().map { place, set in
                        done += 1
                        let time = workout.start + (length * Double(done) / Double(count)).rounded(.down)
                        return SetLog(
                            id: Self.id("\(seed)|e\(index)|s\(place)"), type: set.type,
                            load: set.weight.map { Load(Weight(hundredths: Int(($0 * 100).rounded()), unit: set.unit ?? usual)) },
                            reps: set.reps, seconds: set.seconds, meters: set.meters ?? set.distance.map { $0 * (usual == .kg ? 1_000 : 1_609.344) },
                            calories: set.calories, watts: set.watts, rpe: set.rpe, completedAt: time, note: set.note
                        )
                    }
                ))
            }
            // Neighbours in the same superset share a block.
            var blocks: [SessionBlock] = [], last: String?
            for (superset, exercise) in made {
                if let superset, superset == last { blocks[blocks.count - 1].exercises.append(exercise) } else {
                    blocks.append(SessionBlock(id: Self.id("\(seed)|b\(blocks.count)"), exercises: [exercise]))
                }
                last = superset
            }
            for index in blocks.indices where blocks[index].exercises.count > 1 {
                blocks[index].type = blocks[index].exercises.count == 2 ? .superset : blocks[index].exercises.count == 3 ? .triSet : .giantSet
                blocks[index].rounds = blocks[index].exercises.map(\.sets.count).max() ?? 1
            }
            return Session(
                id: Self.id(seed), name: workout.name, start: workout.start, end: workout.start + length.rounded(), timeZone: timeZone.identifier,
                notes: workout.note, blocks: blocks
            )
        }
    }

    /// Made up, for screenshots and UI tests.
    public static let sample = """
        Date,Workout Name,Duration,Exercise Name,Set Order,Weight,Reps,Distance,Seconds,Notes,Workout Notes,RPE
        2024-03-04 17:30:00,"Upper",58m,"Bench Press (Barbell)",W,95,10,0,0,"","",
        2024-03-04 17:30:00,"Upper",58m,"Bench Press (Barbell)",1,155,8,0,0,"","",8
        2024-03-04 17:30:00,"Upper",58m,"Bench Press (Barbell)",2,155,7,0,0,"","",9
        2024-03-04 17:30:00,"Upper",58m,"Lat Pulldown (Cable)",1,120,10,0,0,"","",
        2024-03-04 17:30:00,"Upper",58m,"Grant Row (Cable)",1,90,12,0,0,"","",
        2024-03-06 17:45:00,"Lower",1h 5m,"Squat (Barbell)",1,205,5,0,0,"","",8
        2024-03-06 17:45:00,"Lower",1h 5m,"Squat (Barbell)",2,205,5,0,0,"","",8.5
        2024-03-06 17:45:00,"Lower",1h 5m,"Pendulum Squat",1,140,10,0,0,"","",
        2024-03-06 17:45:00,"Lower",1h 5m,"Running (Treadmill)",1,0,0,1.5,720,"","",
        """

    /// The same text always gives the same ID.
    static func id(_ text: String) -> UUID {
        func hash(_ start: UInt64) -> UInt64 {
            var value = text.utf8.reduce(start) { ($0 ^ UInt64($1)) &* 0x100_0000_01B3 } // FNV-1a
            value = (value ^ (value >> 33)) &* 0xFF51_AFD7_ED55_8CCD
            return value ^ (value >> 33)
        }
        let halves = [hash(0xCBF2_9CE4_8422_2325), hash(0x9E37_79B9_7F4A_7C15)]
        var bytes = halves.flatMap { half in (0..<8).map { UInt8(truncatingIfNeeded: half >> (56 - $0 * 8)) } }
        bytes[6] = bytes[6] & 0x0F | 0x80 // version 8: made from other data
        bytes[8] = bytes[8] & 0x3F | 0x80
        return bytes.withUnsafeBytes { UUID(uuid: $0.loadUnaligned(as: uuid_t.self)) }
    }
}
