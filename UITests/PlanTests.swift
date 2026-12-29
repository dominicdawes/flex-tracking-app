import XCTest

/// Ready-made plans, programs, and the user's own data (N6, N7, S10, S12, S44, S53, S56).
@MainActor
final class PlanTests: XCTestCase {
    private let app = XCUIApplication()

    override func setUp() async throws {
        continueAfterFailure = false
    }

    func testUsesThenModifiesAReadyMadePlan() {
        open("workouts")
        tap(starting("Ready-made plans"))
        shoot("1-presets")
        tap(starting("PPL"))
        XCTAssertTrue(app.staticTexts["Barbell Squat"].firstMatch.waitForExistence(timeout: 15) || app.buttons["Use this plan"].isEnabled, app.debugDescription)
        shoot("2-ppl")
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
    }

    func testBuildsAProgram() {
        open("workouts")
        tap(app.buttons["Create program"])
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
        tap(app.buttons["Weeks ahead"])
        let last = app.staticTexts["Week 8 of 8"]
        for _ in 0..<20 where !last.exists { app.swipeUp(velocity: .fast) }
        XCTAssertTrue(last.exists, "An 8-week program shows every week\n\(app.debugDescription)")
        shoot("8-last-week")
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

    /// Scrolls down to it if needed.
    private func tap(_ element: XCUIElement) {
        XCTAssertTrue(element.waitForExistence(timeout: 60), "Missing: \(element)\n\(app.debugDescription)")
        for _ in 0..<8 where !element.isHittable { app.swipeUp(velocity: .slow) }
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
