import XCTest

/// The bar and machine of an exercise, and My gyms (S25, S26).
@MainActor
final class GearTests: XCTestCase {
    private let app = XCUIApplication()

    override func setUp() async throws {
        continueAfterFailure = false
    }

    func testAnExerciseKeepsItsBar() throws {
        launch("exercise-bar")
        tap(button("Set barbell weight"), timeout: 60)
        tap(button("Hex bar"))
        let field = app.textFields.matching(NSPredicate(format: "label CONTAINS 'eight'")).firstMatch
        tap(field)
        field.typeText("55")
        shoot("1-bar")
        tap(app.navigationBars["Bar"].buttons["Save"])
        let row = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Hex bar, 55 lb'")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 10), app.debugDescription)
        shoot("2-exercise")
    }

    func testANewGymGetsAMachine() throws {
        launch("my-gyms")
        let field = app.textFields["New gym name"]
        tap(field, timeout: 60)
        field.typeText("College Gym")
        tap(app.buttons["Add gym"])
        tap(button("College Gym"))
        tap(button("Add a machine"))
        tap(app.textFields["Machine name"])
        app.textFields["Machine name"].typeText("Shoulder Press\n")
        tap(button("Add an exercise"))
        tap(app.searchFields.firstMatch)
        app.searchFields.firstMatch.typeText("leg press")
        tap(button("Leg Press"))
        shoot("3-machine")
        tap(app.navigationBars["New machine"].buttons["Save"])
        XCTAssertTrue(button("Shoulder Press").waitForExistence(timeout: 10), app.debugDescription)
        shoot("4-gym")
    }

    /// The exercise stays the same, and only the machine under it changes.
    func testTheMachineChangesDuringAWorkout() throws {
        launch("live-list")
        XCTAssertTrue(button("Swap Barbell Bench Press").waitForExistence(timeout: 60), app.debugDescription)
        let machine = button("Machine: Home Planet Fitness")
        for _ in 0..<8 where !(machine.exists && machine.isHittable) { app.swipeUp(velocity: .slow) }
        tap(machine)
        let brand = app.textFields["Brand"]
        for _ in 0..<4 where !(brand.exists && brand.isHittable) { app.swipeUp(velocity: .slow) }
        tap(brand)
        app.textFields["Brand"].typeText("Hammer\n")
        shoot("5-pick")
        let add = app.buttons["Add machine"]
        for _ in 0..<4 where !(add.exists && add.isHittable) { app.swipeUp(velocity: .slow) }
        tap(add)
        let changed = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Machine:' AND label CONTAINS 'Hammer'")).firstMatch
        XCTAssertTrue(changed.waitForExistence(timeout: 10), app.debugDescription)
        shoot("6-live")
    }

    /// The demo stands at one made-up place, so its gym is always "here" (S38).
    func testFindsTheGymTheUserIsIn() throws {
        launch("my-gyms")
        let find = app.switches["Find my gym"].firstMatch
        for _ in 0..<4 where !(find.exists && find.isHittable) { app.swipeUp(velocity: .slow) }
        XCTAssertTrue(find.waitForExistence(timeout: 10), app.debugDescription)
        // A tap on the row's middle does not flip a switch.
        find.coordinate(withNormalizedOffset: CGVector(dx: 0.93, dy: 0.5)).tap()
        shoot("7-find-my-gym")
        let gym = button("Home Planet Fitness")
        for _ in 0..<4 where !(gym.exists && gym.isHittable) { app.swipeDown(velocity: .slow) }
        tap(gym)
        let here = app.buttons["I am here now"]
        for _ in 0..<6 where !(here.exists && here.isHittable) { app.swipeUp(velocity: .slow) }
        tap(here)
        XCTAssertTrue(app.buttons["Forget this place"].waitForExistence(timeout: 10), app.debugDescription)
        shoot("8-place-saved")
        tap(app.navigationBars["Gym"].buttons.firstMatch)
        tap(app.navigationBars["My gyms"].buttons.firstMatch)
        tap(app.buttons["Done"].firstMatch)
        tap(app.buttons["Start"].firstMatch)
        let row = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Gym' AND label CONTAINS 'Home Planet Fitness'")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 10), app.debugDescription)
        shoot("9-start-here")
    }

    // MARK: Helpers

    private func launch(_ screen: String) {
        app.launchArguments = ["-FLEXDemo", "YES", "-FLEXScreen", screen]
        app.launch()
    }

    private func button(_ start: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", start)).firstMatch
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
        let file = URL(filePath: folder).appending(path: "uitest-gear-\(name).png")
        XCTAssertNoThrow(try screenshot.pngRepresentation.write(to: file))
    }
}
