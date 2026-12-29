import XCTest

/// The Logs tab: the activity grid, the list and a finished workout's page (S15, S57).
@MainActor
final class HistoryTests: XCTestCase {
    private let app = XCUIApplication()

    override func setUp() async throws {
        continueAfterFailure = false
    }

    /// Demo history ends six days ago, with one workout on that day.
    func testATrainedDayOpensItsWorkout() {
        for start in ["sunday", "monday"] {
            open(["-weekStart", start])
            let grid = app.descendants(matching: .any)["Activity grid"].firstMatch
            XCTAssertTrue(grid.waitForExistence(timeout: 60), app.debugDescription)
            shoot("1-grid-\(start)")

            let calendar = Calendar.current, first = start == "monday" ? 2 : 1
            func row(_ date: Date) -> Int { (calendar.component(.weekday, from: date) - first + 7) % 7 }
            let day = calendar.date(byAdding: .day, value: -6, to: .now)!
            // Six days ago is in this week only on the week's last day.
            let weeksBack = row(.now) == 6 ? 0 : 1
            let pitch = grid.frame.height / 7
            let place = CGVector(
                dx: grid.frame.width - pitch * (CGFloat(weeksBack) + 0.5) - 2, dy: pitch * (CGFloat(row(day)) + 0.5) - 2
            )
            grid.coordinate(withNormalizedOffset: .zero).withOffset(place).tap()
            XCTAssertTrue(app.staticTexts["Push and pull"].waitForExistence(timeout: 10), app.debugDescription)
            XCTAssertTrue(app.staticTexts["Seated Cable Rows"].waitForExistence(timeout: 10), app.debugDescription)
            shoot("2-day-\(start)")
        }
    }

    /// The whole way round: finish a workout, then find it in Logs.
    func testAFinishedWorkoutOpensOnItsPage() {
        open([])
        tap(app.buttons["Start"])
        tap(starting("Start Push and pull"))
        tap(app.buttons["Mark warm-up 1 done"])
        tap(app.buttons["Skip rest"])
        tap(app.buttons["Mark set 1 done"])
        tap(app.buttons["Skip rest"])
        tap(app.buttons["Finish"])
        tap(app.buttons["Save workout"])
        XCTAssertTrue(app.buttons["Logs"].waitForExistence(timeout: 15))
        tap(app.buttons["Logs"])
        // The new one is first, and the only one with two sets.
        let row = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Push and pull' AND label CONTAINS ' 2 sets'")).firstMatch
        tap(row)
        XCTAssertTrue(starting("Finished ", in: app.staticTexts).waitForExistence(timeout: 10), app.debugDescription)
        let sets = app.descendants(matching: .any).matching(NSPredicate(format: "label == 'Sets' AND value == '2'")).firstMatch
        XCTAssertTrue(sets.exists, app.debugDescription)
        shoot("3-finished-page")
        app.swipeUp()
        shoot("4-finished-sets")
    }

    func testASavedWorkoutStartsFromItsPage() {
        app.launchArguments = ["-FLEXDemo", "YES", "-FLEXScreen", "workout-page"]
        app.launch()
        XCTAssertTrue(app.buttons["Edit"].waitForExistence(timeout: 60), app.debugDescription)
        shoot("5-saved-page")
        tap(app.buttons["Edit"])
        XCTAssertTrue(app.textFields["Workout name"].waitForExistence(timeout: 10))
        tap(app.buttons["Cancel"])
        tap(app.buttons["Start workout"])
        XCTAssertTrue(app.buttons["Finish"].waitForExistence(timeout: 15), app.debugDescription)
    }

    /// A word from a note finds its workout (M13).
    func testSearchFindsANote() {
        open([])
        tap(app.buttons["Search notes"])
        let field = app.searchFields.firstMatch
        tap(field)
        field.typeText("zzz")
        XCTAssertTrue(app.staticTexts["No notes found"].waitForExistence(timeout: 10), app.debugDescription)
        shoot("6-no-notes")
        field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 3) + "GRIP elbow")
        let note = app.buttons.matching(NSPredicate(format: "label CONTAINS 'wider grip'")).firstMatch
        XCTAssertTrue(note.waitForExistence(timeout: 10), app.debugDescription)
        shoot("7-notes-found")
        tap(note)
        XCTAssertTrue(starting("Finished ", in: app.staticTexts).waitForExistence(timeout: 10), app.debugDescription)
        shoot("8-note-workout")
    }

    // MARK: Helpers

    private func open(_ options: [String]) {
        app.launchArguments = ["-FLEXDemo", "YES", "-FLEXScreen", "logs"] + options
        app.launch()
    }

    private func starting(_ label: String, in query: XCUIElementQuery? = nil) -> XCUIElement {
        (query ?? app.buttons).matching(NSPredicate(format: "label BEGINSWITH %@", label)).firstMatch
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
        let file = URL(filePath: folder).appending(path: "uitest-history-\(name).png")
        XCTAssertNoThrow(try screenshot.pngRepresentation.write(to: file))
    }
}
