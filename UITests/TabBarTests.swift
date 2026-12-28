import XCTest

/// The floating tab bar, and the minimized workout above it.
@MainActor
final class TabBarTests: XCTestCase {
    private let app = XCUIApplication()

    override func setUp() async throws {
        continueAfterFailure = false
    }

    func testNothingStaysHiddenBehindTheBars() throws {
        app.launchArguments = ["-FLEXDemo", "YES", "-FLEXScreen", "workouts"]
        app.launch()
        XCTAssertTrue(app.buttons["Create workout"].waitForExistence(timeout: 60), app.debugDescription)
        shoot("1-floating")
        checkLastRow(shot: "2-end")

        tap(app.buttons["Start"])
        tap(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Start Push and pull'")).firstMatch)
        tap(app.buttons["Minimize workout"])
        let banner = app.buttons["Back to Push and pull"]
        XCTAssertTrue(banner.waitForExistence(timeout: 10), app.debugDescription)
        tap(app.buttons["Workouts"])
        checkLastRow(above: banner, shot: "3-minimized")
        tap(banner)
        XCTAssertTrue(app.buttons["Finish"].waitForExistence(timeout: 10), app.debugDescription)
    }

    // MARK: Helpers

    /// Scrolls to the end, where the last saved workout must sit above the bars.
    private func checkLastRow(above banner: XCUIElement? = nil, shot: String) {
        for _ in 0..<3 { app.swipeUp(velocity: .fast) }
        shoot(shot)
        // Only rows in the list, as the minimized workout has the same name.
        let row = app.scrollViews.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Push and pull'")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 10), app.debugDescription)
        XCTAssertLessThanOrEqual(row.frame.maxY, (banner ?? app.buttons["Start"]).frame.minY, "The last row must clear the bars\n\(app.debugDescription)")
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
        let file = URL(filePath: folder).appending(path: "uitest-tabs-\(name).png")
        XCTAssertNoThrow(try screenshot.pngRepresentation.write(to: file))
    }
}
