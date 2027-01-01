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
            let pitch = grid.frame.width / 13 // weeks, below a line with the months
            let place = CGVector(
                dx: grid.frame.width - pitch * (CGFloat(weeksBack) + 0.5) - 2, dy: 22 + pitch * (CGFloat(row(day)) + 0.5) - 2
            )
            grid.coordinate(withNormalizedOffset: .zero).withOffset(place).tap()
            XCTAssertTrue(app.staticTexts["Push and pull"].waitForExistence(timeout: 10), app.debugDescription)
            // The rows are only made once they come near.
            for _ in 0..<4 where !app.staticTexts["Seated Cable Rows"].exists { app.swipeUp(velocity: .slow) }
            XCTAssertTrue(app.staticTexts["Seated Cable Rows"].waitForExistence(timeout: 10), app.debugDescription)
            shoot("2-day-\(start)")
        }
    }

    /// The grid turns three months at a time, and its count turns with it.
    func testTheGridTurnsInBlocks() {
        open([])
        let grid = app.descendants(matching: .any)["Activity grid"].firstMatch
        XCTAssertTrue(grid.waitForExistence(timeout: 60), app.debugDescription)
        let count = app.staticTexts.matching(NSPredicate(format: "label ENDSWITH 'days trained'")).firstMatch
        let newest = count.label
        XCTAssertFalse(app.buttons["Next 3 months"].isEnabled)
        shoot("12-newest-block")
        tap(app.buttons["Previous 3 months"])
        wait(for: [expectation(for: NSPredicate(format: "label ENDSWITH ' of 91 days trained'"), evaluatedWith: count)], timeout: 10)
        shoot("13-older-block")
        grid.swipeLeft()
        wait(for: [expectation(for: NSPredicate(format: "label == %@", newest), evaluatedWith: count)], timeout: 10)
        grid.swipeRight()
        wait(for: [expectation(for: NSPredicate(format: "label ENDSWITH ' of 91 days trained'"), evaluatedWith: count)], timeout: 10)
    }

    /// The whole way round: finish a workout, then find it in Logs.
    func testAFinishedWorkoutOpensOnItsPage() {
        open([])
        app.openStartPage()
        tap(starting("Start Push and pull"))
        tap(app.buttons["Mark warm-up 1 done"])
        tap(app.buttons["Skip rest"])
        tap(app.buttons["Mark set 1 done"])
        tap(app.buttons["Skip rest"])
        app.finishWorkout()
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
        let heart = app.buttons["Favorite Leg day"]
        XCTAssertTrue(heart.isSelected, app.debugDescription) // the demo's one favorite
        XCTAssertTrue(app.descendants(matching: .any)["Made by Alex"].firstMatch.exists, app.debugDescription)
        heart.tap()
        wait(for: [expectation(for: NSPredicate(format: "isSelected == false"), evaluatedWith: heart)], timeout: 5)
        shoot("5b-saved-page-no-heart")
        tap(app.buttons["Share workout"])
        XCTAssertTrue(app.buttons["PDF"].waitForExistence(timeout: 5), app.debugDescription)
        shoot("5e-share-menu")
        tap(app.buttons["Send to a FLEX user"])
        XCTAssertTrue(app.otherElements["ActivityListView"].waitForExistence(timeout: 20) || app.staticTexts["Leg day"].exists, app.debugDescription)
        shoot("5f-share-file")
        app.swipeDown(velocity: .fast)
        if !app.buttons["Edit"].isHittable { app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.1)).tap() }
        tap(app.buttons["Edit"])
        XCTAssertTrue(app.textFields["Workout name"].waitForExistence(timeout: 10))
        tap(app.buttons["Cancel"])
        tap(app.buttons["Start workout"])
        XCTAssertTrue(app.buttons["Finish"].waitForExistence(timeout: 15), app.debugDescription)
    }

    /// The gray labels on a workout's page, a word explained in place, and the whole dictionary (S68).
    func testTheDictionaryExplainsAWorkout() {
        app.launchArguments = ["-FLEXDemo", "YES", "-FLEXScreen", "workout-page"]
        app.launch()
        XCTAssertTrue(app.staticTexts["Workout overview"].waitForExistence(timeout: 60), app.debugDescription)
        let explain = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'What is '")).firstMatch
        for _ in 0..<4 where !(explain.exists && explain.isHittable) { app.swipeUp(velocity: .slow) }
        XCTAssertTrue(app.staticTexts["Workout details"].exists)
        shoot("14-page-labels")
        tap(explain)
        XCTAssertTrue(app.staticTexts["Combinations"].waitForExistence(timeout: 10), app.debugDescription)
        shoot("15-term-in-place")
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.1)).tap()
        XCTAssertTrue(app.staticTexts["Combinations"].waitForNonExistence(timeout: 10), app.debugDescription)
        let book = app.buttons["Dictionary"]
        for _ in 0..<4 where !(book.exists && book.isHittable) { app.swipeDown(velocity: .slow) }
        tap(book)
        XCTAssertTrue(app.buttons["Foundational"].waitForExistence(timeout: 10) && app.buttons["Foundational"].isSelected, app.debugDescription)
        shoot("16-dictionary")
        tap(app.buttons["Intensity"])
        tap(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Cluster set'")).firstMatch)
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Split a heavy set'")).firstMatch.waitForExistence(timeout: 10), app.debugDescription)
        shoot("17-term")
    }

    /// The heart on a workout's page, and the filter above the workouts (S64).
    func testFavoritesFilterTheWorkouts() {
        app.launchArguments = ["-FLEXDemo", "YES", "-FLEXScreen", "workouts"]
        app.launch()
        XCTAssertTrue(app.buttons["Create"].waitForExistence(timeout: 60), app.debugDescription)
        let filter = app.buttons["Favorites"], legs = starting("Leg day", in: app.buttons), push = starting("Push and pull", in: app.buttons)
        filter.tap()
        XCTAssertTrue(filter.isSelected)
        XCTAssertTrue(push.waitForNonExistence(timeout: 5) && legs.exists, app.debugDescription)
        shoot("5c-favorites")
        legs.tap()
        tap(app.buttons["Favorite Leg day"])
        app.navigationBars.buttons.firstMatch.tap()
        let none = app.staticTexts["No favorites yet. Open a workout and tap the heart."]
        XCTAssertTrue(none.waitForExistence(timeout: 5), app.debugDescription)
        shoot("5d-no-favorites")
        app.buttons["For you"].tap()
        XCTAssertTrue(filter.wait(for: \.isSelected, toEqual: false, timeout: 5), app.debugDescription)
        XCTAssertTrue(push.waitForExistence(timeout: 5), app.debugDescription)
    }

    /// Both blocks on the first screen, and a ready-made workout that becomes the user's own (S69).
    func testTheWorkoutsTabMixesOwnAndReadyMade() {
        app.launchArguments = ["-FLEXDemo", "YES", "-FLEXScreen", "workouts"]
        app.launch()
        let plan = starting("Upper lower 4, Active", in: app.buttons), ready = starting("Dynamic warm-up, Ready-made", in: app.buttons)
        XCTAssertTrue(plan.waitForExistence(timeout: 60), app.debugDescription)
        XCTAssertTrue(ready.waitForExistence(timeout: 10) && ready.isHittable, app.debugDescription)
        let bar = app.buttons["Logs"].frame.minY
        XCTAssertLessThan(plan.frame.maxY, bar, "The first block is whole")
        XCTAssertLessThan(app.buttons["See all workouts"].frame.maxY, bar - 150, "The second one has begun")
        XCTAssertGreaterThan(starting("Quick full body", in: app.buttons).frame.maxY, bar, "And goes on below")
        shoot("18-workouts")
        tap(app.buttons["Create"])
        XCTAssertTrue(starting("New program", in: app.buttons).waitForExistence(timeout: 5), app.debugDescription)
        Thread.sleep(forTimeInterval: 1)
        shoot("18a-create")
        XCTAssertEqual(starting("New program", in: app.buttons).frame.midX, app.frame.midX, accuracy: 2, "The choices are in the middle")
        tap(app.buttons["Close menu"])
        XCTAssertTrue(starting("New program", in: app.buttons).waitForNonExistence(timeout: 5))
        app.swipeUp()
        shoot("18b-workouts-end")
        XCTAssertTrue(starting("Quick full body", in: app.buttons).isHittable, app.debugDescription)
        tap(app.buttons["See all workouts"])
        XCTAssertTrue(app.buttons["Warm-up"].waitForExistence(timeout: 10))
        slideFilters(to: "Recovery", isLeft: true)
        tap(app.buttons["Recovery"])
        tap(starting("Cool-down stretch", in: app.buttons))
        tap(app.buttons["Favorite Cool-down stretch"])
        XCTAssertTrue(app.buttons["Favorite Cool-down stretch"].wait(for: \.isSelected, toEqual: true, timeout: 5), app.debugDescription)
        shoot("19-ready-made")
        app.navigationBars.buttons.firstMatch.tap()
        slideFilters(to: "All", isLeft: false)
        tap(app.buttons["All"])
        XCTAssertTrue(app.staticTexts["Yours"].waitForExistence(timeout: 5))
        XCTAssertTrue(starting("Cool-down stretch", in: app.buttons).waitForExistence(timeout: 5), "It is one of the user's now\n\(app.debugDescription)")
        tap(starting("Cool-down stretch", in: app.buttons))
        tap(app.buttons["Start workout"])
        XCTAssertTrue(app.buttons["Finish"].waitForExistence(timeout: 15), app.debugDescription)
    }

    private func slideFilters(to name: String, isLeft: Bool) {
        let filters = ["Favorites", "Warm-up", "Short on time", "Little equipment", "Conditioning", "Recovery"]
        for _ in 0..<4 {
            let target = app.buttons[name].frame
            if target.minX >= 0 && target.maxX <= app.frame.width { return }
            guard let middle = filters.map({ app.buttons[$0] }).first(where: { $0.exists && $0.frame.minX > 40 && $0.frame.maxX < app.frame.width }) else { return XCTFail("No filter on the screen") }
            if isLeft { middle.swipeLeft(velocity: .slow) } else { middle.swipeRight(velocity: .slow) }
        }
    }

    /// Shared pictures fill their days, and go when the user removes them (C16).
    func testTheMonthShowsSharedPictures() {
        app.launchArguments = ["-FLEXDemo", "YES", "-FLEXScreen", "logs-month"]
        app.launch()
        let days = app.buttons.matching(NSPredicate(format: "value ENDSWITH 'with your story'"))
        XCTAssertTrue(app.buttons["Previous month"].waitForExistence(timeout: 60), app.debugDescription)
        // The demo's newest workout is six days old, which can be last month.
        if !days.firstMatch.waitForExistence(timeout: 5) { app.buttons["Previous month"].tap() }
        XCTAssertTrue(days.firstMatch.waitForExistence(timeout: 10), app.debugDescription)
        shoot("9-month-stories")
        // A month without a workout says so, whatever other months had.
        for _ in 0..<2 { app.buttons["Next month"].tap() }
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH '0 of ' AND label ENDSWITH 'days trained'")).firstMatch.waitForExistence(timeout: 10), app.debugDescription)
        shoot("9b-empty-month")
        for _ in 0..<2 { app.buttons["Previous month"].tap() }
        XCTAssertTrue(days.firstMatch.waitForExistence(timeout: 10))
        let count = days.count
        days.element(boundBy: count - 1).tap()
        tap(app.buttons["Your story"])
        XCTAssertTrue(app.buttons["Close"].waitForExistence(timeout: 10), app.debugDescription)
        shoot("10-story")
        app.buttons["Close"].tap()
        XCTAssertTrue(app.buttons["Remove from FLEX"].waitForExistence(timeout: 10))
        shoot("11-story-card")
        tap(app.buttons["Remove from FLEX"])
        tap(app.buttons["Remove picture"])
        XCTAssertTrue(app.buttons["Your story"].waitForNonExistence(timeout: 10), app.debugDescription)
        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(app.buttons["Previous month"].waitForExistence(timeout: 10))
        wait(for: [expectation(for: NSPredicate(format: "count == %d", count - 1), evaluatedWith: days)], timeout: 10)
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
