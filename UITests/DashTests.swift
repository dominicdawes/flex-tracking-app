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

    /// Too many sets for one muscle: a sentence on Dash, and a page that explains it (C15).
    func testTooMuchTrainingExplainsItself() {
        open(["-FLEXScreen", "dash"])
        XCTAssertTrue(starting("Muscles").waitForExistence(timeout: 60), app.debugDescription)
        XCTAssertFalse(app.buttons["Learn more"].exists, "A usual week warns about nothing")

        open(["-FLEXScreen", "load-warning"])
        XCTAssertTrue(app.staticTexts["Far more sets than usual for your chest. An easier day would help."].waitForExistence(timeout: 60), app.debugDescription)
        XCTAssertTrue((starting("Muscles").value as? String ?? "").contains("more than usual"), app.debugDescription)
        shoot("9-warning")
        tap(app.buttons["Learn more"])
        for title in ["What FLEX saw", "How FLEX worked it out", "What to do"] {
            XCTAssertTrue(app.staticTexts[title].waitForExistence(timeout: 10), title)
        }
        app.swipeUp()
        shoot("10-advice")
        tap(app.navigationBars["Training load"].buttons.firstMatch)
        // The rest of the card still opens the muscle page.
        tap(starting("Muscles"))
        XCTAssertTrue(app.navigationBars["Muscles"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label CONTAINS 'More than usual'")).firstMatch.waitForExistence(timeout: 5), app.debugDescription)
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
