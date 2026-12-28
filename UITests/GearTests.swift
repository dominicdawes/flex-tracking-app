import XCTest

/// The bar and machine of an exercise, and My gyms (S25, S26).
@MainActor
final class GearTests: XCTestCase {
    private let app = XCUIApplication()

    override func setUp() async throws {
        continueAfterFailure = false
    }

    func testAnExerciseKeepsItsBar() throws {
        launch("exercise-bar")
        tap(button("Set barbell weight"), timeout: 60)
        tap(button("Hex bar"))
        let field = app.textFields.matching(NSPredicate(format: "label CONTAINS 'eight'")).firstMatch
        tap(field)
        field.typeText("55")
        shoot("1-bar")
        tap(app.navigationBars["Bar"].buttons["Save"])
        let row = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Hex bar, 55 lb'")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 10), app.debugDescription)
        shoot("2-exercise")
    }

    func testANewGymGetsAMachine() throws {
        launch("my-gyms")
        let field = app.textFields["New gym name"]
        tap(field, timeout: 60)
        field.typeText("College Gym")
        tap(app.buttons["Add gym"])
        tap(button("College Gym"))
        tap(button("Add a machine"))
        tap(app.searchFields.firstMatch)
        app.searchFields.firstMatch.typeText("leg press")
        tap(button("Leg Press"))
        tap(button("Matrix Seated Row"))
        XCTAssertTrue(button("Leg Press").waitForExistence(timeout: 10), app.debugDescription)
        shoot("3-gym")
    }

    // MARK: Helpers

    private func launch(_ screen: String) {
        app.launchArguments = ["-FLEXDemo", "YES", "-FLEXScreen", screen]
        app.launch()
    }

    private func button(_ start: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", start)).firstMatch
    }

    private func tap(_ element: XCUIElement, timeout: TimeInterval = 15) {
        XCTAssertTrue(element.waitForExistence(timeout: timeout), "Missing: \(element)\n\(app.debugDescription)")
        element.tap()
    }

    /// Saves a picture for the CI report, and in the test results.
    private func shoot(_ name: String) {
        let screenshot = XCUIScreen.main.screenshot()
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
        guard let folder = ProcessInfo.processInfo.environment["SHOTS_DIR"] else { return }
        let file = URL(filePath: folder).appending(path: "uitest-gear-\(name).png")
        XCTAssertNoThrow(try screenshot.pngRepresentation.write(to: file))
    }
}
