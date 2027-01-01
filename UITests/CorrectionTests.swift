import XCTest

/// Logging and correcting past workouts, and the plan's week and month (N3, N4, S52, S54).
@MainActor
final class CorrectionTests: XCTestCase {
    private let app = XCUIApplication()

    override func setUp() async throws {
        continueAfterFailure = false
    }

    /// A workout from paper gets another weight, then shows in Logs and can be deleted.
    func testLogsAWorkoutFromPaper() {
        open("logs")
        tap(app.buttons["Log past workout"])
        XCTAssertTrue(app.navigationBars["Which workout?"].waitForExistence(timeout: 10), app.debugDescription)
        shoot("1-which")
        tap(app.collectionViews.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Push and pull'")).firstMatch)
        XCTAssertTrue(app.navigationBars["Log past workout"].waitForExistence(timeout: 15), app.debugDescription)
        let name = app.textFields["Workout name"]
        tapEnd(of: name)
        name.typeText(" from paper\n") // Return also puts the keyboard away, which can cover the sets
        type("200", into: app.textFields["Set 1 weight"].firstMatch)
        shoot("2-paper")
        tap(app.navigationBars["Log past workout"].buttons["Save"])
        let row = starting("Push and pull from paper")
        tap(row)
        XCTAssertTrue(app.buttons["Edit"].waitForExistence(timeout: 10), app.debugDescription)
        app.swipeUp()
        XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS '200 lb'")).firstMatch.waitForExistence(timeout: 10), app.debugDescription)
        shoot("3-saved")
        tap(app.navigationBars["Workout"].buttons["More"])
        tap(app.buttons["Delete workout"].firstMatch)
        tap(app.buttons["Delete workout"].firstMatch)
        XCTAssertTrue(app.buttons["Log past workout"].waitForExistence(timeout: 10), app.debugDescription)
        XCTAssertTrue(row.waitForNonExistence(timeout: 10), "The deleted workout is still in Logs")
    }

    /// The change shows on the page without opening it again.
    func testCorrectsAnOldWorkout() {
        open("edit-session")
        XCTAssertTrue(app.navigationBars["Edit workout"].waitForExistence(timeout: 60), app.debugDescription)
        XCTAssertFalse(app.navigationBars["Edit workout"].buttons["Save"].isEnabled, "Nothing changed yet")
        let name = app.textFields["Workout name"]
        tapEnd(of: name)
        name.typeText(" fixed")
        tap(app.navigationBars["Edit workout"].buttons["Save"])
        XCTAssertTrue(app.staticTexts["Leg day fixed"].waitForExistence(timeout: 10), app.debugDescription)
        shoot("4-corrected")
    }

    func testTheActiveRoutineShowsItsWeekAndMonth() {
        open("routine")
        let details = app.buttons["Details"]
        XCTAssertTrue(details.waitForExistence(timeout: 60), app.debugDescription)
        for _ in 0..<3 where !details.isHittable { app.swipeUp(velocity: .slow) }
        tap(details)
        tap(app.buttons["Show month"])
        XCTAssertTrue(app.buttons["Next month"].waitForExistence(timeout: 10), app.debugDescription)
        tap(app.buttons["Next month"])
        tap(app.buttons["Previous month"])
        shoot("5-month")
        tap(app.buttons["Show week"])
        tap(app.buttons["Next week"])
        tap(starting("Monday"))
        shoot("6-next-week")
        tap(app.buttons["View weeks ahead"])
        XCTAssertTrue(app.staticTexts["This week"].firstMatch.waitForExistence(timeout: 10), app.debugDescription)
        shoot("7-weeks-ahead")
    }

    // MARK: Helpers

    private func open(_ screen: String) {
        app.launchArguments = ["-FLEXDemo", "YES", "-FLEXScreen", screen]
        app.launch()
    }

    private func starting(_ label: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", label)).firstMatch
    }

    private func type(_ text: String, into field: XCUIElement) {
        tapEnd(of: field)
        let old = (field.value as? String) ?? ""
        field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: old.count) + text)
    }

    /// These fields are aligned right, so a tap in the middle puts the cursor before the text.
    private func tapEnd(of field: XCUIElement) {
        XCTAssertTrue(field.waitForExistence(timeout: 60), app.debugDescription)
        for _ in 0..<8 where !field.isHittable { app.swipeUp(velocity: .slow) }
        field.coordinate(withNormalizedOffset: CGVector(dx: 1, dy: 0.5)).withOffset(CGVector(dx: -2, dy: 0)).tap()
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
        let file = URL(filePath: folder).appending(path: "uitest-correct-\(name).png")
        XCTAssertNoThrow(try screenshot.pngRepresentation.write(to: file))
    }
}
