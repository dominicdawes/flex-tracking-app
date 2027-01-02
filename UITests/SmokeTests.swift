import XCTest

/// The steps in docs/smoke_test.md, in order. Every step saves a picture.
@MainActor
final class SmokeTests: XCTestCase {
    private let app = XCUIApplication()

    override func setUp() async throws {
        continueAfterFailure = false
    }

    func testAWorkoutFromStartToFinish() throws {
        // 1. Start the stock workout.
        launch("NEW")
        tap(starting("Start Push and pull"), timeout: 60)
        XCTAssertTrue(app.buttons["Finish"].waitForExistence(timeout: 15))
        let clock = app.staticTexts["Workout time"].firstMatch
        XCTAssertTrue(clock.waitForExistence(timeout: 10))
        let first = value(clock)
        XCTAssertTrue(changes(clock, from: first), "The workout clock must run")
        shoot("1-started")

        // 2. Type an absolute weight.
        let weight = app.buttons["Warm-up 1 weight"]
        tap(weight)
        let field = app.textFields["Warm-up 1 weight"]
        tap(field) // typing needs the keyboard, which may open late
        field.typeText("135")
        tap(app.buttons["Close keyboard"])
        XCTAssertTrue(weight.waitForExistence(timeout: 10))
        XCTAssertTrue(value(weight).hasPrefix("135"), "Shows \(value(weight))")
        shoot("2-weight")

        // 3. The done checkbox starts the rest.
        tap(app.buttons["Mark warm-up 1 done"])
        XCTAssertTrue(app.buttons["Warm-up 1 is done"].waitForExistence(timeout: 10))
        let rest = app.buttons["Rest time"]
        XCTAssertTrue(rest.waitForExistence(timeout: 10))
        shoot("3-set-done")

        // 4 and 5. Pause holds the time, and Resume moves it again.
        tap(app.buttons["Pause rest"])
        XCTAssertTrue(app.buttons["Resume rest"].waitForExistence(timeout: 10))
        let paused = value(rest)
        Thread.sleep(forTimeInterval: 3)
        XCTAssertEqual(value(rest), paused, "Paused rest must stand still")
        shoot("4-rest-paused")
        tap(app.buttons["Resume rest"])
        XCTAssertTrue(changes(rest, from: paused), "Resumed rest must move")

        // 6. Skip.
        tap(app.buttons["Skip rest"])
        XCTAssertTrue(rest.waitForNonExistence(timeout: 10))
        XCTAssertTrue(app.buttons["Set 1 weight"].waitForExistence(timeout: 10), "The next set must be ready")
        shoot("5-rest-skipped")

        // 7. Plates: from 185 lb down to one 45 and one 10 on each side.
        tap(app.buttons["Plates"])
        let total = app.descendants(matching: .any)["Set 1 total"].firstMatch
        XCTAssertTrue(total.waitForExistence(timeout: 10))
        for size in ["45", "35", "25", "10", "5", "2.5"] {
            let remove = app.buttons["Remove \(size) pound plate"]
            for _ in 0..<8 where remove.exists && remove.isEnabled { remove.tap() }
        }
        XCTAssertTrue(value(total).hasPrefix("45 lb"), "An empty bar is 45 lb, not \(value(total))")
        tap(app.buttons["Add 45 pound plate"])
        tap(app.buttons["Add 10 pound plate"])
        XCTAssertTrue(value(total).hasPrefix("155 lb"), "Shows \(value(total))")
        XCTAssertTrue(value(total).contains("45 + 10 per side"), "Shows \(value(total))")
        shoot("6-plates")

        // 8. Back to a weight.
        tap(app.buttons["Weight"])
        XCTAssertTrue(app.buttons["Set 1 weight"].waitForExistence(timeout: 10))
        XCTAssertTrue(value(app.buttons["Set 1 weight"]).hasPrefix("155"))
        shoot("7-plates-as-weight")

        // 9. The second set. The plates took a scroll, which left the set under the header.
        app.swipeDown(velocity: .slow)
        tap(app.buttons["Mark set 1 done"])
        tap(app.buttons["Skip rest"])
        XCTAssertTrue(app.buttons["Set 1 is done"].waitForExistence(timeout: 10))
        shoot("8-two-sets")

        // 10. A force-quit loses nothing.
        app.terminate()
        launch("KEEP")
        XCTAssertTrue(app.buttons["Set 1 is done"].waitForExistence(timeout: 60), "The workout must open by itself")
        XCTAssertTrue(app.buttons["Warm-up 1 is done"].exists)
        XCTAssertTrue(starting("Warm-up 1, 135 lb").exists)
        XCTAssertTrue(starting("Set 1, 155 lb").exists)
        shoot("9-reopened")

        // 11. Finish.
        app.finishWorkout()
        let sets = app.descendants(matching: .any).matching(NSPredicate(format: "label == 'Sets' AND value == '2'")).firstMatch
        XCTAssertTrue(sets.waitForExistence(timeout: 10), "The summary must show two sets")
        shoot("10-finished")
        tap(app.buttons["Save workout"])
        XCTAssertTrue(starting("Start Push and pull").waitForExistence(timeout: 15))
        XCTAssertFalse(app.buttons["Continue workout"].exists)
    }

