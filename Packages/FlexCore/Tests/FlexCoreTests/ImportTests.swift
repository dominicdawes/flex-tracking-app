import Foundation
import Testing
@testable import FlexCore

private func localDay(_ year: Int, _ month: Int, _ day: Int) -> LocalDay {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = .gmt
    return LocalDay(calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12))!, in: .gmt)
}

private let utc = TimeZone.gmt
private func read(_ text: String, isDayFirst: Bool = false) throws -> HistoryImport { try HistoryImport(Data(text.utf8), timeZone: utc, isDayFirst: isDayFirst) }
private func made(_ text: String, unit: WeightUnit = .lb) throws -> [Session] { try read(text).sessions(unit: unit, exercises: [:]) }

private let strong = """
    Date,Workout Name,Duration,Exercise Name,Set Order,Weight,Reps,Distance,Seconds,Notes,Workout Notes,RPE
    2026-09-15 11:22:57,"Chest, triceps",1h 43m,"Bench Press (Barbell)",W,45.0,5,0,0,"","Slept ""badly"" again",
    2026-09-15 11:22:57,"Chest, triceps",1h 43m,"Bench Press (Barbell)",1,135.5,5.0,0,0,"","",8.5
    2026-09-15 11:22:57,"Chest, triceps",1h 43m,"Bench Press (Barbell)",Rest Timer,0,0,0,90,"","",
    2026-09-15 11:22:57,"Chest, triceps",1h 43m,"Bench Press (Barbell)",D,95,12,0,0,"","",
    2026-09-15 11:22:57,"Chest, triceps",1h 43m,"Running",1,0,0,2,600,"","",
    2026-09-16 09:00:00,"Legs",38min,"Squat (Barbell)",1,225,5,0,0,"","",
    """

@Test func readsAStrongExport() throws {
    let file = try read(strong)
    #expect(file.app == .strong && file.needsUnit && file.count == 2 && file.setCount == 5)
    #expect(file.names.map(\.name) == ["Bench Press (Barbell)", "Running", "Squat (Barbell)"])
    let sessions = file.sessions(unit: .lb, exercises: [:]), chest = sessions[0]
    #expect(chest.name == "Chest, triceps" && chest.notes == "Slept \"badly\" again" && chest.activeSeconds == 6_180)
    #expect(chest.allSets.map(\.type) == [.warmUp, .working, .drop, .working])
    #expect(chest.allSets[1].load == Load(Weight(hundredths: 13_550, unit: .lb)) && chest.allSets[1].reps == 5 && chest.allSets[1].rpe == 8.5)
    #expect(chest.allSets[3].meters == 2 * 1_609.344 && chest.allSets[3].seconds == 600 && chest.allSets[3].load == nil)
    #expect(chest.allSets.allSatisfy { $0.completedAt > chest.start && $0.completedAt <= chest.end! })
    #expect(file.sessions(unit: .kg, exercises: [:])[0].allSets[3].meters == 2_000)
}

@Test func readsAHevyExportWithSupersets() throws {
    let file = try read("""
        "title","start_time","end_time","description","exercise_title","superset_id","exercise_notes","set_index","set_type","weight_lbs","reps","distance_km","duration_seconds","rpe"
        "Full Body 1","8 Jun 2026, 20:13","8 Jun 2026, 21:22","","Squat (Barbell)",,"Deep",0,"warmup",45,5,,,
        "Full Body 1","8 Jun 2026, 20:13","8 Jun 2026, 21:22","","Squat (Barbell)",,"Deep",1,"failure",230,6,,,8
        "Full Body 1","8 Jun 2026, 20:13","8 Jun 2026, 21:22","","Curl",0,"",0,"normal",50,10,,,
        "Full Body 1","8 Jun 2026, 20:13","8 Jun 2026, 21:22","","Pushdown",0,"",0,"normal",60,10,,,
        "Full Body 1","8 Jun 2026, 20:13","8 Jun 2026, 21:22","","Curl",0,"",1,"dropset",40,10,,,
        "Full Body 1","8 Jun 2026, 20:13","8 Jun 2026, 21:22","","Plank",,"",0,"normal",,,,60,
        """)
    #expect(file.app == .hevy && !file.needsUnit)
    let session = file.sessions(unit: .kg, exercises: [:])[0]
    #expect(session.start == Date(timeIntervalSince1970: 1_780_949_580) && session.activeSeconds == 69 * 60)
    #expect(session.blocks.map(\.type) == [.straight, .superset, .straight] && session.blocks[1].exercises.map(\.sets.count) == [2, 1])
    #expect(session.blocks[0].exercises[0].note == "Deep" && session.allSets[1].load?.total.unit == .lb && session.allSets[1].type == .working)
}

