import XCTest

/// The large title on Workouts that gives way to a small one.
@MainActor
final class HeaderTests: XCTestCase {
    private let app = XCUIApplication()
    private static let largestText = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]

    override func setUp() async throws {
        continueAfterFailure = false
    }

    func testTheWorkoutsTitleShrinks() throws {
        for (name, options) in [("dark", []), ("light", ["-appearance", "light"]), ("largest-text", Self.largestText)] {
            open("workouts", options)
            XCTAssertTrue(app.buttons["Create workout"].waitForExistence(timeout: 60), app.debugDescription)
            let small = app.navigationBars.staticTexts["Workouts"]
            XCTAssertFalse(small.exists, "The small title must wait until the large one is gone")
            shoot("1-top-\(name)")
            app.swipeUp()
            XCTAssertTrue(small.waitForExistence(timeout: 10), app.debugDescription)
            shoot("2-scrolled-\(name)")
            for _ in 0..<3 { app.swipeDown(velocity: .fast) }
            XCTAssertTrue(small.waitForNonExistence(timeout: 10), app.debugDescription)
        }
        app.buttons["Profile and settings"].tap()
        XCTAssertTrue(app.buttons["Done"].waitForExistence(timeout: 10), app.debugDescription)
    }

    /// Pictures of other pages part way down, to choose which get the same header.
    func testOtherPagesPartWayDown() throws {
        for screen in ["start", "exercise", "routine", "finish", "library", "workout", "live-list", "profile"] {
            open(screen, [])
            XCTAssertTrue(app.buttons.firstMatch.waitForExistence(timeout: 60), app.debugDescription)
            app.swipeUp()
            shoot("other-\(screen)")
        }
    }

    // MARK: Helpers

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
