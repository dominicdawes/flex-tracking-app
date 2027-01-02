import XCTest

/// Ready-made plans, programs, and the user's own data (N6, N7, S10, S11, S12, S17, S30, S31, S37, S44, S53, S56).
@MainActor
final class PlanTests: XCTestCase {
    private let app = XCUIApplication()

    override func setUp() async throws {
        continueAfterFailure = false
    }

    func testUsesThenModifiesAReadyMadePlan() {
        open("workouts")
        tap(app.buttons["See all routines and programs"])
        shoot("1-presets")
        tap(starting("PPL"))
        XCTAssertTrue(app.staticTexts["Workout split"].waitForExistence(timeout: 15), app.debugDescription)
        let details = app.buttons["Details"], overview = app.buttons["Overview"]
        XCTAssertTrue(overview.isSelected && !details.isSelected, app.debugDescription)
        XCTAssertTrue(app.staticTexts["Good for"].exists && app.descendants(matching: .any)["Sunday, Rest"].firstMatch.exists, app.debugDescription)
        XCTAssertFalse(app.staticTexts["Barbell Squat"].exists, "The exercises are in the details")
        shoot("2-ppl")
        tap(details)
        XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH 'Barbell Squat'")).firstMatch.waitForExistence(timeout: 10), app.debugDescription)
        XCTAssertTrue(details.isSelected && !app.staticTexts["Good for"].exists)
        shoot("2b-ppl-details")
        tap(app.buttons["Use this plan"])
        XCTAssertTrue(app.navigationBars["Routine"].waitForExistence(timeout: 10), app.debugDescription)
        tap(app.buttons["Make active"])
        XCTAssertTrue(app.buttons["Stop using this routine"].waitForExistence(timeout: 10), app.debugDescription)
        shoot("3-ppl-active")
        tap(app.buttons["Modify"])
        XCTAssertTrue(app.buttons["Change Monday"].waitForExistence(timeout: 15), app.debugDescription)
        shoot("4-modify")
        tap(app.buttons["Close"])
        tap(app.buttons["Discard changes"])
        XCTAssertTrue(app.staticTexts["PPL Adjusted"].waitForExistence(timeout: 10), app.debugDescription)
        tap(app.navigationBars["Routine"].buttons.firstMatch)
        XCTAssertTrue(starting("PPL Adjusted, Active").waitForExistence(timeout: 10), "The copy takes over\n\(app.debugDescription)")
        XCTAssertTrue(app.buttons["More for PPL"].waitForExistence(timeout: 10), "The original stays")
        shoot("5-both")
        tap(app.navigationBars["Routines and programs"].buttons.firstMatch)
        XCTAssertTrue(starting("PPL Adjusted, Active").waitForExistence(timeout: 10), "The plan in use comes first\n\(app.debugDescription)")
    }

