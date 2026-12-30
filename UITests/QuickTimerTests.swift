import XCTest

/// The interval and sprint timers on the Start tab, which log nothing.
@MainActor
final class QuickTimerTests: XCTestCase {
    private let app = XCUIApplication()

    override func setUp() async throws {
        continueAfterFailure = false
        app.launchArguments = ["-FLEXDemo", "YES", "-FLEXScreen", "start"]
        app.launch()
    }

    func testIntervalsRunPauseAndStop() {
        tap(app.buttons["Interval timer"], timeout: 60)
        tap(app.buttons["Tabata"])
        XCTAssertTrue(app.buttons["Tabata"].isSelected)
        tap(app.buttons["startTimer"])
        let ready = app.descendants(matching: .any)["Get ready"].firstMatch
        XCTAssertTrue(ready.waitForExistence(timeout: 5), app.debugDescription)
        let work = app.descendants(matching: .any)["Work"].firstMatch
        XCTAssertTrue(work.waitForExistence(timeout: 15), "Work must start by itself")
        shoot("work")
        tap(app.buttons["Pause"])
        let paused = app.descendants(matching: .any)["Paused, Work"].firstMatch
        XCTAssertTrue(paused.waitForExistence(timeout: 5))
        let still = paused.value as? String
        Thread.sleep(forTimeInterval: 3)
        XCTAssertEqual(paused.value as? String, still)
        tap(app.buttons["Resume"])
        tap(app.buttons["Skip"])
        XCTAssertTrue(app.descendants(matching: .any)["Rest"].firstMatch.waitForExistence(timeout: 5))
        tap(app.buttons["Stop"])
        XCTAssertTrue(app.buttons["startTimer"].waitForExistence(timeout: 5))
        // Closing while it runs leaves no clock behind.
        tap(app.buttons["startTimer"])
        tap(app.buttons["Close"])
        XCTAssertTrue(app.buttons["Interval timer"].waitForExistence(timeout: 10), "It must not say that it still runs")
    }

    func testSprintsKeepTheirTimes() {
        tap(app.buttons["Sprint timer"], timeout: 60)
        // Stopped in the count-in: no time.
        tap(app.buttons["startTimer"])
        tap(app.buttons["Stop"])
        XCTAssertFalse(app.buttons["Clear times"].exists)
        for _ in 0..<2 {
            tap(app.buttons["startTimer"])
            Thread.sleep(forTimeInterval: 5)
            shoot("sprint")
            tap(app.buttons["Stop"])
        }
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Sprint 2'")).firstMatch.waitForExistence(timeout: 5), app.debugDescription)
        shoot("times")
        tap(app.buttons["Clear times"])
        XCTAssertTrue(app.buttons["Clear times"].waitForNonExistence(timeout: 5))
    }

    private func tap(_ element: XCUIElement, timeout: TimeInterval = 15) {
        XCTAssertTrue(element.waitForExistence(timeout: timeout), "Missing: \(element)\n\(app.debugDescription)")
        element.tap()
    }

    private func shoot(_ name: String) {
        let screenshot = XCUIScreen.main.screenshot()
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
        guard let folder = ProcessInfo.processInfo.environment["SHOTS_DIR"] else { return }
        XCTAssertNoThrow(try screenshot.pngRepresentation.write(to: URL(filePath: folder).appending(path: "uitest-quick-\(name).png")))
    }
}
