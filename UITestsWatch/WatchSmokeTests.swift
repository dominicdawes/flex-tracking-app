import XCTest

/// A whole workout on the Watch alone. Every step saves a picture.
@MainActor
final class WatchSmokeTests: XCTestCase {
    private let app = XCUIApplication()

    override func setUp() async throws {
        continueAfterFailure = false
    }

    func testAWorkoutFromStartToFinish() throws {
        // 1. Start a workout.
        launch("NEW", "today")
        let row = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Push and pull'")).firstMatch
        find(row, timeout: 60)
        shoot("01-today")
        row.tap()
        tap(app.buttons["Start Push and pull"])
        let weight = app.buttons["Warm-up 1 weight"]
        XCTAssertTrue(weight.waitForExistence(timeout: 30), app.debugDescription)
        XCTAssertTrue(app.descendants(matching: .any)["Heart rate"].firstMatch.waitForExistence(timeout: 15))
        shoot("02-started")

        // 2. The Crown changes the weight, then the reps once they are tapped.
        XCTAssertTrue(value(weight).hasPrefix("95"), value(weight))
        turn(1, until: weight, isNot: value(weight))
        XCTAssertGreaterThan(number(weight), 95)
        shoot("03-weight")
        let reps = app.buttons["Warm-up 1 reps"], heavier = value(weight)
        tap(reps)
        turn(-1, until: reps, isNot: value(reps))
        XCTAssertLessThan(number(reps), 12)
        XCTAssertEqual(value(weight), heavier, "Only the reps may change")
        shoot("04-reps")

        // 3. Done starts the rest, and the Crown rates the set.
        tap(app.buttons["Mark warm-up 1 done"])
        let rest = app.descendants(matching: .any)["Rest time"].firstMatch
        XCTAssertTrue(rest.waitForExistence(timeout: 15), app.debugDescription)
        let first = value(rest)
        wait("The rest must count down") { self.value(rest) != first }
        let effort = app.descendants(matching: .any)["Effort"].firstMatch
        XCTAssertEqual(value(effort), "Not rated")
        turn(1, until: effort, isNot: "Not rated")
        XCTAssertTrue(value(effort).hasPrefix("RPE"), value(effort))
        shoot("05-rest")

        // 4. Pause and resume, one swipe away.
        app.swipeRight()
        tap(app.buttons["Pause"])
        XCTAssertTrue(app.buttons["Resume"].waitForExistence(timeout: 10))
        shoot("06-paused")
        tap(app.buttons["Resume"])

        // 5. Skip the rest.
        XCTAssertTrue(rest.waitForExistence(timeout: 10))
        app.swipeRight()
        tap(app.buttons["Skip rest"])
        let second = app.buttons["Set 1 weight"]
        XCTAssertTrue(second.waitForExistence(timeout: 15), "The next set must be ready")
        shoot("07-next-set")

        // 6. Lock: the Crown does nothing, and Done still works.
        app.swipeRight()
        tap(app.buttons["Lock"])
        XCTAssertTrue(second.waitForExistence(timeout: 10))
        let locked = value(second)
        XCUIDevice.shared.rotateDigitalCrown(delta: 1)
        Thread.sleep(forTimeInterval: 1)
        XCTAssertEqual(value(second), locked, "The Crown must be locked")
        shoot("08-locked")
        tap(app.buttons["Mark set 1 done"])
        XCTAssertTrue(rest.waitForExistence(timeout: 15))

        // 7. A force-quit loses nothing.
        app.terminate()
        launch("KEEP", "today")
        XCTAssertTrue(rest.waitForExistence(timeout: 60) || app.buttons["Set 2 weight"].exists, "The workout must open by itself")
        app.swipeLeft()
        let press = app.buttons.matching(NSPredicate(format: "label CONTAINS ' 2 of '")).firstMatch
        find(press)
        shoot("09-reopened")

        // 8. Finish.
        app.swipeRight()
        app.swipeRight()
        tap(app.buttons["Finish"])
        let sets = app.descendants(matching: .any).matching(NSPredicate(format: "label == 'Sets' AND value == '2'")).firstMatch
        XCTAssertTrue(sets.waitForExistence(timeout: 15), app.debugDescription)
        shoot("10-finished")
        let save = app.buttons["Save workout"]
        find(save)
        save.tap()
        XCTAssertTrue(app.staticTexts["This week"].waitForExistence(timeout: 20) || row.waitForExistence(timeout: 5), app.debugDescription)
    }

    /// The countdown runs and pauses, and a finished station is logged.
    func testAnIntervalBlockRuns() throws {
        launch("YES", "interval")
        let work = app.descendants(matching: .any)["Work"].firstMatch
        XCTAssertTrue(work.waitForExistence(timeout: 60), app.debugDescription)
        let first = value(work)
        wait("The countdown must run") { self.value(work) != first }
        shoot("11-interval")
        app.swipeRight()
        tap(app.buttons["Done early"])
        XCTAssertTrue(app.descendants(matching: .any)["Rest"].firstMatch.waitForExistence(timeout: 10), app.debugDescription)
        shoot("12-interval-rest")
        app.swipeRight()
        tap(app.buttons["Stop block"])
        app.swipeLeft()
        find(app.buttons.matching(NSPredicate(format: "label CONTAINS ' 1 of '")).firstMatch)
    }

    // MARK: Helpers

    private func launch(_ demo: String, _ screen: String) {
        app.launchArguments = ["-FLEXDemo", demo, "-FLEXScreen", screen]
        app.launch()
    }

    private func value(_ element: XCUIElement) -> String { element.value as? String ?? "" }

    private func number(_ element: XCUIElement) -> Double { Double(value(element).split(separator: " ").first ?? "") ?? -1 }

    private func wait(_ message: String, until isTrue: () -> Bool) {
        for _ in 0..<20 {
            if isTrue() { return }
            Thread.sleep(forTimeInterval: 0.5)
        }
        XCTFail("\(message)\n\(app.debugDescription)")
    }

    private func turn(_ direction: Double, until element: XCUIElement, isNot old: String) {
        for _ in 0..<8 where value(element) == old {
            XCUIDevice.shared.rotateDigitalCrown(delta: direction * 0.25)
            Thread.sleep(forTimeInterval: 0.5)
        }
        XCTAssertNotEqual(value(element), old, "The Crown must change \(element)")
    }

    /// Scrolls down to something that is further down the page.
    private func find(_ element: XCUIElement, timeout: TimeInterval = 15) {
        _ = element.waitForExistence(timeout: timeout)
        for _ in 0..<6 where !(element.exists && element.isHittable) { app.swipeUp(velocity: .slow) }
        XCTAssertTrue(element.exists, "Missing: \(element)\n\(app.debugDescription)")
    }

    private func tap(_ element: XCUIElement) {
        find(element)
        element.tap()
    }

    private func shoot(_ name: String) {
        let screenshot = XCUIScreen.main.screenshot()
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
        let environment = ProcessInfo.processInfo.environment
        guard let folder = environment["SHOTS_DIR"] else { return }
        let file = URL(filePath: folder).appending(path: "watchtest-\(environment["SIZE"] ?? "")-\(name).png")
        XCTAssertNoThrow(try screenshot.pngRepresentation.write(to: file))
    }
}