@Test func readsAHevyExportInKilograms() throws {
    let file = try read("""
        "title","start_time","end_time","description","exercise_title","superset_id","exercise_notes","set_index","set_type","weight_kg","reps","distance_km","duration_seconds","rpe"
        "Push","9 Jun 2026, 07:05","9 Jun 2026, 08:00","Slept well","Bench Press (Barbell)",,"",0,"normal",82.5,5,,,9
        "Push","9 Jun 2026, 07:05","9 Jun 2026, 08:00","Slept well","Running",,"",0,"normal",,,2.5,900,
        """)
    #expect(file.app == .hevy && !file.needsUnit && file.count == 1)
    let session = file.sessions(unit: .lb, exercises: [:])[0], sets = session.allSets
    #expect(session.notes == "Slept well" && sets[0].load?.total == Weight(hundredths: 8_250, unit: .kg) && sets[0].rpe == 9)
    #expect(sets[1].load == nil && sets[1].meters == 2_500 && sets[1].seconds == 900)
}

/// Some files carry both units, with a zero in the one that was not used.
@Test func readsAHevyExportWithBothWeightColumns() throws {
    let file = try read("""
        title,start_time,end_time,description,exercise_title,superset_id,reps,weight_kg,weight_lbs,duration_seconds,distance_km,distance_miles,rpe,set_index,set_type
        Pull,2026-06-10T10:00:00Z,2026-06-10T11:00:00Z,,Row,,5,100,220.46,0,0,0,8,1,normal
        Pull,2026-06-10T10:00:00Z,2026-06-10T11:00:00Z,,Row,,5,0,185,0,0,0,8,2,normal
        """)
    let sets = file.sessions(unit: .kg, exercises: [:])[0].allSets
    #expect(file.app == .hevy && !file.needsUnit && sets.count == 2)
    #expect(abs((sets[0].load?.total.kilograms ?? 0) - 100) < 0.01 && abs((sets[1].load?.total.kilograms ?? 0) - 83.91) < 0.01)
}

@Test func readsFitbodFitNotesAndPlainFiles() throws {
    let fitbod = try read("""
        Date,Exercise,Reps,Weight(kg),Duration(s),Distance(m),Incline,Resistance,isWarmup,Note,multiplier
        2026-01-05 22:06:49 +0100,Dumbbell Front Raise, 5,7.937875915123695,0.0,0.0,0.0,0.0,true,, 2.0
        """)
    #expect(fitbod.app == .fitbod && !fitbod.needsUnit)
    let raise = fitbod.sessions(unit: .lb, exercises: [:])[0]
    #expect(raise.allSets[0].type == .warmUp && raise.allSets[0].load?.total == Weight(hundredths: 794, unit: .kg))
    #expect(raise.start == Date(timeIntervalSince1970: 1_767_647_209))

    let notes = try read("Date;Exercise;Category;Weight;Weight Unit;Reps;Distance;Distance Unit;Time\n2026-02-03;Row;Back;60,5;kgs;8;;;\n2026-02-03;Run;Cardio;;;;5;km;0:25:00\n")
    #expect(notes.app == .fitNotes && notes.count == 1 && !notes.needsUnit)
    let day = notes.sessions(unit: .lb, exercises: [:])[0]
    #expect(day.name == "Workout" && day.localDay == localDay(2026, 2, 3))
    #expect(day.allSets[0].load?.total.hundredths == 6_050 && day.allSets[1].meters == 5_000 && day.allSets[1].seconds == 1_500)
}

@Test func readsItsOwnSpreadsheet() throws {
    let start = Date(timeIntervalSince1970: 1_798_000_020)
    let session = Session(name: "=Push", start: start, end: start + 3_000, timeZone: "GMT", blocks: [SessionBlock(exercises: [
        SessionExercise(name: "Bench", sets: [SetLog(load: Load(Weight(hundredths: 18_550, unit: .lb)), reps: 5, completedAt: start + 60)]),
    ])])
    let again = try made(Spreadsheet.sets([session]))[0]
    #expect(again.name == "=Push" && again.start == start && again.activeSeconds == 3_000 && again.allSets[0].load?.total.hundredths == 18_550)
}

@Test func theSameFileMakesTheSameIds() throws {
    let first = try made(strong), second = try made(strong)
    #expect(first == second)
    let ids = first.map(\.id) + first.flatMap(\.blocks).map(\.id) + first.flatMap(\.blocks).flatMap(\.exercises).map(\.id) + first.flatMap(\.allSets).map(\.id)
    #expect(Set(ids).count == ids.count)
    // A newer export of the same app starts with the same workouts.
    #expect(try Set(made(strong + "\n2026-09-20 09:00:00,\"New\",38min,\"Squat (Barbell)\",1,225,5,0,0,\"\",\"\",").map(\.id)).isSuperset(of: first.map(\.id)))
}

