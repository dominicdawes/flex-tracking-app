import XCTest

/// Finds controls by their accessibility labels, as VoiceOver does.
@MainActor
final class WorkoutBuilderTests: XCTestCase {
    private let app = XCUIApplication()

    override func setUp() async throws {
        continueAfterFailure = false
    }

    /// Milestone 2's "done when": a superset workout with "Grant Rows".
    /// Lifts and sprints in one workout: both kinds of block are offered first.
    func testPicksHybridTraining() {
        app.launchArguments = ["-FLEXDemo", "YES", "-FLEXScreen", "workouts"]
        app.launch()
        XCTAssertTrue(app.buttons["Create"].waitForExistence(timeout: 60))
        tap(app.buttons["Create"])
        tap(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'New workout'")).firstMatch)
        let type = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Type'")).firstMatch
        XCTAssertTrue(type.waitForExistence(timeout: 15), app.debugDescription)
        type.tap()
        XCTAssertTrue(app.buttons["Hybrid training"].waitForExistence(timeout: 10), app.debugDescription)
        for name in ["Sport-specific", "Mobility", "Pilates", "Recovery"] { XCTAssertTrue(app.buttons[name].exists, name) }
        types("1-types")
        app.buttons["Hybrid training"].tap()
        XCTAssertTrue(app.buttons["Add block"].waitForExistence(timeout: 10))
        app.buttons["Add block"].tap()
        XCTAssertTrue(app.buttons["Tempo sprints"].waitForExistence(timeout: 10), app.debugDescription)
        XCTAssertTrue(app.buttons["Straight sets"].exists)
        types("2-hybrid-blocks")
    }

    /// The areas of the body filter the library, and make way for a muscle outside them.
    func testTheLibraryFiltersByArea() {
        app.launchArguments = ["-FLEXDemo", "YES", "-FLEXScreen", "library"]
        app.launch()
        let count = app.staticTexts.matching(NSPredicate(format: "label ENDSWITH ' exercises'")).firstMatch, chest = app.buttons["Chest group"]
        XCTAssertTrue(chest.waitForExistence(timeout: 60), app.debugDescription)
        let all = count.label
        chest.tap()
        XCTAssertTrue(chest.isSelected)
        wait(for: [expectation(for: NSPredicate(format: "label != %@", all), evaluatedWith: count)], timeout: 5)
        XCTAssertLessThan(Int(count.label.split(separator: " ")[0]) ?? .max, Int(all.split(separator: " ")[0]) ?? 0)
        types("3-library-chest")
        app.buttons["Muscle filter"].tap()
        XCTAssertTrue(app.buttons["Biceps"].waitForExistence(timeout: 5), app.debugDescription)
        app.buttons["Biceps"].tap()
        wait(for: [expectation(for: NSPredicate(format: "isSelected == false"), evaluatedWith: chest)], timeout: 5)
        app.buttons["Muscle filter"].tap()
        app.buttons["Any"].tap()
        wait(for: [expectation(for: NSPredicate(format: "label == %@", all), evaluatedWith: count)], timeout: 5)
    }

    /// The demo has three bookmarks.
    func testBookmarksFilterTheLibrary() {
        app.launchArguments = ["-FLEXDemo", "YES", "-FLEXScreen", "library"]
        app.launch()
        let filter = app.buttons["Bookmarks"]
        XCTAssertTrue(filter.waitForExistence(timeout: 60), app.debugDescription)
        filter.tap()
        XCTAssertTrue(filter.isSelected)
        XCTAssertTrue(app.staticTexts["3 exercises"].waitForExistence(timeout: 5), app.debugDescription)
        types("3-library-bookmarks")
        app.buttons["Bookmark Barbell Squat"].tap() // off, so it leaves the list
        XCTAssertTrue(app.staticTexts["2 exercises"].waitForExistence(timeout: 5), app.debugDescription)
        filter.tap()
        app.searchFields.firstMatch.tap()
        app.searchFields.firstMatch.typeText("barbell squat")
        let squat = app.buttons["Bookmark Barbell Squat"]
        XCTAssertTrue(squat.waitForExistence(timeout: 5), app.debugDescription)
        XCTAssertFalse(squat.isSelected)
        squat.tap()
        wait(for: [expectation(for: NSPredicate(format: "isSelected == true"), evaluatedWith: squat)], timeout: 5)
        // The bookmark did not open the exercise, and its page shows the same one.
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Barbell Squat,'")).firstMatch.tap()
        XCTAssertTrue(app.buttons["Add to workout"].waitForExistence(timeout: 10), app.debugDescription)
        let onPage = app.navigationBars.buttons["Bookmark Barbell Squat"]
        XCTAssertTrue(onPage.waitForExistence(timeout: 5) && onPage.isSelected, app.debugDescription)
    }

    /// The motion, tempo and cues, between the movement and the alternates.
    func testAnExerciseHasADescription() {
        app.launchArguments = ["-FLEXDemo", "YES", "-FLEXScreen", "library"]
        app.launch()
        tap(app.buttons["New exercise"])
        type("Jibber Jacks", into: app.textFields["Exercise name"])
        app.swipeDown() // the keyboard goes
        openGroup("Back group")
        tap(reveal(app.buttons["Lats"]))
        // A field with several lines is a text view on some versions of iOS.
        let field = app.descendants(matching: .any).matching(NSPredicate(format: "label == 'Description' AND elementType IN %@", [XCUIElement.ElementType.textField.rawValue, XCUIElement.ElementType.textView.rawValue])).firstMatch
        for _ in 0..<5 where !(field.exists && field.isHittable) { app.swipeUp(velocity: .slow) }
        types("4-description-empty")
        type("Lower for 3 seconds, then jump.", into: field)
        types("5-description")
        tap(app.navigationBars["New exercise"].buttons["Save"])
        type("jibber", into: app.searchFields.firstMatch)
        tap(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Jibber Jacks'")).firstMatch)
        XCTAssertTrue(app.staticTexts["Lower for 3 seconds, then jump."].waitForExistence(timeout: 10), app.debugDescription)
        types("6-description-shown")
    }

    private func types(_ name: String) {
        guard let folder = ProcessInfo.processInfo.environment["SHOTS_DIR"] else { return }
        try? app.screenshot().pngRepresentation.write(to: URL(filePath: folder).appending(path: "uitest-types-\(name).png"))
    }

    func testBuildsASupersetWithGrantRows() throws {
        app.launchArguments = ["-FLEXDemo", "YES", "-FLEXScreen", "workouts"]
        app.launch()
        tap(app.buttons["Create"])
        tap(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'New workout'")).firstMatch)
        type("Back day", into: app.textFields["Workout name"])
        tap(app.buttons["Add block"])
        shoot("1-pick-a-block")
        tap(app.buttons["Superset"])
        XCTAssertFalse(app.buttons["Save"].isEnabled, "An empty superset must not be saved")

        tap(app.buttons["Add exercise to Superset"])
        tap(app.buttons["New exercise"])
        type("Grant Rows", into: app.textFields["Exercise name"])
        openGroup("Back group")
        tap(reveal(app.buttons["Lats"]))
        XCTAssertEqual(app.buttons["Lats"].value as? String, "Primary")
        openGroup("Arms group")
        XCTAssertFalse(app.buttons["Lats"].exists, "Only one group is open")
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label == 'Back group' AND value == 'Primary'")).firstMatch.exists)
        tap(reveal(app.buttons["Biceps"]))
        tap(app.buttons["Biceps"])
        XCTAssertEqual(app.buttons["Biceps"].value as? String, "Secondary")
        shoot("2-create-grant-rows")
        // The workout behind this sheet has a Save button too.
        tap(app.navigationBars["New exercise"].buttons["Save"])

        XCTAssertTrue(app.staticTexts["Grant Rows"].waitForExistence(timeout: 10))
        tap(app.buttons["Add exercise to Superset"])
        type("face pull", into: app.searchFields.firstMatch)
        shoot("3-search-the-library")
        tap(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Face Pull'")).firstMatch)
        XCTAssertTrue(app.staticTexts["Face Pull"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["Add exercise to Superset"].exists, "A superset holds two exercises")
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 10), "The keyboard must stay away after picking")
        shoot("4-superset")

        tap(app.buttons["Change order"])
        let handles = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Reorder'"))
        XCTAssertTrue(handles.firstMatch.waitForExistence(timeout: 10))
        // iOS adds the row's delete button to its label.
        func row(_ name: String) -> XCUIElement {
            app.staticTexts.matching(NSPredicate(format: "label IN %@", [name, "Remove, \(name)"])).firstMatch
        }
        let grant = row("Grant Rows"), face = row("Face Pull")
        XCTAssertTrue(face.waitForExistence(timeout: 10))
        XCTAssertLessThan(grant.frame.minY, face.frame.minY)
        handles.element(boundBy: 2).press(
            forDuration: 1, thenDragTo: handles.element(boundBy: 1), withVelocity: .slow, thenHoldForDuration: 0.5
        )
        shoot("5-reordered")
        XCTAssertGreaterThan(grant.frame.minY, face.frame.minY, "Dragging a handle must change the order")
        tap(app.buttons["Done"])

        tap(app.buttons["Save"])
        tap(reveal(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Back day'")).firstMatch))
        XCTAssertTrue(app.staticTexts["Grant Rows"].waitForExistence(timeout: 10))
        shoot("6-saved-workout")
    }

    /// Uses the real database, which the demo screens never touch.
    func testExercisesSurviveARelaunch() throws {
        let name = "Saved Row \(Int(Date().timeIntervalSince1970))"
        app.launchArguments = ["-FLEXScreen", "workouts"]
        app.launch()
        tap(app.buttons["Library and more"], timeout: 60)
        tap(app.buttons["Create exercise"])
        // Return closes the keyboard, which would cover the muscles.
        type(name + "\n", into: app.textFields["Exercise name"])
        shoot("muscle-groups-1-closed")
        openGroup("Back group")
        tap(reveal(app.buttons["Lats"]))
        XCTAssertEqual(app.buttons["Lats"].value as? String, "Primary")
        shoot("muscle-groups-2-back")
        openGroup("Neck group") // the last card
        XCTAssertTrue(reveal(app.buttons["Neck"]).isHittable)
        openGroup("Legs group")
        XCTAssertTrue(app.buttons["Tibialis"].exists)
        shoot("muscle-groups-3-legs")
        openGroup("Core group") // its parts show before a pick
        XCTAssertFalse(app.buttons["Abdominals (general)"].isSelected)
        shoot("muscle-groups-4-core")
        tap(reveal(app.buttons["Lower abs"]))
        XCTAssertEqual(app.buttons["Core group"].value as? String, "Primary")
        XCTAssertTrue(app.buttons["Lower abs"].isSelected)
        XCTAssertFalse(app.buttons["Abdominals (general)"].isSelected)
        shoot("muscle-parts-1-editor")
        tap(app.buttons["Save"])
        XCTAssertTrue(app.textFields["Exercise name"].waitForNonExistence(timeout: 10))

        app.terminate()
        app.launchArguments = ["-FLEXScreen", "library"]
        app.launch()
        type(name, into: app.searchFields.firstMatch)
        tap(app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", name)).firstMatch)
        XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'Lower abs'")).firstMatch.waitForExistence(timeout: 10))
        shoot("muscle-parts-2-saved")
    }

    // MARK: Helpers

    private func tap(_ element: XCUIElement, timeout: TimeInterval = 15) {
        XCTAssertTrue(element.waitForExistence(timeout: timeout), "Missing: \(element)\n\(app.debugDescription)")
        element.tap()
    }

    private func type(_ text: String, into field: XCUIElement) {
        tap(field)
        field.typeText(text)
    }

    /// Swipes along the row of muscle groups to a card, and opens it.
    private func openGroup(_ name: String) {
        // The library behind this sheet has the same cards, as a filter without a value.
        let picks = NSPredicate(format: "label == %@ AND value != ''", name)
        let card = app.buttons.matching(picks).firstMatch
        let row = app.scrollViews.containing(NSPredicate(format: "label == 'Back group' AND value != ''")).firstMatch
        // By its place, because Xcode 26 cannot always say whether a scroll view can be touched.
        XCTAssertTrue(row.waitForExistence(timeout: 10), app.debugDescription)
        func isInReach() -> Bool {
            let keys = app.keyboards.firstMatch
            return row.exists && row.frame.maxY < (keys.exists ? keys.frame.minY - 60 : app.frame.height * 0.85) // 60 for its suggestions
        }
        for _ in 0..<6 where !isInReach() { app.swipeUp(velocity: .slow) }
        func slide(from start: CGFloat, to end: CGFloat) {
            let y = row.frame.midY, origin = app.coordinate(withNormalizedOffset: .zero)
            origin.withOffset(CGVector(dx: app.frame.width * start, dy: y))
                .press(forDuration: 0.05, thenDragTo: origin.withOffset(CGVector(dx: app.frame.width * end, dy: y)))
        }
        for _ in 0..<5 where !card.isHittable { slide(from: 0.8, to: 0.2) }
        for _ in 0..<5 where !card.isHittable { slide(from: 0.2, to: 0.8) }
        tap(card)
        XCTAssertTrue(card.wait(for: \.isSelected, toEqual: true, timeout: 5), "\(name) must open")
    }

    /// Scrolls down until the element can be tapped.
    private func reveal(_ element: XCUIElement) -> XCUIElement {
        _ = element.waitForExistence(timeout: 3)
        // By its place: on Xcode 26, asking whether a button off the screen can be tapped fails the test.
        func isInView() -> Bool {
            guard element.exists else { return false }
            let place = element.frame.midY, keyboard = app.keyboards.firstMatch
            return place.isFinite && place > 110 && place < (keyboard.exists ? keyboard.frame.minY - 30 : app.frame.maxY - 110)
        }
        Thread.sleep(forTimeInterval: 0.6) // a list may still be moving
        for _ in 0..<6 where !isInView() { app.swipeUp(velocity: .slow) }
        return element
    }

    /// Saves a picture for the CI report, and in the test results.
    private func shoot(_ name: String) {
        let screenshot = XCUIScreen.main.screenshot()
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
        guard let folder = ProcessInfo.processInfo.environment["SHOTS_DIR"] else { return }
        let file = URL(filePath: folder).appending(path: "uitest-\(name).png")
        XCTAssertNoThrow(try screenshot.pngRepresentation.write(to: file))
    }
}
