import XCTest

/// FLEX opens with its logo and name (S70).
@MainActor
final class IntroTests: XCTestCase {
    private let app = XCUIApplication()

    override func setUp() async throws {
        continueAfterFailure = false
    }

    func testTheOpeningGivesWayToTheApp() {
        app.launchArguments = ["-FLEXDemo", "YES", "-FLEXIntro", "YES"]
        app.launch()
        XCTAssertTrue(app.buttons["Logs"].waitForExistence(timeout: 60))
        XCTAssertTrue(app.descendants(matching: .any)["intro"].waitForNonExistence(timeout: 15), app.debugDescription)
        app.buttons["Logs"].tap()
        XCTAssertTrue(app.buttons["Logs"].isSelected, "The page below takes taps")
    }

    /// Someone who opens FLEX in the middle of a workout wants the workout.
    func testARunningWorkoutSkipsTheOpening() {
        app.launchArguments = ["-FLEXDemo", "NEW", "-FLEXScreen", "start"]
        app.launch()
        let start = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Start Push and pull'")).firstMatch
        XCTAssertTrue(start.waitForExistence(timeout: 60))
        start.tap()
        XCTAssertTrue(app.buttons["Mark warm-up 1 done"].waitForExistence(timeout: 20))
        app.terminate()
        app.launchArguments = ["-FLEXDemo", "KEEP", "-FLEXIntro", "YES"]
        app.launch()
        XCTAssertTrue(app.descendants(matching: .any)["intro"].waitForNonExistence(timeout: 15), app.debugDescription)
        XCTAssertTrue(app.buttons["Mark warm-up 1 done"].waitForExistence(timeout: 20) || app.buttons.matching(NSPredicate(format: "label CONTAINS 'Push and pull'")).firstMatch.exists, app.debugDescription)
    }
}
