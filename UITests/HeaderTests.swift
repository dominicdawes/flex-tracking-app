import XCTest

/// Large titles that give way to a small one as the page scrolls.
@MainActor
final class HeaderTests: XCTestCase {
    private let app = XCUIApplication()
    private static let largestText = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]

    override func setUp() async throws {
        continueAfterFailure = false
    }

    func testWorkouts() { check("workouts", title: "Workouts") }
    func testStart() { check("start", title: "Train") }
    func testExercise() { check("exercise", title: "Seated Cable Rows") }
    func testDash() { check("dash", title: "Dashboard") }
    func testLogs() { check("logs", title: "Logs") }
    func testFinishedWorkout() { check("session", title: "Leg day") }
    func testRoutine() { check("routine", title: "Upper lower 4", mayFit: true) }

    func testWorkoutDone() {
        // The page is short, so its large title may never leave the screen at normal text size.
        check("finish", title: "Done", mayFit: true)
    }

    func testProfileOpensFromTheBar() {
        for screen in ["workouts", "start"] {
            open(screen, [])
            let profile = app.buttons["Profile and settings"]
            XCTAssertTrue(profile.waitForExistence(timeout: 60), app.debugDescription)
            profile.tap()
            XCTAssertTrue(app.buttons["Done"].waitForExistence(timeout: 10), app.debugDescription)
        }
    }

    // MARK: Helpers

    /// The small title waits for the large one to leave, and goes when it comes back.
    private func check(_ screen: String, title: String, mayFit: Bool = false) {
        for (name, options) in [("dark", []), ("light", ["-appearance", "light"]), ("largest-text", Self.largestText)] {
            open(screen, options)
            let bar = app.navigationBars.firstMatch
            XCTAssertTrue(bar.waitForExistence(timeout: 60), app.debugDescription)
            // The page opens over the live workout, so wait for it before the first picture.
            if screen == "finish" { XCTAssertTrue(app.buttons["Save workout"].waitForExistence(timeout: 30), app.debugDescription) }
            // Any bar: a sheet's bar is not the first one, because the screen under it has one too.
            let small = app.navigationBars.staticTexts[title].firstMatch
            XCTAssertFalse(small.exists, "The small title must wait until the large one is gone")
            shoot("\(screen)-1-top-\(name)")
            for _ in 0..<5 where !small.exists { app.swipeUp() }
            shoot("\(screen)-2-scrolled-\(name)")
            if mayFit, name != "largest-text", !small.exists { continue }
            XCTAssertTrue(small.exists, app.debugDescription)
            if screen == "finish" { continue } // a swipe down could close the sheet
            for _ in 0..<5 where small.exists { app.swipeDown(velocity: .fast) }
            XCTAssertTrue(small.waitForNonExistence(timeout: 10), app.debugDescription)
        }
    }

    private func open(_ screen: String, _ options: [String]) {
        app.launchArguments = ["-FLEXDemo", "YES", "-FLEXScreen", screen] + options
        app.launch() // ends the last one first
    }

    private func shoot(_ name: String) {
        let screenshot = XCUIScreen.main.screenshot()
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
        guard let folder = ProcessInfo.processInfo.environment["SHOTS_DIR"] else { return }
        let file = URL(filePath: folder).appending(path: "uitest-header-\(name).png")
        XCTAssertNoThrow(try screenshot.pngRepresentation.write(to: file))
    }
}
