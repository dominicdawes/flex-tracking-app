import XCTest

extension XCUIApplication {
    /// Presses Finish. A test is often done within a minute, and then FLEX asks
    /// first whether the workout was a mistake.
    @MainActor
    /// START's menu, and from there the page with every workout.
    func openStartPage() {
        let start = buttons["Start"], choose = buttons.matching(NSPredicate(format: "label BEGINSWITH 'Choose'")).firstMatch
        XCTAssertTrue(start.waitForExistence(timeout: 15), debugDescription)
        start.tap()
        XCTAssertTrue(choose.waitForExistence(timeout: 10), debugDescription)
        choose.tap()
        XCTAssertTrue(choose.waitForNonExistence(timeout: 5))
    }

    func finishWorkout() {
        let finish = buttons["Finish"], save = buttons["Finish and save"]
        XCTAssertTrue(finish.waitForExistence(timeout: 15), debugDescription)
        finish.tap()
        if save.waitForExistence(timeout: 3) { save.tap() }
    }
}
