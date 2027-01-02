import XCTest

/// What FLEX shows outside the app: the Lock Screen card and its buttons (S5),
/// and Apple Health's page (M8). Uses the simulator's own Lock Screen.
@MainActor
final class OutsideTests: XCTestCase {
    private let app = XCUIApplication()
    private let system = XCUIApplication(bundleIdentifier: "com.apple.springboard")

    override func setUp() async throws {
        continueAfterFailure = false
    }

    /// Logs a set and skips the rest on the Lock Screen, then finds both in FLEX.
    func testLogsASetFromTheLockScreen() throws {
        app.launchArguments = ["-FLEXDemo", "NEW", "-FLEXOutside", "YES", "-FLEXScreen", "start"]
        app.launch()
        let start = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Start Push and pull'")).firstMatch
        if !start.waitForExistence(timeout: 30) {
            // A card left by a run that broke off can make iOS start FLEX itself, without the demo data.
            print("RELAUNCH: FLEX was open without its launch arguments")
            app.terminate()
            app.launch()
        }
        tap(start, timeout: 60)
        XCTAssertTrue(app.buttons["Mark warm-up 1 done"].waitForExistence(timeout: 15))
        XCUIDevice.shared.press(.home)
        shoot("island")

        openLockScreen()
        shoot("lock-set")
        // Demo exercises start without a weight, but always have reps.
        tap(system.buttons["Log set"])
        XCTAssertTrue(system.buttons["Start set"].waitForExistence(timeout: 20), system.debugDescription)
        shoot("lock-rest")
        XCTAssertTrue(system.staticTexts["Warm-up 1 logged"].exists, system.debugDescription)
        XCTAssertFalse(system.buttons["More weight"].exists, "A rest shows only its timer")
        tap(system.buttons["15 seconds more"])
        shoot("lock-longer")
        tap(system.buttons["Start set"])
        XCTAssertTrue(system.buttons["Start set"].waitForNonExistence(timeout: 20))
        // The weight ruler and the reps, by taps.
        turn("More weight", to: "190 lb × 8 reps")
        turn("More weight", to: "195 lb × 8 reps")
        turn("Weight 4 steps up", to: "215 lb × 8 reps")
        turn("Less weight", to: "210 lb × 8 reps")
        turn("More: 8 reps", to: "210 lb × 9 reps")
        turn("More: 9 reps", to: "210 lb × 10 reps")
        turn("Less: 10 reps", to: "210 lb × 9 reps")
        shoot("lock-turned")
        // As fast as a finger. iOS may drop some, so the card only has to end on what FLEX has.
        // A fixed point, because the card is drawn again between two taps.
        let place = system.buttons["More weight"].frame
        let more = system.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: place.midX, dy: place.midY))
        for _ in 0..<6 { more.tap() }
        Thread.sleep(forTimeInterval: 6)
        let label = system.staticTexts.matching(NSPredicate(format: "label CONTAINS ' lb × 9 reps'")).firstMatch.label
        let weight = label.components(separatedBy: " lb").first?.components(separatedBy: " ").last.flatMap(Int.init) ?? 0
        XCTAssertTrue((215...240).contains(weight), label)

        // The same card in the Dynamic Island.
        app.activate()
        XCTAssertTrue(app.buttons["Warm-up 1 is done"].waitForExistence(timeout: 20))
        XCTAssertTrue(app.buttons["Set 1 weight"].waitForExistence(timeout: 10))
        XCTAssertEqual(app.buttons["Set 1 weight"].value as? String, "\(weight) lb", "The card and FLEX must agree")
        tap(app.buttons["Mark set 1 done"])
        XCTAssertTrue(app.buttons["Skip rest"].waitForExistence(timeout: 10))
        XCUIDevice.shared.press(.home)
        shoot("island-rest")
        system.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.035)).press(forDuration: 1.5)
        shoot("island-open")
        app.activate()
        tap(app.buttons["Skip rest"])
        XCUIDevice.shared.press(.home)
        Thread.sleep(forTimeInterval: 1)
        system.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.035)).press(forDuration: 1.5)
        shoot("island-open-set")

        app.activate()
        XCTAssertTrue(app.buttons["Warm-up 1 is done"].waitForExistence(timeout: 20), "FLEX must have the set")
        XCTAssertFalse(app.buttons["Skip rest"].exists, "The rest was skipped")
        app.finishWorkout()
        tap(app.buttons["Save workout"])
        XCTAssertTrue(app.buttons["Logs"].waitForExistence(timeout: 20))
        XCUIDevice.shared.press(.home)
        openLockScreen()
        XCTAssertFalse(system.buttons["Log set"].waitForExistence(timeout: 5), "Nothing may be left after the workout")
        shoot("lock-finished")
    }

    func testAppleHealthCanBeTurnedOffAndOn() {
        app.launchArguments = ["-FLEXDemo", "YES", "-FLEXScreen", "health"]
        app.launch()
        let toggle = app.switches["Use Apple Health"].firstMatch
        XCTAssertTrue(toggle.waitForExistence(timeout: 60))
        let steps = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'Steps today'")).firstMatch
        XCTAssertTrue(steps.waitForExistence(timeout: 10))
        flip(toggle)
        XCTAssertTrue(steps.waitForNonExistence(timeout: 10))
        flip(toggle)
        XCTAssertTrue(steps.waitForExistence(timeout: 10))
    }

    /// Pulls down the Notification Center, which shows the same cards as the Lock Screen.
    private func openLockScreen() {
        let top = system.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.0))
        top.press(forDuration: 0.1, thenDragTo: system.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.8)))
        let allow = system.buttons["Allow"] // iOS asks once whether the app may do this
        if allow.waitForExistence(timeout: 5) { allow.tap() }
    }

    /// The label fills the row, so a tap in the middle would miss the switch.
    private func flip(_ toggle: XCUIElement) {
        toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.93, dy: 0.5)).tap()
    }

    /// iOS drops about one tap in ten on a Live Activity in a simulator, before FLEX hears of it.
    /// So this taps again if nothing happens, and fails if one tap counts twice.
    private func turn(_ button: String, to text: String) {
        let result = system.staticTexts.matching(NSPredicate(format: "label ENDSWITH %@", "· " + text)).firstMatch
        for _ in 0..<4 where !result.exists {
            tap(system.buttons[button])
            if result.waitForExistence(timeout: 6) { return }
        }
        XCTAssertTrue(result.exists, system.debugDescription)
    }

    private func tap(_ element: XCUIElement, timeout: TimeInterval = 20) {
        XCTAssertTrue(element.waitForExistence(timeout: timeout), "Missing: \(element)\n\(app.debugDescription)\n\(system.debugDescription)")
        element.tap()
    }

    private func shoot(_ name: String) {
        guard let folder = ProcessInfo.processInfo.environment["SHOTS_DIR"] else { return }
        Thread.sleep(forTimeInterval: 1.5)
        try? XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(filePath: folder).appending(path: "uitest-outside-\(name).png"))
    }
}