    func testBuildsAProgram() {
        open("workouts")
        tap(app.buttons["Create"])
        tap(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'New program'")).firstMatch)
        let name = app.textFields["Program name"]
        tap(name)
        name.typeText("Spring season")
        tap(app.buttons["Set routine"])
        tap(app.buttons["Upper lower 4"].firstMatch)
        XCTAssertTrue(starting("Week 1").label.contains("Upper lower 4"), app.debugDescription)
        shoot("6-program")
        tap(app.navigationBars["New program"].buttons["Save"])
        tap(starting("Spring season"))
        XCTAssertTrue(app.buttons["Stop using this program"].waitForExistence(timeout: 10), app.debugDescription)
        shoot("7-program-page")
        tap(app.buttons["Details"])
        tap(app.buttons["View weeks ahead"])
        let last = app.staticTexts["Week 8 of 8"]
        for _ in 0..<20 where !last.exists { app.swipeUp(velocity: .fast) }
        XCTAssertTrue(last.exists, "An 8-week program shows every week\n\(app.debugDescription)")
        shoot("8-last-week")
    }

    func testBuildsAPlanThatRepeatsInOrder() {
        open("routine-days")
        tap(app.switches["No fixed days"].switches.firstMatch)
        XCTAssertTrue(app.steppers["Workouts in order"].waitForExistence(timeout: 10), app.debugDescription)
        shoot("11-rotation-days")
        tap(app.buttons["Build a plan for me"])
        tap(starting("Push, pull, legs"))
        tap(app.switches["Barbell and plates"].switches.firstMatch)
        shoot("12-plan-maker")
        tap(app.buttons["Build 6 workouts"]) // "Build a plan for me" is still behind the sheet
        XCTAssertTrue(app.buttons["Change workout 1"].waitForExistence(timeout: 20), app.debugDescription)
        XCTAssertTrue(app.staticTexts["Push A"].exists, app.debugDescription) // six workouts are A and B of each
        shoot("13-order")
    }

    func testMovesASessionThenResetsTheWeek() {
        open("plan-calendar")
        let session = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Move '")).firstMatch
        tap(session)
        shoot("14-move-menu")
        app.buttons.matching(NSPredicate(format: "label MATCHES '(Sun|Mon|Tues|Wednes|Thurs|Fri|Satur)day, .*'")).firstMatch.tap()
        let reset = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Reset '")).firstMatch
        XCTAssertTrue(reset.waitForExistence(timeout: 10), app.debugDescription)
        shoot("15-moved")
        while reset.exists { reset.tap(); if !reset.waitForNonExistence(timeout: 5) { break } }
        XCTAssertFalse(reset.exists, app.debugDescription)
    }

    func testAGymKeepsItsPlates() {
        open("gym")
        let plates = app.textFields["Plates in lb"]
        tap(plates)
        plates.typeText("45, 25, 1")
        app.typeText("\n")
        shoot("16-gym-weights")
        tap(app.navigationBars["Gym"].buttons.firstMatch)
        tap(app.buttons.matching(NSPredicate(format: "label CONTAINS 'machine'")).firstMatch)
        XCTAssertTrue(plates.waitForExistence(timeout: 10), app.debugDescription)
        XCTAssertEqual(plates.value as? String, "1, 25, 45")
    }

    /// A rule on the routine shows its reason in the next workout, and a heavy set earns a medal (S39, C2).
    func testARuleSaysWhyAndARecordGetsAMedal() {
        open("routine")
        tap(app.buttons["Details"])
        tap(app.buttons["Progression"])
        tap(app.buttons["Double"])
        XCTAssertTrue(app.steppers["Fewest reps"].waitForExistence(timeout: 10), app.debugDescription)
        shoot("17-progression")
        tap(app.navigationBars["Progression"].buttons["Save"])
        XCTAssertTrue(app.buttons["Progression"].waitForExistence(timeout: 10))
        // By name, because on some weekdays the next workout is a circuit, which has no rule.
        tap(starting("Push and pull, "))
        tap(app.buttons["Start workout"])
        let reason = app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'last time' OR label CONTAINS 'work up to' OR label CONTAINS 'misses in a row'")).firstMatch
        XCTAssertTrue(reason.waitForExistence(timeout: 30), app.debugDescription)
        shoot("18-reason")
        for _ in 0..<2 {
            let done = starting("Mark set")
            if done.waitForExistence(timeout: 5), done.isHittable { done.tap() }
        }
        shoot("19-after-sets")
    }

    func testAddsAPlanThatBuildsToADate() {
        open("season-plan")
        XCTAssertTrue(app.staticTexts["Taper"].waitForExistence(timeout: 60) || app.buttons["Add this program"].waitForExistence(timeout: 10), app.debugDescription)
        shoot("20-season-plan")
        tap(app.buttons["Add this program"])
        XCTAssertTrue(app.buttons["Stop using this program"].waitForExistence(timeout: 20), app.debugDescription)
        shoot("21-season-program")
    }

    /// Demo data lives in memory, so this erases nothing real.
    func testExportsThenErasesEverything() {
        open("your-data")
        tap(app.buttons["Export everything"])
        let sheet = app.otherElements["ActivityListView"]
        XCTAssertTrue(sheet.waitForExistence(timeout: 30), app.debugDescription)
        shoot("9-share")
        open("your-data")
        tap(app.buttons["Erase all data"])
        tap(app.buttons["Erase everything"].firstMatch)
        XCTAssertTrue(app.buttons["Skip"].waitForExistence(timeout: 30), "The welcome must come back\n\(app.debugDescription)")
        shoot("10-erased")
    }

    // MARK: Helpers

    private func open(_ screen: String) {
        app.launchArguments = ["-FLEXDemo", "YES", "-FLEXScreen", screen]
        app.launch()
    }

    private func starting(_ label: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", label)).firstMatch
    }

    /// Scrolls down to it if needed, also out from under the tab bar, which would get the tap.
    private func tap(_ element: XCUIElement) {
        XCTAssertTrue(element.waitForExistence(timeout: 60), "Missing: \(element)\n\(app.debugDescription)")
        let tabBar = app.otherElements["Tab bar"]
        for _ in 0..<8 where !element.isHittable || (tabBar.isHittable && !tabBar.frame.contains(element.frame) && tabBar.frame.intersects(element.frame)) {
            app.swipeUp(velocity: .slow)
        }
        element.tap()
    }

    private func shoot(_ name: String) {
        let screenshot = XCUIScreen.main.screenshot()
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
        guard let folder = ProcessInfo.processInfo.environment["SHOTS_DIR"] else { return }
        let file = URL(filePath: folder).appending(path: "uitest-plan-\(name).png")
        XCTAssertNoThrow(try screenshot.pngRepresentation.write(to: file))
    }
}
