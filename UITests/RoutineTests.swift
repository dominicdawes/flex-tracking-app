import XCTest

/// Finds controls by their accessibility labels, as VoiceOver does.
@MainActor
final class RoutineTests: XCTestCase {
    private let app = XCUIApplication()

    override func setUp() async throws {
        continueAfterFailure = false
    }

    /// Milestone 3B's "done when": build "Planet Fitness PPL6", create a workout
    /// on the way, and drag a day to another weekday.
    func testBuildsPlanetFitnessPPL6() throws {
        launch(demo: true)
        tap(app.buttons["Create"])
        tap(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'New routine'")).firstMatch)
        type("Planet Fitness PPL6\n", into: app.textFields["Routine name"])
        for day in ["Monday", "Tuesday", "Wednesday"] { tap(app.buttons[day]) }
        shoot("1-days")
        tap(app.buttons["Continue"])

        // Monday gets a new workout, with a gym and a machine.
        XCTAssertTrue(title("Monday").waitForExistence(timeout: 10))
        shoot("2-monday")
        tap(app.buttons["New workout"])
        type("Push A\n", into: app.textFields["Workout name"])
        tap(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Gym'")).firstMatch)
        type("College Gym", into: app.textFields["New gym name"])
        tap(app.buttons["Add gym"])
        tap(reveal(app.buttons["Add block"]))
        tap(app.buttons["Straight sets"])
        tap(reveal(app.buttons["Add exercise to Straight sets"]))
        type("leg press", into: app.searchFields.firstMatch)
        tap(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Leg Press'")).firstMatch)
        let row = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Leg Press'")).firstMatch
        tap(reveal(row))
        tap(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Machine'")).firstMatch)
        type("Matrix", into: app.textFields["Brand"])
        // The keyboard can cover this row, and iOS may join the row's text to the field's name.
        type("75", into: reveal(app.textFields.matching(NSPredicate(format: "label CONTAINS 'nloaded weight'")).firstMatch))
        shoot("3-machine")
        tap(reveal(app.buttons["Add machine"]))
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label CONTAINS 'Matrix'")).firstMatch.waitForExistence(timeout: 10))
        tap(app.navigationBars.buttons.firstMatch)
        shoot("4-new-workout")
        tap(app.buttons["Save"])

        // Saving moves on to Tuesday.
        XCTAssertTrue(title("Tuesday").waitForExistence(timeout: 10), "Saving a workout must move on to the next day")
        tap(reveal(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Leg day'")).firstMatch))
        XCTAssertTrue(title("Wednesday").waitForExistence(timeout: 10))
        tap(app.buttons["Active rest"])

        XCTAssertTrue(day("Monday", "Push A").waitForExistence(timeout: 10))
        shoot("5-week")
        let handles = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Reorder'"))
        XCTAssertEqual(handles.count, 7)
        // Monday is the second row. Drop it on Wednesday.
        handles.element(boundBy: 1).press(
            forDuration: 1, thenDragTo: handles.element(boundBy: 3), withVelocity: .slow, thenHoldForDuration: 0.5
        )
        XCTAssertTrue(day("Monday", "Leg day").waitForExistence(timeout: 10), "The days in between must move over")
        XCTAssertFalse(day("Monday", "Push A").exists)
        shoot("6-moved")
        tap(app.buttons["Continue"])
        tap(app.switches["Make this my active routine"].switches.firstMatch)
        shoot("7-finish")
        tap(app.buttons["Save routine"])

        tap(reveal(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Planet Fitness PPL6'")).firstMatch))
        XCTAssertTrue(app.buttons["Stop using this routine"].waitForExistence(timeout: 10), "It must be active")
        shoot("8-routine")
    }

    /// Uses the real database, which the demo screens never touch.
    func testAnUnfinishedRoutineSurvivesAForceQuit() throws {
        launch(demo: false)
        tap(app.buttons["Create"], timeout: 60)
        tap(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'New routine'")).firstMatch)
        // Left behind by a run that failed halfway.
        let old = app.buttons["Discard it and start over"]
        if old.waitForExistence(timeout: 2) { tap(old) }
        type("Night shift split\n", into: app.textFields["Routine name"])
        tap(app.buttons["Friday"])
        tap(app.buttons["Continue"])
        XCTAssertTrue(title("Friday").waitForExistence(timeout: 10))
        app.terminate()

        launch(demo: false)
        tap(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Continue Night shift split'")).firstMatch, timeout: 60)
        XCTAssertTrue(title("Friday").waitForExistence(timeout: 10), "It must open where the user stopped")
        tap(app.buttons["Close"])
        tap(app.buttons["Discard routine"])
        XCTAssertTrue(app.buttons["Create"].waitForExistence(timeout: 10))
    }

    func testQuickAddCanBeUndone() throws {
        app.launchArguments = ["-FLEXDemo", "YES", "-FLEXScreen", "exercise"]
        app.launch()
        tap(app.buttons["Add to workout"], timeout: 60)
        shoot("quick-add-1-pick")
        tap(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Leg day' AND label CONTAINS '2 blocks'")).firstMatch)
        XCTAssertTrue(app.staticTexts["Added to Leg day"].waitForExistence(timeout: 10))
        shoot("quick-add-2-added")
        tap(app.buttons["Undo"])
        tap(app.buttons["Add to workout"])
        XCTAssertTrue(
            app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Leg day' AND label CONTAINS '2 blocks'")).firstMatch
                .waitForExistence(timeout: 10), "Undo must take the block out again"
        )
    }

    // MARK: Helpers

    private func launch(demo: Bool) {
        app.launchArguments = (demo ? ["-FLEXDemo", "YES"] : []) + ["-FLEXScreen", "workouts"]
        app.launch()
    }

    private func title(_ day: String) -> XCUIElement {
        app.staticTexts["What’s on \(day)?"]
    }

    /// A row of the week. iOS adds "Remove" to some labels while editing.
    private func day(_ weekday: String, _ plan: String) -> XCUIElement {
        app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@ AND label CONTAINS %@", weekday, plan)).firstMatch
    }

    private func tap(_ element: XCUIElement, timeout: TimeInterval = 15) {
        XCTAssertTrue(element.waitForExistence(timeout: timeout), "Missing: \(element)\n\(app.debugDescription)")
        element.tap()
    }

    private func type(_ text: String, into field: XCUIElement) {
        tap(field)
        // The simulator hides its keyboard while a test types, and brings it back during the next tap, which
        // moves the button away. So a name ends with Return, which does the same as Continue.
        _ = app.keyboards.firstMatch.waitForExistence(timeout: 15)
        field.typeText(text)
    }

    /// Scrolls down until the element can be tapped.
    private func reveal(_ element: XCUIElement) -> XCUIElement {
        for _ in 0..<6 where !(element.exists && element.isHittable) { app.swipeUp(velocity: .slow) }
        return element
    }

    /// Saves a picture for the CI report, and in the test results.
    private func shoot(_ name: String) {
        let screenshot = XCUIScreen.main.screenshot()
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
        guard let folder = ProcessInfo.processInfo.environment["SHOTS_DIR"] else { return }
        let file = URL(filePath: folder).appending(path: "uitest-routine-\(name).png")
        XCTAssertNoThrow(try screenshot.pngRepresentation.write(to: file))
    }
}