    /// A superset goes on to its other exercise without a rest, and says that the set was recorded.
    func testASupersetSaysWhatItRecorded() {
        launch("NEW")
        tap(starting("Start Push and pull"), timeout: 60)
        tap(app.buttons["Exercise 2, Seated Cable Rows"])
        XCTAssertTrue(app.staticTexts["Seated Cable Rows"].firstMatch.waitForExistence(timeout: 10))
        tap(app.buttons["Mark set 1 done"])
        let recorded = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'Set 1 recorded'")).firstMatch
        XCTAssertTrue(recorded.waitForExistence(timeout: 5), app.debugDescription)
        XCTAssertTrue(app.buttons["Swap Face Pull"].waitForExistence(timeout: 10) || starting("Swap Face Pull").exists, app.debugDescription)
        XCTAssertTrue(app.buttons["Mark set 1 done"].exists, "The other exercise has its own set 1")
        XCTAssertTrue(recorded.waitForNonExistence(timeout: 5), "It shows for a moment only")
        shoot("superset-next")
        tap(app.buttons["Mark set 1 done"])
        XCTAssertTrue(starting("Swap Seated Cable Rows").waitForExistence(timeout: 10), app.debugDescription)
    }

    /// The last set of a workout closes like any other. Its row once kept the height of the controls.
    func testTheLastSetCloses() {
        for list in ["NO", "YES"] {
            app.launchArguments = ["-FLEXDemo", "YES", "-FLEXScreen", "live-last", "-liveShowsList", list]
            app.launch()
            let open = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Mark set' AND label ENDSWITH 'done'")).firstMatch
            XCTAssertTrue(open.waitForExistence(timeout: 60), app.debugDescription)
            Thread.sleep(forTimeInterval: 1)
            shoot("last-set-\(list)-1")
            let name = open.label.replacingOccurrences(of: "Mark set ", with: "Set ").replacingOccurrences(of: " done", with: " is done")
            tap(open)
            XCTAssertTrue(app.staticTexts["Workout complete"].firstMatch.waitForExistence(timeout: 5), app.debugDescription)
            Thread.sleep(forTimeInterval: 2) // longer than any animation
            shoot("last-set-\(list)-2")
            let done = app.buttons[name].firstMatch, addSet = app.buttons["Add set"].firstMatch
            XCTAssertTrue(done.exists && addSet.exists, app.debugDescription)
            XCTAssertLessThan(addSet.frame.minY - done.frame.maxY, 60, "The row kept the height of its controls")
            // One more set: the sign folds away while the list gets a new row, and leaves no space either.
            let first = app.buttons["Warm-up 1 is done"].firstMatch, sign = app.staticTexts["Workout complete"].firstMatch
            let signHeight = sign.frame.height, before = first.frame.minY
            tap(addSet)
            Thread.sleep(forTimeInterval: 2)
            shoot("last-set-\(list)-3")
            XCTAssertFalse(sign.exists, app.debugDescription)
            XCTAssertLessThan(first.frame.minY, before - signHeight / 2, "The sign kept its height")
        }
    }

