import XCTest

/// A whole workout on the Watch alone. Every step saves a picture.
@MainActor
final class WatchSmokeTests: XCTestCase {
    private let app = XCUIApplication()

    override func setUp() async throws {
        continueAfterFailure = false
    }

    func testAWorkoutFromStartToFinish() throws {
        // 1. Start a workout.
        launch("NEW", "today")
        let row = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Push and pull'")).firstMatch
        find(row, timeout: 60)
        shoot("01-today")
        start("Push and pull", from: row)
        let weight = app.buttons["Warm-up 1 weight"]
        XCTAssertTrue(weight.waitForExistence(timeout: 30), app.debugDescription)
        XCTAssertTrue(app.descendants(matching: .any)["Heart rate"].firstMatch.waitForExistence(timeout: 15))
        shoot("02-started")

        // 2. The Crown changes the weight, then the reps once they are tapped.
        XCTAssertTrue(value(weight).hasPrefix("95"), value(weight))
        turn(1, until: weight, isNot: value(weight))
        XCTAssertGreaterThan(number(weight), 95)
        shoot("03-weight")
        let reps = app.buttons["Warm-up 1 reps"], heavier = value(weight)
        tap(reps)
        turn(-1, until: reps, isNot: value(reps))
        XCTAssertLessThan(number(reps), 12)
        XCTAssertEqual(value(weight), heavier, "Only the reps may change")
        // A finger works too, on the highlighted number only.
        let fewer = number(reps)
        let middle = reps.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        middle.press(forDuration: 0.05, thenDragTo: middle.withOffset(CGVector(dx: 0, dy: -45)))
        wait("A swipe up must add reps") { self.number(reps) > fewer }
        let other = weight.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        other.press(forDuration: 0.05, thenDragTo: other.withOffset(CGVector(dx: 0, dy: -45)))
        XCTAssertEqual(value(weight), heavier, "The weight is not highlighted")
        shoot("04-reps")

        // 3. Done says so, starts the rest, and the Crown rates the set.
        tap(app.buttons["Mark warm-up 1 done"])
        XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'Warm-up 1 recorded'")).firstMatch.waitForExistence(timeout: 5), app.debugDescription)
        let rest = app.descendants(matching: .any)["Rest time"].firstMatch
        XCTAssertTrue(rest.waitForExistence(timeout: 15), app.debugDescription)
        let first = value(rest)
        wait("The rest must count down") { self.value(rest) != first }
        // A turn opens the second screen, and only then rates.
        let hint = app.buttons["Rate effort"]
        XCTAssertEqual(value(hint), "Not rated")
        XCUIDevice.shared.rotateDigitalCrown(delta: 0.25)
        let effort = app.descendants(matching: .any)["Effort"].firstMatch
        XCTAssertTrue(app.buttons["Back to the rest"].waitForExistence(timeout: 5), app.debugDescription)
        XCTAssertEqual(value(effort), "Not rated")
        Thread.sleep(forTimeInterval: 1)
        turn(1, until: effort, isNot: "Not rated")
        XCTAssertTrue(value(effort).hasPrefix("RPE"), value(effort))
        // A touch on the last bar.
        effort.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.8)).tap()
        wait("The last bar is RPE 10") { self.value(effort).hasPrefix("RPE 10") }
        shoot("05-rate")
        app.buttons["Back to the rest"].tap()
        XCTAssertTrue(app.buttons["Back to the rest"].waitForNonExistence(timeout: 5))
        XCTAssertEqual(value(hint), "RPE 10")
        shoot("05-rest")

        // 4. Pause and resume, one swipe away.
        app.swipeRight()
        tap(app.buttons["Pause"])
        XCTAssertTrue(app.buttons["Resume"].waitForExistence(timeout: 10))
        shoot("06-paused")
        tap(app.buttons["Resume"])

        // 5. Skip the rest.
        XCTAssertTrue(rest.waitForExistence(timeout: 10))
        app.swipeRight()
        tap(app.buttons["Skip rest"])
        let second = app.buttons["Set 1 weight"]
        XCTAssertTrue(second.waitForExistence(timeout: 15), "The next set must be ready")
        shoot("07-next-set")

        // 6. Lock: the Crown does nothing, and Done still works.
        app.swipeRight()
        tap(app.buttons["Lock"])
        XCTAssertTrue(second.waitForExistence(timeout: 10))
        let locked = value(second)
        XCUIDevice.shared.rotateDigitalCrown(delta: 1)
        Thread.sleep(forTimeInterval: 1)
        XCTAssertEqual(value(second), locked, "The Crown must be locked")
        shoot("08-locked")
        tap(app.buttons["Mark set 1 done"])
        XCTAssertTrue(rest.waitForExistence(timeout: 15))
        tapOnceStill(app.buttons["Next set"])
        XCTAssertTrue(app.buttons["Set 2 weight"].waitForExistence(timeout: 10), "Next set must end the rest")

        // 7. A force-quit loses nothing.
        app.terminate()
        launch("KEEP", "today")
        XCTAssertTrue(rest.waitForExistence(timeout: 60) || app.buttons["Set 2 weight"].exists, "The workout must open by itself")
        app.swipeLeft()
        let press = app.buttons.matching(NSPredicate(format: "label CONTAINS ' 2 of '")).firstMatch
        find(press)
        shoot("09-reopened")

        // 8. Finish.
        app.swipeRight()
        app.swipeRight()
        tap(app.buttons["Finish"])
        if app.buttons["Finish and save"].waitForExistence(timeout: 3) { app.buttons["Finish and save"].tap() }
        let sets = app.descendants(matching: .any).matching(NSPredicate(format: "label == 'Sets' AND value == '2'")).firstMatch
        XCTAssertTrue(sets.waitForExistence(timeout: 15), app.debugDescription)
        shoot("10-finished")
        let save = app.buttons["Save workout"]
        find(save)
        save.tap()
        XCTAssertTrue(app.staticTexts["This week"].waitForExistence(timeout: 20) || row.waitForExistence(timeout: 5), app.debugDescription)
    }

    /// From the last heavy squat to a sprint, without the iPhone. The clock survives a force-quit.
    func testSquatsTurnIntoSprints() throws {
        launch("NEW", "today")
        let row = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Squats and sprints'")).firstMatch
        find(row, timeout: 60)
        start("Squats and sprints", from: row)

        // 1. The last squat set changes the whole page.
        let squat = app.buttons["Mark set 1 done"]
        XCTAssertTrue(squat.waitForExistence(timeout: 30), app.debugDescription)
        squat.tap()
        let next = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Next: Hill Sprints'")).firstMatch
        XCTAssertTrue(next.waitForExistence(timeout: 15), app.debugDescription)
        shoot("20-handover")
        tapOnceStill(next)

        // 2. The Crown changes the distance.
        let start = app.buttons["Start Hill Sprints"]
        XCTAssertTrue(start.waitForExistence(timeout: 10), app.debugDescription)
        let goal = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Goal, '")).firstMatch
        let planned = goal.label
        for _ in 0..<8 where goal.label == planned {
            XCUIDevice.shared.rotateDigitalCrown(delta: 0.25)
            Thread.sleep(forTimeInterval: 0.5)
        }
        XCTAssertNotEqual(goal.label, planned, "The Crown must change the distance")
        shoot("21-ready")

        // 3. 3, 2, 1, then the clock. Done logs the sprint and starts the recovery.
        start.tap()
        XCTAssertTrue(app.buttons["Cancel"].waitForExistence(timeout: 3), "It must count in first")
        let finish = app.buttons["Finish Hill Sprints"]
        XCTAssertTrue(finish.waitForExistence(timeout: 10), app.debugDescription)
        shoot("22-sprint")
        tapOnceStill(finish)
        let again = app.buttons["End the rest and start"]
        XCTAssertTrue(again.waitForExistence(timeout: 10), app.debugDescription)
        shoot("23-recover")

        // 4. A force-quit in the middle of the second sprint keeps the clock running.
        tapOnceStill(again)
        XCTAssertTrue(finish.waitForExistence(timeout: 15), app.debugDescription)
        app.terminate()
        launch("KEEP", "today")
        XCTAssertTrue(finish.waitForExistence(timeout: 60), "The sprint must still run\n\(app.debugDescription)")
        finish.tap()
        XCTAssertTrue(again.waitForExistence(timeout: 10), app.debugDescription)
        let rounds = app.descendants(matching: .any)["Rounds"].firstMatch
        XCTAssertEqual(value(rounds), "2 of 6 done")
    }

    /// The bike runs by itself, and asks what it showed. Nothing is made up when the user does not answer.
    func testTheBikeAsksForItsResult() throws {
        launch("YES", "bike")
        tapOnceStill(app.buttons["Start HIIT"])
        XCTAssertTrue(app.descendants(matching: .any)["Hold 400 watts"].firstMatch.waitForExistence(timeout: 10), app.debugDescription)
        shoot("24-hard")
        let watts = app.buttons["watts"]
        XCTAssertTrue(watts.waitForExistence(timeout: 40), app.debugDescription)
        turn(1, until: watts, isNot: value(watts))
        XCTAssertGreaterThan(number(watts), 400)
        shoot("25-result")
        app.buttons["Save result"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["Hold 120 watts"].firstMatch.waitForExistence(timeout: 10), app.debugDescription)
        shoot("26-easy")
    }

    /// A stretch counts down on one side, then the other.
    func testAStretchChangesSides() throws {
        launch("YES", "stretch")
        tapOnceStill(app.buttons["Start Kneeling Hip Flexor"])
        let left = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Left'")).firstMatch
        XCTAssertTrue(left.waitForExistence(timeout: 15), app.debugDescription)
        shoot("27-stretch")
        let right = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Right'")).firstMatch
        XCTAssertTrue(right.waitForExistence(timeout: 70), app.debugDescription)
    }

    /// The countdown runs and pauses, and a finished station is logged.
    func testAnIntervalBlockRuns() throws {
        launch("YES", "interval")
        // The title above the clock says "Work" too, without a value.
        let work = app.descendants(matching: .any).matching(NSPredicate(format: "label == 'Work' AND value CONTAINS ':'")).firstMatch
        XCTAssertTrue(work.waitForExistence(timeout: 60), app.debugDescription)
        let first = value(work)
        wait("The countdown must run") { self.value(work) != first }
        shoot("11-interval")
        openControls("Done early")
        tap(app.buttons["Done early"])
        XCTAssertTrue(app.descendants(matching: .any)["Rest"].firstMatch.waitForExistence(timeout: 10), app.debugDescription)
        shoot("12-interval-rest")
        openControls("Stop block")
        tap(app.buttons["Stop block"])
        app.swipeLeft()
        find(app.buttons.matching(NSPredicate(format: "label CONTAINS ' 1 of '")).firstMatch)
    }

    /// The rows of docs/TIMERS.md that need a finger: pages left and right, the
    /// second screen, a double tap, the Home Screen and a force-quit.
    /// Rows F1 and F2 of docs/TIMERS.md.
    func testAQuietWorkoutAsks() {
        launch("YES", "quiet")
        let keep = app.buttons["Keep training"]
        XCTAssertTrue(keep.waitForExistence(timeout: 60), app.debugDescription)
        shoot("12-quiet")
        XCTAssertTrue(app.buttons["Don't ask again"].exists, app.debugDescription)
        tap(keep)
        XCTAssertTrue(keep.waitForNonExistence(timeout: 10))
        app.terminate()

        launch("YES", "quiet")
        tap(app.buttons["End workout"])
        XCTAssertTrue(app.staticTexts["Up to your last set"].waitForExistence(timeout: 15), app.debugDescription)
        shoot("13-quiet-finish")
        tap(app.buttons["Save workout"])
        XCTAssertTrue(app.buttons["Save workout"].waitForNonExistence(timeout: 15))
    }

    /// The tap that closes a hint of watchOS must not finish a set or skip a rest.
    func testTouchesWaitForTheHint() {
        launch("YES", "covered")
        let done = app.buttons["Mark warm-up 1 done"]
        XCTAssertTrue(done.waitForExistence(timeout: 60), app.debugDescription)
        done.tap()
        XCTAssertFalse(app.descendants(matching: .any)["Rest time"].firstMatch.waitForExistence(timeout: 1), "The first tap must not count")
        Thread.sleep(forTimeInterval: 8)
        tap(done)
        XCTAssertTrue(app.descendants(matching: .any)["Rest time"].firstMatch.waitForExistence(timeout: 15), app.debugDescription)
    }

    func testTheRestSurvivesStrayTapsAndSwipes() throws {
        launch("NEW", "today")
        let row = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Push and pull'")).firstMatch
        find(row, timeout: 60)
        start("Push and pull", from: row)
        tap(app.buttons["Mark warm-up 1 done"])
        let rest = app.descendants(matching: .any)["Rest time"].firstMatch
        XCTAssertTrue(rest.waitForExistence(timeout: 15), app.debugDescription)
        app.swipeRight()
        let more = app.buttons["+15 s"]
        for _ in 0..<8 { tap(more) }
        app.swipeLeft()
        XCTAssertTrue(rest.waitForExistence(timeout: 10))

        func seconds() -> Int { value(rest).split(separator: ":").compactMap { Int($0) }.reduce(0) { $0 * 60 + $1 } }
        var last = (seconds: seconds(), at: Date())
        XCTAssertGreaterThan(last.seconds, 90)
        func check(_ after: String) {
            XCTAssertTrue(rest.waitForExistence(timeout: 20), "The rest is gone after \(after)\n\(app.debugDescription)")
            let now = seconds(), expected = last.seconds - Int(Date().timeIntervalSince(last.at).rounded())
            XCTAssertLessThanOrEqual(abs(now - expected), 2, "After \(after) the rest shows \(now) s instead of \(expected) s")
            last = (now, .now)
        }

        // To the exercises and back, and past the last page.
        app.swipeLeft()
        app.swipeLeft()
        app.swipeRight()
        check("the exercises")
        // The effort screen, in and out.
        tap(app.buttons["Rate effort"])
        tap(app.buttons["Back to the rest"])
        check("the effort screen")
        XCUIDevice.shared.press(.home)
        Thread.sleep(forTimeInterval: 4)
        app.activate()
        check("the Home Screen")
        app.terminate()
        launch("KEEP", "today")
        check("a force-quit")

        // The second tap must not press Done on the page that follows.
        app.buttons["Next set"].doubleTap()
        XCTAssertTrue(app.buttons["Mark set 1 done"].waitForExistence(timeout: 10), app.debugDescription)
        Thread.sleep(forTimeInterval: 1)
        XCTAssertFalse(rest.exists, "Set 1 is not done yet")
        shoot("timer-after-double-tap")
        // Done twice: one set, one rest.
        app.buttons["Mark set 1 done"].doubleTap()
        XCTAssertTrue(rest.waitForExistence(timeout: 10), "The second tap must not skip the rest")
    }

    /// "Ready", 3, 2, 1 comes first, and Cancel leaves nothing behind.
    func testAWorkoutCountsInAndCanBeCanceled() {
        launch("NEW", "today")
        let row = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Push and pull'")).firstMatch
        find(row, timeout: 60)
        start("Push and pull", from: row)
        // First: watchOS 26 lists the parts of a toolbar button under its name too.
        let cancel = app.buttons["Cancel the workout"].firstMatch, done = app.buttons["Mark warm-up 1 done"]
        XCTAssertTrue(cancel.waitForExistence(timeout: 5), app.debugDescription)
        XCTAssertFalse(done.exists)
        shoot("30-count")
        cancel.tap()
        find(row, timeout: 15)
        XCTAssertFalse(cancel.exists)
        start("Push and pull", from: row)
        XCTAssertTrue(done.waitForExistence(timeout: 20), app.debugDescription)
        // Finish without a set: FLEX says that there is nothing to save. Resume goes on.
        app.swipeRight()
        shoot("31-controls")
        tap(app.buttons["Finish"])
        XCTAssertTrue(app.staticTexts["No workout detected"].waitForExistence(timeout: 5), app.debugDescription)
        shoot("32-nothing-logged")
        tap(app.buttons["Resume"])
        tap(app.buttons["Finish"])
        tap(app.buttons["Discard"])
        find(row, timeout: 15)
    }

    /// A tap on the count starts at once, and a second tap right after it finishes nothing.
    func testATapSkipsTheCount() {
        launch("NEW", "today")
        let row = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Push and pull'")).firstMatch
        find(row, timeout: 60)
        start("Push and pull", from: row)
        let count = app.buttons["Start now"].firstMatch, done = app.buttons["Mark warm-up 1 done"]
        XCTAssertTrue(count.waitForExistence(timeout: 5), app.debugDescription)
        // Where "done" will be.
        let place = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.85))
        place.doubleTap()
        // The whole count takes four seconds, and would still run.
        XCTAssertTrue(done.waitForExistence(timeout: 2.5), app.debugDescription)
        XCTAssertFalse(count.exists)
        Thread.sleep(forTimeInterval: 1)
        XCTAssertTrue(done.exists, "The second tap finished the first set")
    }

    /// A superset goes on to its other exercise without a rest, and says that the set was recorded.
    func testASupersetSaysWhatItRecorded() {
        launch("YES", "lifting")
        let first = app.buttons["Mark warm-up 1 done"]
        XCTAssertTrue(first.waitForExistence(timeout: 60), app.debugDescription)
        app.swipeLeft()
        let rows = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Seated Cable Rows'")).firstMatch
        find(rows)
        rows.tap()
        let done = app.buttons["Mark set 1 done"]
        XCTAssertTrue(done.waitForExistence(timeout: 10), app.debugDescription)
        done.tap()
        XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'Set 1 recorded'")).firstMatch.waitForExistence(timeout: 5), app.debugDescription)
        XCTAssertTrue(app.staticTexts["Face Pull"].waitForExistence(timeout: 10), app.debugDescription)
        XCTAssertTrue(done.waitForExistence(timeout: 10), "The other exercise has its own set 1")
        shoot("33-superset")
    }

    /// The card on the first screen opens the week, with the streak below it.
    func testTheWeekAndTheStreak() {
        launch("NEW", "today")
        let card = app.buttons["Your week and streak"].firstMatch
        find(card, timeout: 60)
        shoot("34-week-card")
        card.tap()
        let days = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]
        let shown = app.buttons.matching(NSPredicate(format: "label IN %@", days))
        XCTAssertTrue(shown.firstMatch.waitForExistence(timeout: 10), app.debugDescription)
        shoot("35-week")
        app.swipeRight()
        shoot("36-week-earlier")
        app.swipeUp()
        XCTAssertTrue(app.descendants(matching: .any)["Streak"].firstMatch.waitForExistence(timeout: 10), app.debugDescription)
        shoot("37-streak")
    }

    /// The rest and the effort are one page. A finger that scrolls presses nothing.
    func testTheRestScrollsToTheEffort() {
        launch("YES", "rest")
        let rest = app.descendants(matching: .any)["Rest time"].firstMatch, effort = app.descendants(matching: .any)["Effort"].firstMatch
        let back = app.buttons["Back to the rest"] // XCTest also sees hidden parts, so this tells the two pages apart
        XCTAssertTrue(rest.waitForExistence(timeout: 60), app.debugDescription)
        Thread.sleep(forTimeInterval: 1) // the page slides in, and takes no touches until it stands still
        let next = app.buttons["Next set"], digits = rest.staticTexts.firstMatch, top = digits.frame
        let button = next.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        button.press(forDuration: 0.05, thenDragTo: button.withOffset(CGVector(dx: 0, dy: -100)))
        XCTAssertTrue(back.waitForExistence(timeout: 5), "The swipe must open the effort, and not press Next\n\(app.debugDescription)")
        XCTAssertTrue(rest.exists, "The clock stays")
        wait("The clock must shrink and move up") { digits.frame.midY < top.midY - 5 && digits.frame.height < top.height }
        XCTAssertEqual(value(effort), "Not rated")
        shoot("32-effort")
        // Turning back before anything is rated scrolls back.
        Thread.sleep(forTimeInterval: 1)
        XCUIDevice.shared.rotateDigitalCrown(delta: -0.25)
        XCTAssertTrue(back.waitForNonExistence(timeout: 5), app.debugDescription)
        // One long turn opens the effort, and rates nothing on its way.
        XCUIDevice.shared.rotateDigitalCrown(delta: 1)
        XCTAssertTrue(back.waitForExistence(timeout: 5), app.debugDescription)
        XCTAssertEqual(value(effort), "Not rated")
        Thread.sleep(forTimeInterval: 1)
        turn(1, until: effort, isNot: "Not rated")
        // A swipe down goes back too.
        let clock = rest.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        clock.press(forDuration: 0.05, thenDragTo: clock.withOffset(CGVector(dx: 0, dy: 100)))
        XCTAssertTrue(back.waitForNonExistence(timeout: 5), app.debugDescription)
        XCTAssertNotEqual(value(app.buttons["Rate effort"]), "Not rated")
    }

    // MARK: Helpers

    private func launch(_ demo: String, _ screen: String) {
        app.launchArguments = ["-FLEXDemo", demo, "-FLEXScreen", screen]
        app.launch()
    }

    /// A busy Mac can lose a swipe, so it gets two more.
    private func openControls(_ button: String) {
        for _ in 0..<3 where !app.buttons[button].exists {
            app.swipeRight()
            _ = app.buttons[button].waitForExistence(timeout: 5)
        }
    }

    private func value(_ element: XCUIElement) -> String { element.value as? String ?? "" }

    private func number(_ element: XCUIElement) -> Double { Double(value(element).split(separator: " ").first ?? "") ?? -1 }

    private func wait(_ message: String, until isTrue: () -> Bool) {
        for _ in 0..<20 {
            if isTrue() { return }
            Thread.sleep(forTimeInterval: 0.5)
        }
        XCTFail("\(message)\n\(app.debugDescription)")
    }

    private func turn(_ direction: Double, until element: XCUIElement, isNot old: String) {
        for _ in 0..<8 where value(element) == old {
            XCUIDevice.shared.rotateDigitalCrown(delta: direction * 0.25)
            Thread.sleep(forTimeInterval: 0.5)
        }
        XCTAssertNotEqual(value(element), old, "The Crown must change \(element)")
    }

    /// Scrolls to something that is further down the page.
    private func find(_ element: XCUIElement, timeout: TimeInterval = 15) {
        XCTAssertTrue(app.reveal(element, timeout: timeout), "Missing: \(element)\n\(app.debugDescription)")
    }

    /// Opens a workout and starts it. A busy Mac can lose a tap right after launch, so it gets one more.
    private func start(_ name: String, from row: XCUIElement) {
        let start = app.buttons["Start \(name)"]
        row.tap()
        if !start.waitForExistence(timeout: 8), row.exists { tap(row) }
        tap(start)
    }

    /// The fill of a timer: it rises within a second, holds still on pause, and goes on from there.
    func testTheFillRisesAndPauses() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-FLEXDemo", "YES", "-FLEXScreen", "quick-work"]
        app.launch()
        XCTAssertTrue(app.buttons["Pause"].firstMatch.waitForExistence(timeout: 30))
        var running: [Int] = []
        for _ in 0..<5 {
            running.append(fillHeight())
            Thread.sleep(forTimeInterval: 0.2)
        }
        XCTAssertEqual(running, running.sorted(), "It never goes down")
        XCTAssertGreaterThanOrEqual(Set(running).count, 4, "It moved in steps: \(running)")

        app.buttons["Pause"].firstMatch.tap()
        XCTAssertTrue(app.buttons["Resume"].firstMatch.waitForExistence(timeout: 5))
        Thread.sleep(forTimeInterval: 0.6)
        let paused = fillHeight()
        XCTAssertGreaterThanOrEqual(paused, running[4], "Pausing keeps what was filled")
        Thread.sleep(forTimeInterval: 1)
        XCTAssertEqual(fillHeight(), paused, "It holds still")

        app.buttons["Resume"].firstMatch.tap()
        XCTAssertTrue(app.buttons["Pause"].firstMatch.waitForExistence(timeout: 5))
        Thread.sleep(forTimeInterval: 1)
        XCTAssertGreaterThan(fillHeight(), paused, "It goes on from there")
    }

    /// Pixels from the bottom that have a color, near the left edge, where there are no words or buttons.
    private func fillHeight() -> Int {
        guard let image = XCUIScreen.main.screenshot().image.cgImage else { return 0 }
        let (width, height) = (image.width, image.height)
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        guard let canvas = CGContext(
            data: &pixels, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return 0 }
        canvas.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        let x = width * 3 / 50
        for row in 0..<height where pixels[((height - 1 - row) * width + x) * 4 + 1] < 40 { return row }
        return height
    }

    /// For a button on a page that slides in. That page takes no touches until it stands still.
    /// The interval and sprint timers, which belong to no workout.
    func testTheQuickTimers() {
        launch("YES", "today")
        let intervals = app.buttons["Interval timer"]
        find(intervals, timeout: 60)
        for _ in 0..<3 where intervals.frame.maxY > app.frame.maxY - 20 { app.swipeUp(velocity: .slow) }
        shoot("30-timers")
        tap(intervals)
        // The Crown changes the picked number only.
        let work = app.buttons["Work"], rounds = app.buttons["Rounds"]
        XCTAssertTrue(work.waitForExistence(timeout: 10), app.debugDescription)
        Thread.sleep(forTimeInterval: 1)
        let before = value(work), others = value(rounds)
        turn(1, until: work, isNot: before)
        XCTAssertEqual(value(rounds), others)
        tap(app.buttons["Tabata"])
        XCTAssertEqual(value(work), "20 s")
        shoot("31-timer-setup")
        tap(app.buttons["Start the timer"])
        let phase = { (name: String) in self.app.descendants(matching: .any)[name].firstMatch }
        XCTAssertTrue(phase("Work").waitForExistence(timeout: 20), app.debugDescription)
        tap(app.buttons["Pause"])
        XCTAssertTrue(phase("Paused, Work").waitForExistence(timeout: 5), app.debugDescription)
        let still = value(phase("Paused, Work"))
        Thread.sleep(forTimeInterval: 3)
        XCTAssertEqual(value(phase("Paused, Work")), still, "A pause stops the clock")
        shoot("32-timer-paused")
        tap(app.buttons["Resume"])
        tapOnceStill(app.buttons["Skip"])
        XCTAssertTrue(phase("Rest").waitForExistence(timeout: 5), app.debugDescription)
        tap(app.buttons["Stop the timer"])
        XCTAssertTrue(app.buttons["Start the timer"].waitForExistence(timeout: 5), app.debugDescription)

        launch("YES", "quick-sprints")
        tapOnceStill(app.buttons["Start a sprint"])
        app.buttons["Cancel"].tap() // at once, because it counts only 3 seconds. No time for a sprint that never began
        tapOnceStill(app.buttons["Start a sprint"])
        XCTAssertTrue(app.buttons["Stop the sprint"].waitForExistence(timeout: 15), app.debugDescription)
        tapOnceStill(app.buttons["Stop the sprint"])
        XCTAssertTrue(app.buttons["Clear times"].waitForExistence(timeout: 5), app.debugDescription)
        XCTAssertTrue(app.staticTexts["Sprint 1"].exists, app.debugDescription)
        shoot("33-sprint-done")
        tap(app.buttons["Clear times"])
        XCTAssertTrue(app.buttons["Clear times"].waitForNonExistence(timeout: 5))
    }

    private func tapOnceStill(_ element: XCUIElement) {
        XCTAssertTrue(element.waitForExistence(timeout: 15), app.debugDescription)
        Thread.sleep(forTimeInterval: 1)
        tap(element)
    }

    private func tap(_ element: XCUIElement) {
        find(element)
        element.firstMatch.tap() // watchOS 26 lists one toolbar button several times
    }

    private func shoot(_ name: String) {
        let screenshot = XCUIScreen.main.screenshot()
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
        let environment = ProcessInfo.processInfo.environment
        guard let folder = environment["SHOTS_DIR"] else { return }
        let file = URL(filePath: folder).appending(path: "watchtest-\(environment["SIZE"] ?? "")-\(name).png")
        XCTAssertNoThrow(try screenshot.pngRepresentation.write(to: file))
    }
}

extension XCUIApplication {
    /// Scrolls until the element can be tapped. A list only keeps the rows near the screen, and which
    /// row comes first depends on the weekday. So a swipe can pass a row, and then it goes back in small steps.
    func reveal(_ element: XCUIElement, timeout: TimeInterval) -> Bool {
        let element = element.firstMatch
        _ = element.waitForExistence(timeout: timeout)
        var wasSeen = false, hasPassed = false, goesDown = true
        for _ in 0..<12 {
            if element.exists {
                if element.isHittable { return true }
                wasSeen = true
                if hasPassed { goesDown = element.frame.midY > frame.midY }
            } else if wasSeen {
                wasSeen = false
                hasPassed = true
                goesDown.toggle()
            }
            if hasPassed {
                let from = coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: goesDown ? 0.7 : 0.4))
                let to = coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: goesDown ? 0.4 : 0.7))
                from.press(forDuration: 0.05, thenDragTo: to, withVelocity: .slow, thenHoldForDuration: 0.2)
            } else {
                swipeUp(velocity: .slow)
            }
        }
        return element.exists
    }
}
