import XCTest

extension XCUIApplication {
    /// Presses Finish. A test is often done within a minute, and then FLEX asks
    /// first whether the workout was a mistake.
    @MainActor
    func finishWorkout() {
        let finish = buttons["Finish"], save = buttons["Finish and save"]
        XCTAssertTrue(finish.waitForExistence(timeout: 15), debugDescription)
        finish.tap()
        if save.waitForExistence(timeout: 3) { save.tap() }
    }
}
