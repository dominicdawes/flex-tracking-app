import XCTest

/// The Watch's half of scripts/sync-check.sh, which runs an iPhone next to it.
/// It starts empty, so everything it shows came from the iPhone.
@MainActor
final class WatchSyncTests: XCTestCase {
    private let app = XCUIApplication()

    override func setUp() async throws {
        continueAfterFailure = false
    }

    /// The plan arrives, a workout goes back, and the iPhone confirms it.
    func testThePlanArrivesAndAWorkoutReturns() {
        launch("EMPTY")
        XCTAssertTrue(workout.waitForExistence(timeout: 180), "No plan came from the iPhone\n\(app.debugDescription)")
        shoot("1-plan")
        train("2-saved")
        XCTAssertTrue(waiting.waitForNonExistence(timeout: 120), "The iPhone never confirmed the workout")
        shoot("3-confirmed")
    }

    /// The iPhone has FLEX closed. The workout must be safe either way.
    func testAWorkoutWhileTheIPhoneIsClosed() {
        launch("KEEP")
        XCTAssertTrue(workout.waitForExistence(timeout: 120), app.debugDescription)
        train("4-iphone-closed")
    }

    private var workout: XCUIElement { app.buttons.matching(NSPredicate(format: "label CONTAINS 'Push and pull'")).firstMatch }
    private var waiting: XCUIElement { app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'move to your iPhone'")).firstMatch }

    private func train(_ name: String) {
        tap(workout)
        tap(app.buttons["Start Push and pull"])
        tap(app.buttons["Mark warm-up 1 done"])
        XCTAssertTrue(app.descendants(matching: .any)["Rest time"].firstMatch.waitForExistence(timeout: 20), app.debugDescription)
        app.swipeRight()
        tap(app.buttons["Finish"])
        if app.buttons["Finish and save"].waitForExistence(timeout: 3) { app.buttons["Finish and save"].tap() }
        tap(app.buttons["Save workout"])
        XCTAssertTrue(workout.waitForExistence(timeout: 30), app.debugDescription)
        shoot(name)
    }

    private func launch(_ demo: String) {
        app.launchArguments = ["-FLEXDemo", demo, "-FLEXSync", "YES", "-FLEXScreen", "today"]
        app.launch()
    }

    private func tap(_ element: XCUIElement) {
        _ = element.waitForExistence(timeout: 20)
        for _ in 0..<6 where !(element.exists && element.isHittable) { app.swipeUp(velocity: .slow) }
        XCTAssertTrue(element.exists, "Missing: \(element)\n\(app.debugDescription)")
        element.tap()
    }

    private func shoot(_ name: String) {
        guard let folder = ProcessInfo.processInfo.environment["SHOTS_DIR"] else { return }
        let file = URL(filePath: folder).appending(path: "sync-watch-\(name).png")
        XCTAssertNoThrow(try XCUIScreen.main.screenshot().pngRepresentation.write(to: file))
    }
}