@Test func aDamagedFileIsRefusedAsAWhole() {
    let head = "Date,Exercise,Weight,Reps\n2026-01-02,Row,100,5\n"
    #expect(throws: HistoryImport.ReadError.badRow(3)) { try read(head + "2026-01-03,Row,1o0,5") }
    #expect(throws: HistoryImport.ReadError.badRow(3)) { try read(head + "soon,Row,100,5") }
    #expect(throws: HistoryImport.ReadError.badRow(3)) { try read(head + "2026-02-31,Row,100,5") }
    #expect(throws: HistoryImport.ReadError.badRow(3)) { try read(head + "2026-01-03,\"Row,100,5") }
    #expect(throws: HistoryImport.ReadError.badRow(3)) { try read(head + "2026-01-03,Row,100,5,9") }
    #expect(throws: HistoryImport.ReadError.missing(["date"])) { try read("Exercise,Reps\nRow,5") }
    #expect(throws: HistoryImport.ReadError.empty) { try read("Date,Exercise,Reps\n2026-01-02,Row,0") }
    #expect(throws: HistoryImport.ReadError.notATable) { try read("hello") }
    #expect(throws: HistoryImport.ReadError.notATable) { try HistoryImport(Data([0, 1, 2, 0xFF])) }
}

@Test func datesFollowTheFileThenTheRegion() throws {
    func day(_ date: String, _ isDayFirst: Bool, more: String = "") throws -> LocalDay {
        try read("Date,Exercise,Reps\n\(date),Row,5\n\(more)", isDayFirst: isDayFirst).first
    }
    #expect(try day("3/4/2026", false) == localDay(2026, 3, 4))
    #expect(try day("3/4/2026", true) == localDay(2026, 4, 3))
    #expect(try day("3/4/2026", false, more: "25/4/2026,Row,5") == localDay(2026, 4, 3))
    #expect(try day("\"Dec 28, 2026, 5:10 PM\"", false) == localDay(2026, 12, 28))
    let evening = try made("Date,Exercise,Reps\n\"Dec 28, 2026, 5:10 PM\",Row,5")[0].start
    #expect(evening == Date(timeIntervalSince1970: 1_798_477_800))
    #expect(try made("Date,Exercise,Reps\n2026-12-28T17:10:00Z,Row,5")[0].start == evening)
}

@Test func matchesOnlyWhenEveryWordFits() {
    let library = ["Barbell Squat", "Side Lateral Raise", "Pushups", "Cable Crunch", "Barbell Bench Press - Medium Grip"].map { Exercise(name: $0) }
    let matcher = ExerciseMatcher(library, remembered: ["my squat": library[0].id])
    func name(_ text: String) -> String? { matcher.match(text)?.name }
    #expect(name("Squat (Barbell)") == "Barbell Squat" && name("Push Up") == "Pushups" && name("Crunch (Cable)") == "Cable Crunch")
    #expect(name("Bench Press (Barbell)") == "Barbell Bench Press - Medium Grip" && name("Lateral Raise (Dumbbell)") == "Side Lateral Raise")
    #expect(name("My Squat") == "Barbell Squat" && name("Squat (Smith Machine)") == nil && name("Grant Rows") == nil)
    #expect(matcher.close(to: "Squat (Smith Machine)").isEmpty == false || matcher.close(to: "Side Raise").first?.name == "Side Lateral Raise")
    #expect(ExerciseMatcher.newExercise("Grant Row (Cable)").defaultEquipment == .machine && ExerciseMatcher.newExercise("Curl (Dumbbell)").defaultEquipment == .dumbbell)
}

/// Ten years of training in one file.
@Test func readsABigFileQuickly() throws {
    var text = "Date,Workout Name,Duration,Exercise Name,Set Order,Weight,Reps,Distance,Seconds,Notes,Workout Notes,RPE\n"
    let clock = localDay(2016, 1, 1)
    for workout in 0..<2_500 {
        let day = (clock + workout).utcDate.formatted(.iso8601.year().month().day())
        for set in 0..<24 { text += "\(day) 10:00:00,\"Day\",1h,\"Exercise \(set / 4)\",\(set % 4 + 1),\(100 + set),5,0,0,\"\",\"\",\n" }
    }
    let start = Date(), file = try read(text), sessions = file.sessions(unit: .lb, exercises: [:])
    print("IMPORT: 60,000 sets in \(Date().timeIntervalSince(start)) s")
    #expect(sessions.count == 2_500 && sessions.flatMap(\.allSets).count == 60_000)
}
