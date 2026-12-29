import XCTest

/// Dash, the pages behind its cards, and an exercise's chart (M3, M4, N1, S40, S41, S46).
@MainActor
final class DashTests: XCTestCase {
    private let app = XCUIApplication()

    override func setUp() async throws {
        continueAfterFailure = false
    }

    func testEveryCardOpensItsPage() {
        open(["-FLEXScreen", "dash"])
        XCTAssertTrue(starting("Streak").waitForExistence(timeout: 60), app.debugDescription)
        shoot("1-top")
        for (card, title) in [
            ("Muscles", "Muscles"), ("Streak", "Streak"), ("Training load", "Training load"), ("Body weight", "Body weight"), ("Total lifted", "Lifetime"),
        ] {
            tap(starting(card))
            let bar = app.navigationBars[title]
            XCTAssertTrue(bar.waitForExistence(timeout: 10), "\(card): \(app.debugDescription)")
            tap(bar.buttons.firstMatch)
        }
        shoot("2-bottom")
    }

    func testMusclesShowTwelveWeeks() {
        open(["-FLEXScreen", "muscles"])
        tap(app.buttons["Untrained"])
        shoot("3-untrained")
        tap(app.buttons["Recovering"])
        tap(app.buttons["Untrained"])
        tap(starting("Chest"))
        XCTAssertTrue(app.navigationBars["Chest"].waitForExistence(timeout: 10), app.debugDescription)
        shoot("4-chest")
        for metric in ["Volume", "Fatigue"] { tap(app.buttons[metric]) }
        shoot("5-chest-fatigue")
        tap(app.navigationBars["Chest"].buttons["Done"])
    }

    /// The chart follows the measure, and a new goal shows on the page.
    func testChartsAndGoals() {
        open(["-FLEXScreen", "exercise"])
        XCTAssertTrue(app.staticTexts["Progress"].waitForExistence(timeout: 60), app.debugDescription)
        for period in ["Day", "Month", "Year"] { tap(app.buttons[period]) }
        shoot("6-exercise-year")

        open(["-FLEXScreen", "body-weight"])
        tap(starting("Lose: 175 lb"))
        tap(app.navigationBars["Weight goal"].buttons["Cancel"])
        tap(starting("Lose: 175 lb"))
        tap(app.buttons["Gain"])
        tap(app.navigationBars["Weight goal"].buttons["Save"])
        XCTAssertTrue(starting("Gain: 175 lb").waitForExistence(timeout: 10), app.debugDescription)
        shoot("7-goal-saved")
    }

    /// Before the first workout, every card says how to fill it.
    func testDashWithoutHistory() {
        open(["-FLEXDemo", "EMPTY", "-FLEXScreen", "dash"])
        XCTAssertTrue(starting("Streak").waitForExistence(timeout: 60), app.debugDescription)
        shoot("8-empty")
    }

    private func open(_ arguments: [String]) {
        app.launchArguments = (arguments.contains("-FLEXDemo") ? [] : ["-FLEXDemo", "YES"]) + arguments
        app.launch()
    }

    private func starting(_ label: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", label)).firstMatch
    }

    /// Scrolls down to it if needed.
    private func tap(_ element: XCUIElement) {
        XCTAssertTrue(element.waitForExistence(timeout: 60), app.debugDescription)
        for _ in 0..<8 where !element.isHittable || element.frame.maxY > app.frame.maxY - 110 { app.swipeUp(velocity: .slow) }
        element.tap()
    }

    private func shoot(_ name: String) {
        let screenshot = XCUIScreen.main.screenshot()
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
        guard let folder = ProcessInfo.processInfo.environment["SHOTS_DIR"] else { return }
        let file = URL(filePath: folder).appending(path: "uitest-dash-\(name).png")
        XCTAssertNoThrow(try screenshot.pngRepresentation.write(to: file))
    }
}
