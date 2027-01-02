import XCTest

/// Uses the real database, because answers must survive a relaunch.
@MainActor
final class WelcomeTests: XCTestCase {
    private let app = XCUIApplication()

    override func setUp() async throws {
        continueAfterFailure = false
    }

    /// Milestone 3A's "done when": finishes the welcome, with a force-quit on the way.
    func testFinishesTheWelcome() {
        restart()
        let name = app.textFields["Name"]
        tap(name, timeout: 60)
        // An earlier run on the same simulator may have left a name.
        if let old = name.value as? String, old != "Name" {
            name.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: old.count))
        }
        XCTAssertFalse(app.buttons["Continue"].isEnabled, "An empty name must not be saved")
        staysAboveTheButtons(name)
        shoot("typing-name")
        name.typeText("Sam\n") // Done closes the keyboard, which would move Continue during the tap
        // An earlier run may have picked it, and a second tap takes it back.
        let female = app.buttons["Female"]
        if !female.isSelected { tap(female) }
        XCTAssertTrue(female.isSelected && !app.buttons["Male"].isSelected)
        tap(app.buttons["Continue"])
        XCTAssertTrue(app.staticTexts["How tall are you?"].waitForExistence(timeout: 10))
        tap(app.buttons["Continue"])
        XCTAssertTrue(app.staticTexts["What do you weigh?"].waitForExistence(timeout: 10))

        app.terminate()
        app.launchArguments = []
        app.launch()
        XCTAssertTrue(app.staticTexts["What do you weigh?"].waitForExistence(timeout: 60), "It must return to the same step")

        let ruler = app.descendants(matching: .any)["Body weight"].firstMatch
        XCTAssertTrue(ruler.waitForExistence(timeout: 10))
        func pounds() -> Double { (ruler.value as? String)?.split(separator: " ").first.flatMap { Double($0) } ?? 0 }
        // Marks are 12 points apart and half a pound each, so 120 points is about 5 lb.
        // More means the ruler was not showing the weight, and jumped when touched.
        let start = pounds()
        // The weight stays on a simulator, and every run adds to it. Near the end of the ruler, go back.
        let way: Double = start > 500 ? -1 : 1
        let middle = ruler.coordinate(withNormalizedOffset: CGVector(dx: 0.7, dy: 0.5))
        middle.press(
            forDuration: 0.1, thenDragTo: middle.withOffset(CGVector(dx: -120 * way, dy: 0)),
            withVelocity: .slow, thenHoldForDuration: 0.5
        )
        XCTAssertEqual((pounds() - start) * way, 5, accuracy: 1.5, "The ruler must start at the weight shown")
        let before = ruler.value as? String
        if way > 0 { ruler.swipeLeft() } else { ruler.swipeRight() }
        wait(for: [expectation(for: NSPredicate(format: "value != %@", before ?? ""), evaluatedWith: ruler)], timeout: 10)
        Thread.sleep(forTimeInterval: 2) // lets the ruler come to rest
        let weight = (ruler.value as? String)?.split(separator: " ").first.map(String.init) ?? "?"
        tap(app.buttons["Continue"])

        // The women's pictures come first, because of the answer above.
        tap(app.buttons["21 to 25 percent"])
        let percent = app.textFields["Body fat percentage"]
        XCTAssertEqual(percent.value as? String, "23")
        tap(percent)
        staysAboveTheButtons(percent)
        shoot("typing-body-fat")
        tap(app.buttons["Continue"])
        // FLEX keeps earlier answers, so a second run on the same simulator finds this one picked.
        let goal = app.buttons["Get stronger"]
        XCTAssertTrue(goal.waitForExistence(timeout: 15))
        if !goal.isSelected { tap(goal) }
        tap(app.buttons["Continue"])
        tap(app.buttons["Not now"]) // Apple Health
        XCTAssertTrue(app.staticTexts["Use your location?"].waitForExistence(timeout: 10))
        shoot("location")
        tap(app.buttons["Use my location"])
        // Apple asks only once on each simulator.
        let allow = XCUIApplication(bundleIdentifier: "com.apple.springboard").buttons["Allow While Using App"].firstMatch
        if allow.waitForExistence(timeout: 5) { allow.tap() }

        tap(app.buttons["Profile and settings"])
        for answer in ["Sam, female", weight, "About 23%", "Get stronger"] {
            let row = app.buttons.matching(NSPredicate(format: "label CONTAINS %@ OR value CONTAINS %@", answer, answer)).firstMatch
            XCTAssertTrue(row.waitForExistence(timeout: 10), "Profile must show \(answer)")
        }

        tap(app.buttons["Settings"])
        let sex = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Sex'")).firstMatch
        tap(sex)
        tap(app.buttons["Male"])
        tap(app.buttons["You"])
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label CONTAINS 'Sam, male' OR value CONTAINS 'Sam, male'")).firstMatch.waitForExistence(timeout: 10), "Settings must change it")

        app.terminate()
        app.launch()
        XCTAssertTrue(app.buttons["Dash"].waitForExistence(timeout: 60), "The welcome must show only once")
    }

    func testSkipsEveryStep() {
        restart()
        for _ in 0..<5 { tap(app.buttons["Skip"], timeout: 60) }
        tap(app.buttons["Not now"]) // Apple Health
        XCTAssertTrue(app.staticTexts["Use your location?"].waitForExistence(timeout: 10))
        tap(app.buttons["Not now"])
        XCTAssertTrue(app.buttons["Dash"].waitForExistence(timeout: 10))
    }

    func testLeavesAtTheFirstStep() {
        restart()
        tap(app.buttons["Set up later"], timeout: 60)
        XCTAssertTrue(app.buttons["Dash"].waitForExistence(timeout: 10))
    }

    /// The keyboard lifts Continue. The whole field, 16 points around its text, must end up above it with a gap.
    private func staysAboveTheButtons(_ field: XCUIElement) {
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 15), "The keyboard must open")
        let button = app.buttons["Continue"]
        var gap: CGFloat = 0
        for _ in 0..<10 {
            Thread.sleep(forTimeInterval: 0.5) // the page moves with the keyboard
            gap = button.frame.minY - field.frame.maxY - 16
            if gap >= 16, button.frame.maxY < app.keyboards.firstMatch.frame.minY { break }
        }
        XCTAssertGreaterThanOrEqual(gap, 16, "The field must stay clear of Continue")
        XCTAssertLessThan(button.frame.maxY, app.keyboards.firstMatch.frame.minY, "Continue must rise with the keyboard")
        XCTAssertGreaterThan(field.frame.minY, 130, "The field must not go under the top bar")
    }

    private func shoot(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        (attachment.name, attachment.lifetime) = (name, .keepAlways)
        add(attachment)
    }

    private func restart() {
        app.launchArguments = ["-FLEXWelcome", "restart"]
        app.launch()
    }

    private func tap(_ element: XCUIElement, timeout: TimeInterval = 15) {
        XCTAssertTrue(element.waitForExistence(timeout: timeout), "Missing: \(element)\n\(app.debugDescription)")
        element.tap()
    }
}
