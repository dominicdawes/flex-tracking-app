import XCTest

/// What START offers (S63), and the streak after a workout (S62).
@MainActor
final class StartMenuTests: XCTestCase {
    private let app = XCUIApplication()

    override func setUp() async throws {
        continueAfterFailure = false
    }

    func testStartOffersEverythingInOneTap() {
        launch("dash")
        tap(app.buttons["Start"])
        shoot("1-menu")
        tap(app.buttons["Close menu"])
        XCTAssertTrue(app.buttons["Sprint timer"].waitForNonExistence(timeout: 5))
        for timer in ["Interval timer", "Sprint timer"] {
            tap(app.buttons["Start"])
            tap(app.buttons[timer])
            XCTAssertTrue(app.navigationBars[timer].waitForExistence(timeout: 10), app.debugDescription)
            tap(app.buttons["Close"])
        }
        tap(app.buttons["Start"])
        tap(app.buttons["Progress picture"])
        tap(app.navigationBars["New entry"].buttons["Cancel"])
        XCTAssertTrue(app.navigationBars["New entry"].waitForNonExistence(timeout: 10))
        tap(app.buttons["Start"])
        // Which workout is next depends on the weekday.
        let next = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Start '")).firstMatch
        XCTAssertTrue(next.waitForExistence(timeout: 15), app.debugDescription)
        let name = next.label.dropFirst("Start ".count)
        tap(next)
        tap(app.buttons["Minimize workout"])
        // One clock at a time, so the timers are gone.
        tap(app.buttons["Start"])
        XCTAssertTrue(app.buttons["Continue \(name)"].waitForExistence(timeout: 10), app.debugDescription)
        XCTAssertFalse(app.buttons["Sprint timer"].exists)
        shoot("2-menu-running")
        tap(app.buttons["Continue \(name)"])
        XCTAssertTrue(app.buttons["Finish"].waitForExistence(timeout: 10), app.debugDescription)
    }

    func testAFinishedWeekIsCelebratedOnce() {
        launch("dash", ["-FLEXStreakWin", "YES", "-hasSeenStreakWin", "NO"])
        finishAWorkout(with: "Save workout")
        let page = app.descendants(matching: .any).matching(NSPredicate(format: "label ENDSWITH 'week streak'")).firstMatch
        XCTAssertTrue(page.waitForExistence(timeout: 15), app.debugDescription)
        shoot("3-win")
        XCTAssertTrue(app.buttons["Don’t show these"].exists)
        tap(app.buttons["Continue"])
        XCTAssertTrue(app.buttons["Start"].waitForExistence(timeout: 10))
        XCTAssertTrue(page.waitForNonExistence(timeout: 5))
        // The story waits until the celebration is closed.
        finishAWorkout(with: "Post to story")
        XCTAssertTrue(page.waitForExistence(timeout: 15), app.debugDescription)
        tap(app.buttons["Continue"])
        XCTAssertTrue(page.waitForNonExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Start"].waitForNonExistence(timeout: 15) || !app.buttons["Start"].isHittable, app.debugDescription)
        shoot("4-story-after-win")
    }

    func testTheCelebrationCanBeTurnedOff() {
        launch("dash", ["-FLEXStreakWin", "YES", "-celebratesStreaks", "NO"])
        finishAWorkout(with: "Save workout")
        XCTAssertTrue(app.buttons["Start"].waitForExistence(timeout: 15))
        XCTAssertFalse(app.buttons["Continue"].waitForExistence(timeout: 4), app.debugDescription)
        XCTAssertTrue(app.buttons["Start"].isHittable)
    }

    // MARK: Helpers

    private func finishAWorkout(with button: String) {
        tap(app.buttons["Start"])
        tap(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Start ' AND NOT label ENDSWITH ' now'")).firstMatch)
        tap(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Mark ' AND label ENDSWITH ' done'")).firstMatch)
        app.finishWorkout()
        tap(app.buttons[button])
    }

    private func launch(_ screen: String, _ options: [String] = []) {
        app.launchArguments = ["-FLEXDemo", "YES", "-FLEXScreen", screen] + options
        app.launch()
        XCTAssertTrue(app.buttons["Start"].waitForExistence(timeout: 60), app.debugDescription)
    }

    private func tap(_ element: XCUIElement) {
        XCTAssertTrue(element.waitForExistence(timeout: 15), "Missing: \(element)\n\(app.debugDescription)")
        element.tap()
    }

    private func shoot(_ name: String) {
        let screenshot = XCUIScreen.main.screenshot()
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
        guard let folder = ProcessInfo.processInfo.environment["SHOTS_DIR"] else { return }
        let file = URL(filePath: folder).appending(path: "uitest-startmenu-\(name).png")
        XCTAssertNoThrow(try screenshot.pngRepresentation.write(to: file))
    }
}
