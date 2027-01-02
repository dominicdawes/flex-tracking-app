import XCTest

/// The plates of a live set, with the drawn bar (S25).
@MainActor
final class PlateTests: XCTestCase {
    private let app = XCUIApplication()

    override func setUp() async throws {
        continueAfterFailure = false
    }

    func testPlatesGoOnAndOffTheBar() {
        launch("live-plates")
        XCTAssertTrue(total.waitForExistence(timeout: 20), app.debugDescription)
        XCTAssertTrue(value(total).hasPrefix("185 lb"), value(total))
        tap("Add 45 pound plate")
        expect("275 lb")
        shoot("plates-275")

        // Above 405 lb the plates are thin. The numbers must not care.
        tap("Add 45 pound plate")
        expect("365 lb")
        tap("Add 45 pound plate")
        expect("455 lb")
        XCTAssertEqual(value(count("45")), "4")
        shoot("plates-455-thin")
        tap("Remove 45 pound plate")
        expect("365 lb")

        tap("Reset")
        expect("45 lb")
        XCTAssertFalse(app.buttons["Reset"].isEnabled)
        XCTAssertFalse(app.buttons["Remove 45 pound plate"].isEnabled)
        shoot("plates-empty")

        // Faster than the plates can slide. Each tap counts once.
        let add = app.buttons["Add 10 pound plate"]
        reach(add)
        let spot = add.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        for _ in 0..<5 { spot.tap() }
        expect("145 lb")
        XCTAssertEqual(value(count("10")), "5")
        shoot("plates-five-tens")
    }

    /// The bar and the side are chosen below the plates, and the total follows.
    func testTheBarAndTheSideCanBeChanged() {
        launch("live-plates")
        XCTAssertTrue(total.waitForExistence(timeout: 20), app.debugDescription)
        pick("Bar", "Training barbell, 35 lb")
        expect("175 lb")
        XCTAssertTrue(value(total).contains("35 lb bar"), value(total))
        pick("Plates go on", "One side")
        expect("105 lb")
        XCTAssertTrue(app.staticTexts["Plates"].exists)
        shoot("plates-one-side")
        pick("Plates go on", "Both sides")
        expect("175 lb")
        shoot("plates-selectors")
    }

    private func pick(_ menu: String, _ choice: String) {
        let button = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", menu + ", ")).firstMatch
        reach(button)
        button.tap()
        let item = app.buttons[choice]
        XCTAssertTrue(item.waitForExistence(timeout: 10), app.debugDescription)
        item.tap()
        XCTAssertTrue(item.waitForNonExistence(timeout: 10))
    }

    func testAThousandPoundsWithTheLargestText() {
        launch("live-thousand", ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"])
        for _ in 0..<8 where !total.isHittable { app.swipeUp(velocity: .slow) }
        XCTAssertTrue(value(total).hasPrefix("1000 lb"), value(total))
        XCTAssertTrue(value(total).contains("45 lb bar"), value(total))
        shoot("plates-large-text-1")
        for size in ["45", "35", "25", "10", "5", "2.5"] {
            let add = app.buttons["Add \(size) pound plate"]
            reach(add)
            XCTAssertGreaterThanOrEqual(add.frame.width, 43.9)
            XCTAssertGreaterThanOrEqual(add.frame.height, 43.9)
            XCTAssertTrue(app.frame.contains(add.frame), "\(size) is outside of the screen")
        }
        shoot("plates-large-text-2")
    }

    private var total: XCUIElement { app.descendants(matching: .any)["Set 2 total"].firstMatch }

    private func count(_ size: String) -> XCUIElement { app.descendants(matching: .any)["\(size) pound plates"].firstMatch }

    private func value(_ element: XCUIElement) -> String { element.value as? String ?? "" }

    private func expect(_ weight: String) {
        let match = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value BEGINSWITH %@", weight), object: total)
        XCTAssertEqual(XCTWaiter().wait(for: [match], timeout: 10), .completed, "Not \(weight) but \(value(total))")
    }

    /// Clear of the bars above and below.
    private func reach(_ button: XCUIElement) {
        XCTAssertTrue(button.waitForExistence(timeout: 15), app.debugDescription)
        for _ in 0..<8 where button.frame.maxY > app.frame.maxY - 110 { app.swipeUp(velocity: .slow) }
    }

    private func tap(_ name: String) {
        let button = app.buttons[name]
        reach(button)
        button.tap()
    }

    private func launch(_ screen: String, _ more: [String] = []) {
        app.launchArguments = ["-FLEXDemo", "YES", "-FLEXScreen", screen] + more
        app.launch()
    }

    private func shoot(_ name: String) {
        guard let folder = ProcessInfo.processInfo.environment["SHOTS_DIR"] else { return }
        try? XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(filePath: folder).appending(path: "\(name).png"))
    }
}
