import XCTest

/// The rows of docs/TIMERS.md that need a finger: stray taps, wrong turns and
/// closing FLEX, while a rest runs.
@MainActor
final class TimerTests: XCTestCase {
    private let app = XCUIApplication()
    private var rest: XCUIElement { app.buttons["Rest time"] }

    override func setUp() async throws {
        continueAfterFailure = false
    }

    /// Rows F1 to F3: nobody has touched the workout for 15 minutes, and for 30.
    func testAForgottenWorkoutAsksAndEnds() {
        launch("YES", screen: "live-quiet")
        let question = app.alerts["Still training?"]
        XCTAssertTrue(question.waitForExistence(timeout: 60), app.debugDescription)
        shoot("quiet-1-question")
        tap(question.buttons["Keep training"])
        XCTAssertTrue(question.waitForNonExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Minimize workout"].waitForExistence(timeout: 5), "The workout must go on")
        app.terminate()

        launch("YES", screen: "live-quiet")
        XCTAssertTrue(question.waitForExistence(timeout: 60))
        tap(question.buttons["End workout"])
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Ends at your last set'")).firstMatch.waitForExistence(timeout: 10), app.debugDescription)
        shoot("quiet-2-finish")
        tap(app.buttons["Save workout"])
        XCTAssertTrue(app.buttons["Save workout"].waitForNonExistence(timeout: 10))
        app.terminate()

        launch("YES", screen: "live-forgotten")
        let ended = app.alerts["Workout ended"]
        XCTAssertTrue(ended.waitForExistence(timeout: 60), app.debugDescription)
        shoot("quiet-3-ended")
        tap(ended.buttons["OK"])
        XCTAssertFalse(app.buttons["Continue workout"].exists)
    }

    func testTheRestSurvivesStrayTapsAndNavigation() throws {
        launch("NEW")
        tap(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Start Push and pull'")).firstMatch, timeout: 60)

        // Tick, untick and tick again: always one rest, from the start.
        tap(app.buttons["Mark warm-up 1 done"])
        XCTAssertTrue(rest.waitForExistence(timeout: 10))
        tap(app.buttons["Warm-up 1 is done"])
        XCTAssertTrue(rest.waitForNonExistence(timeout: 10), "Unticking must end the rest")
        tap(app.buttons["Mark warm-up 1 done"])
        XCTAssertTrue(rest.waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'Up next'")).firstMatch.exists, app.debugDescription)
        shoot("1-up-next")

        // More time, so that the rest lasts for the whole test.
        for _ in 0..<12 { app.buttons["15 seconds more"].tap() }
        app.buttons["15 seconds less"].tap()
        var clock = Clock(seconds: seconds(), at: .now)
        XCTAssertGreaterThan(clock.seconds, 180)

        // Into the dial by accident, and out again.
        rest.tap()
        tap(app.buttons["Cancel"])
        check(&clock, "the dial")

        // Forward and back.
        tap(reveal(app.buttons["Next"]))
        XCTAssertTrue(rest.waitForExistence(timeout: 10))
        tap(reveal(app.buttons["Previous"]))
        check(&clock, "another exercise")

        // Out of the workout, through every tab, and back in.
        tap(app.buttons["Minimize workout"])
        for tab in ["Dash", "Logs", "Workouts"] { tap(app.buttons[tab]) }
        shoot("2-minimized")
        tap(app.buttons["Back to Push and pull"])
        check(&clock, "the tabs")

        // Behind another app, then killed.
        XCUIDevice.shared.press(.home)
        Thread.sleep(forTimeInterval: 5)
        app.activate()
        check(&clock, "the Home Screen")
        app.terminate()
        launch("KEEP")
        if !rest.waitForExistence(timeout: 30) { tap(app.buttons["Continue workout"]) }
        check(&clock, "a force-quit")

        // A double tap on pause is a pause and a resume.
        app.buttons["Pause rest"].doubleTap()
        XCTAssertTrue(app.buttons["Pause rest"].waitForExistence(timeout: 10))
        check(&clock, "a double tap on pause")

        // A double tap on Skip only skips.
        let done = value(app.progressIndicators["Sets done"])
        app.buttons["Skip rest"].doubleTap()
        XCTAssertTrue(rest.waitForNonExistence(timeout: 10))
        XCTAssertEqual(value(app.progressIndicators["Sets done"]), done, "The second tap must not tick a set")
        shoot("3-skipped")

        // Straight on to the next set: the old rest closes, and a new one starts.
        tap(app.buttons["Mark set 1 done"])
        XCTAssertTrue(rest.waitForExistence(timeout: 10))
        Thread.sleep(forTimeInterval: 15) // well below a new rest, also when a busy Mac reads it late
        let before = seconds()
        tap(app.buttons["Mark set 2 done"])
        XCTAssertTrue(app.buttons["Set 2 is done"].waitForExistence(timeout: 10))
        XCTAssertGreaterThan(seconds(), before, "The next set starts its own rest")
    }

    /// A workout that ends right after it started was a mistake.
    func testAWorkoutStartedByMistakeGoesAway() {
        app.launchArguments = ["-FLEXDemo", "YES", "-FLEXScreen", "start"]
        app.launch()
        let start = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Start Push and pull'")).firstMatch
        tap(start)
        tap(app.buttons["Finish"])
        XCTAssertTrue(start.waitForExistence(timeout: 10), "Nothing was logged, so it closes without a question")
        XCTAssertFalse(app.buttons["Continue workout"].exists)

        // With a set, FLEX never throws anything away by itself.
        tap(start)
        tap(app.buttons["Mark warm-up 1 done"])
        tap(app.buttons["Finish"])
        XCTAssertTrue(app.alerts["Discard this workout?"].waitForExistence(timeout: 5), app.debugDescription)
        shoot("timer-short-question")
        tap(app.buttons["Keep training"])
        XCTAssertTrue(app.buttons["Warm-up 1 is done"].waitForExistence(timeout: 5))
        tap(app.buttons["Finish"])
        tap(app.alerts.buttons["Discard"])
        XCTAssertTrue(start.waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["Continue workout"].exists)
    }

    // MARK: Helpers

    private struct Clock {
        var seconds: Int
        var at: Date
    }

    /// One set folds shut while the other opens, also when the user taps faster than that (M6).
    func testOneSetIsOpenAtATime() {
        app.launchArguments = ["-FLEXDemo", "YES", "-FLEXScreen", "live"]
        app.launch()
        func row(_ set: Int) -> XCUIElement { app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Set \(set), '")).firstMatch }
        XCTAssertTrue(row(2).waitForExistence(timeout: 60), app.debugDescription)
        // Set 2 is open at first. Set 3 may start below the screen, where the list has no rows yet.
        func gap() -> CGFloat { row(2).frame.minY - row(1).frame.maxY }
        for set in [1, 2, 1] {
            row(set).tap()
            XCTAssertTrue(row(set).wait(for: \.isSelected, toEqual: true, timeout: 5), app.debugDescription)
            Thread.sleep(forTimeInterval: 0.8)
            if set == 1 { XCTAssertGreaterThan(gap(), 200, "The open set has its editor below it") } else { XCTAssertLessThan(gap(), 40, "The closed one leaves no gap") }
        }
        XCTAssertFalse(row(2).isSelected)
        for _ in 0..<3 { for set in [1, 2] { row(set).tap() } }
        Thread.sleep(forTimeInterval: 1)
        XCTAssertTrue(row(2).isSelected && !row(1).isSelected)
        XCTAssertLessThan(gap(), 40)
    }

    /// A rest that counts up gets a limit from the ruler, and loses it again (M12).
    func testARestGetsALimitOnTheFly() {
        launch("YES", screen: "live-limit")
        let ruler = app.descendants(matching: .any)["Rest limit"].firstMatch, set = app.buttons["Set limit"]
        func dial() -> XCUIElement { app.otherElements.matching(NSPredicate(format: "label == 'Rest limit' AND value != ''")).firstMatch }
        XCTAssertTrue(set.waitForExistence(timeout: 60), app.debugDescription)
        XCTAssertTrue(ruler.exists)
        XCTAssertEqual(value(dial()), "1 min 30 s", app.debugDescription)
        shoot("limit-1-dial")
        dial().swipeLeft(velocity: .slow)
        Thread.sleep(forTimeInterval: 1.5) // it glides to a tick
        let picked = value(dial())
        XCTAssertNotEqual(picked, "1 min 30 s", "The ruler must follow the finger")
        XCTAssertTrue(picked.contains("min"), picked)
        shoot("limit-2-moved")
        tap(set)
        XCTAssertTrue(app.buttons["15 seconds more"].waitForExistence(timeout: 10), "It counts down now")
        XCTAssertGreaterThan(seconds(), 80)

        // The same dial takes the limit away.
        rest.tap()
        tap(app.buttons["No limit, count up"])
        XCTAssertTrue(app.buttons["Set a rest limit"].waitForExistence(timeout: 10))
        XCTAssertLessThan(seconds(), 80, "It counts up from where it was")
        shoot("limit-3-counts-up")
        tap(app.buttons["Set a rest limit"])
        XCTAssertTrue(set.waitForExistence(timeout: 10))
        tap(app.buttons["Cancel"])
        XCTAssertTrue(app.buttons["Set a rest limit"].waitForExistence(timeout: 10))
    }

    /// The weight turns on a ruler, and the keypad takes any other number (M6).
    func testTheWeightTurnsAndCanBeTyped() {
        launch("YES", screen: "live")
        let number = app.buttons["Set 2 weight"], ruler = app.otherElements["Set 2 weight ruler"]
        func pounds() -> Double { value(number).split(separator: " ").first.flatMap { Double($0) } ?? -1 }
        XCTAssertTrue(number.waitForExistence(timeout: 60), app.debugDescription)
        XCTAssertEqual(pounds(), 185)
        XCTAssertFalse(app.buttons["More: Set 2 weight"].exists, "The ruler takes the place of − and +")
        XCTAssertTrue(app.buttons["More: Set 2 reps"].exists, "Reps keep theirs")
        // Marks are 14 points and 5 lb apart.
        func drag(_ points: CGFloat) {
            let middle = ruler.coordinate(withNormalizedOffset: CGVector(dx: 0.6, dy: 0.6))
            middle.press(forDuration: 0.1, thenDragTo: middle.withOffset(CGVector(dx: points, dy: 0)), withVelocity: .slow, thenHoldForDuration: 0.5)
            Thread.sleep(forTimeInterval: 1)
        }
        shoot("weight-1-ruler")
        drag(-70)
        XCTAssertEqual(pounds(), 207.5, accuracy: 8) // the first points only start the scroll
        let turned = pounds()
        XCTAssertEqual(turned.truncatingRemainder(dividingBy: 5), 0)
        XCTAssertEqual(value(ruler), value(number), "The needle and the number agree")
        shoot("weight-2-turned")

        number.tap()
        let field = app.textFields["Set 2 weight"]
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 10), "One tap brings the keypad")
        XCTAssertTrue(app.keyboards.keys["7"].exists && !app.keyboards.keys["q"].exists, "Only numbers")
        field.typeText("57.5")
        shoot("weight-3-keypad")
        tap(app.buttons["Close keyboard"])
        XCTAssertTrue(number.waitForExistence(timeout: 10))
        XCTAssertEqual(pounds(), 57.5, "The ruler must not round what was typed")
        shoot("weight-4-typed")
        drag(70)
        XCTAssertEqual(pounds(), 35, accuracy: 8)
        XCTAssertEqual(pounds().truncatingRemainder(dividingBy: 5), 0)

        app.swipeUp(velocity: .slow)
        Thread.sleep(forTimeInterval: 1)
        shoot("weight-6-soft-edge")
        app.swipeDown(velocity: .slow)
        // Ticked while the ruler still glides: the set keeps what the needle shows.
        ruler.swipeLeft(velocity: .fast)
        app.buttons["Mark set 2 done"].tap()
        XCTAssertTrue(app.buttons["Set 2 is done"].waitForExistence(timeout: 10))
        Thread.sleep(forTimeInterval: 1)
        XCTAssertFalse(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Set 2, 0 lb'")).firstMatch.exists)
        shoot("weight-5-done")
    }

    /// The rest must have gone on by exactly the time that passed.
    private func check(_ clock: inout Clock, _ after: String) {
        XCTAssertTrue(rest.waitForExistence(timeout: 15), "The rest is gone after \(after)\n\(app.debugDescription)")
        let now = seconds(), expected = clock.seconds - Int(Date().timeIntervalSince(clock.at).rounded())
        XCTAssertLessThanOrEqual(abs(now - expected), 2, "After \(after) the rest shows \(now) s instead of \(expected) s")
        clock = Clock(seconds: now, at: .now)
    }

    /// "1:23"
    private func seconds() -> Int { value(rest).split(separator: ":").compactMap { Int($0) }.reduce(0) { $0 * 60 + $1 } }

    private func value(_ element: XCUIElement) -> String { element.value as? String ?? "" }

    private func launch(_ demo: String, screen: String = "start") {
        app.launchArguments = ["-FLEXDemo", demo, "-FLEXScreen", screen, "-liveShowsList", "NO"] // one exercise at a time, whatever another test left behind
        app.launch()
    }

    private func tap(_ element: XCUIElement, timeout: TimeInterval = 15) {
        XCTAssertTrue(element.waitForExistence(timeout: timeout), "Missing: \(element)\n\(app.debugDescription)")
        element.tap()
    }

    private func reveal(_ element: XCUIElement) -> XCUIElement {
        for _ in 0..<6 where !(element.exists && element.isHittable) { app.swipeUp(velocity: .slow) }
        return element
    }

    private func shoot(_ name: String) {
        let screenshot = XCUIScreen.main.screenshot()
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
        guard let folder = ProcessInfo.processInfo.environment["SHOTS_DIR"] else { return }
        XCTAssertNoThrow(try screenshot.pngRepresentation.write(to: URL(filePath: folder).appending(path: "uitest-timer-\(name).png")))
    }
}