    /// The sign comes with the last set, goes when there is more to do, and stops nobody.
    func testTheLastSetSaysWorkoutComplete() {
        app.launchArguments = ["-FLEXDemo", "YES", "-FLEXScreen", "live-complete", "-liveShowsList", "NO"] // another test may have left the list on
        app.launch()
        let sign = app.staticTexts["Workout complete"].firstMatch
        XCTAssertTrue(sign.waitForExistence(timeout: 60), app.debugDescription)
        shoot("complete")
        let addSet = app.buttons["Add set"].firstMatch
        for _ in 0..<4 where !(addSet.exists && addSet.isHittable) { app.swipeUp() } // below eight sets on a small iPhone
        tap(addSet)
        let addExercise = app.buttons["Add exercise"].firstMatch
        for _ in 0..<4 where !addExercise.exists { app.swipeUp() }
        XCTAssertTrue(addExercise.exists)
        let name = app.staticTexts["Burpees"].firstMatch
        // The sign's place is at the top.
        app.swipeDown()
        app.swipeDown()
        XCTAssertTrue(name.waitForExistence(timeout: 10))
        XCTAssertTrue(sign.waitForNonExistence(timeout: 10), "One more set means the workout goes on")
        XCTAssertTrue(app.buttons["Finish"].exists)
    }

    /// The ring logs a station when the user taps Done, and none when they skip it.
    func testAnIntervalBlockRuns() throws {
        app.launchArguments = ["-FLEXDemo", "YES", "-FLEXScreen", "interval"]
        app.launch()
        let ring = app.descendants(matching: .any)["Work"].firstMatch
        XCTAssertTrue(ring.waitForExistence(timeout: 60))
        shoot("ring-1-work")
        XCTAssertTrue(changes(ring, from: value(ring)), "The ring must count down")
        tap(app.buttons["Pause"])
        XCTAssertTrue(app.buttons["Resume"].waitForExistence(timeout: 10))
        shoot("ring-2-paused")
        tap(app.buttons["Resume"])
        tap(app.buttons["Done"])
        let isResting = app.descendants(matching: .any)["Rest"].firstMatch.waitForExistence(timeout: 10)
        shoot("ring-3-rest") // first, so a failure shows what was on the screen
        XCTAssertTrue(isResting, app.debugDescription)
        tap(app.buttons["Skip"])
        XCTAssertTrue(ring.waitForExistence(timeout: 10))
        tap(app.buttons["Workout options"])
        tap(app.buttons["Stop block"])
        tap(app.buttons["Stop now"])
        XCTAssertTrue(app.buttons["Set 1 is done"].waitForExistence(timeout: 10), "The finished station must be logged")
        shoot("ring-4-logged")
    }

    // MARK: Helpers

    private func launch(_ demo: String) {
        app.launchArguments = ["-FLEXDemo", demo, "-FLEXScreen", "start"]
        app.launch()
    }

    private func starting(_ label: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", label)).firstMatch
    }

    private func value(_ element: XCUIElement) -> String { element.value as? String ?? "" }

    private func changes(_ element: XCUIElement, from old: String) -> Bool {
        for _ in 0..<20 {
            if value(element) != old { return true }
            Thread.sleep(forTimeInterval: 0.5)
        }
        return false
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
        let file = URL(filePath: folder).appending(path: "uitest-smoke-\(name).png")
        XCTAssertNoThrow(try screenshot.pngRepresentation.write(to: file))
    }
}
