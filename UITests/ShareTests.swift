import XCTest

/// Music, photo sharing and import, with a fake player (N5, S8, S13, S20, S21). A simulator has no camera, Music app or Instagram.
@MainActor
final class ShareTests: XCTestCase {
    private let app = XCUIApplication()

    override func setUp() async throws {
        continueAfterFailure = false
    }

    func testMusicPlaysDuringAWorkout() {
        open("live")
        tap(app.buttons["Workout options"])
        tap(app.collectionViews.buttons["Music"]) // the menu, not the tab behind the workout
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'Warm Up'")).firstMatch.waitForExistence(timeout: 10), app.debugDescription)
        tap(app.buttons["Pause music"])
        XCTAssertTrue(app.buttons["Play music"].waitForExistence(timeout: 5), app.debugDescription)
        tap(app.buttons["Next song"])
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'Heavy Triple'")).firstMatch.waitForExistence(timeout: 5), app.debugDescription)
        shoot("1-live-music")
        tap(app.navigationBars["Music"].buttons["Done"])
        XCTAssertTrue(app.buttons["Finish"].waitForExistence(timeout: 10), "The workout goes on\n\(app.debugDescription)")
    }

    func testChoosesAudioApps() {
        open("music")
        XCTAssertTrue(app.buttons["Open Spotify"].waitForExistence(timeout: 60), app.debugDescription)
        tap(app.buttons["Choose apps"])
        let overcast = app.switches["Overcast"].switches.firstMatch
        XCTAssertTrue(overcast.waitForExistence(timeout: 10), app.debugDescription)
        if overcast.value as? String == "0" { tap(overcast) } // an earlier run may have left it on
        shoot("2-audio-apps")
        tap(app.navigationBars["Audio apps"].buttons["Done"])
        XCTAssertTrue(app.navigationBars["Audio apps"].waitForNonExistence(timeout: 10), app.debugDescription)
        XCTAssertTrue(app.buttons["Open Overcast"].waitForExistence(timeout: 10), app.debugDescription)
        tap(app.buttons["Open Overcast"])
        XCTAssertTrue(app.alerts["That app did not open"].waitForExistence(timeout: 10), app.debugDescription)
        shoot("3-missing-app")
    }

    func testSharesAWorkout() {
        open("share")
        let picture = app.descendants(matching: .any)["Picture"].firstMatch
        XCTAssertTrue(picture.waitForExistence(timeout: 60), app.debugDescription)
        // Swiping goes through every look (C12).
        for (index, name) in ["Volume", "Top lifts", "Sets", "Muscles", "At a glance", "Just the name"].enumerated() {
            if index > 0 { picture.swipeLeft() }
            let isShown = expectation(for: NSPredicate(format: "value CONTAINS %@", name), evaluatedWith: picture)
            wait(for: [isShown], timeout: 10)
            shoot("look-\(index + 1)")
        }
        XCTAssertFalse(app.buttons["Stats"].exists, "Stickers are hidden until 1.5")
        XCTAssertTrue(app.buttons["Pick a photo"].exists, app.debugDescription)
        tap(app.buttons["Share"].firstMatch)
        XCTAssertTrue(app.otherElements["ActivityListView"].waitForExistence(timeout: 30), app.debugDescription)
        shoot("7-share-sheet")
    }

    /// The story starts on the finish screen, and the workout is saved before it opens.
    func testPostsAStoryFromTheFinishScreen() {
        open("finish")
        XCTAssertTrue(app.buttons["Save workout"].waitForExistence(timeout: 60), app.debugDescription)
        shoot("18-finish-buttons")
        tap(app.buttons["Post to story"])
        XCTAssertTrue(app.descendants(matching: .any)["Picture"].firstMatch.waitForExistence(timeout: 20), app.debugDescription)
        shoot("19-story")
        tap(app.navigationBars["Share"].buttons["Close"])
        XCTAssertTrue(app.buttons["Logs"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["Continue workout"].exists, "The workout must be saved and closed")
        tap(app.buttons["Logs"])
        let row = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Push and pull' AND label CONTAINS ' 2 sets'")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 10), app.debugDescription)
    }

    /// A photo goes behind the look, and the picture is saved (S13).
    func testPicksAPhotoAndSaves() {
        open("share")
        let picture = app.descendants(matching: .any)["Picture"].firstMatch
        XCTAssertTrue(picture.waitForExistence(timeout: 60), app.debugDescription)
        tap(app.buttons["Pick a photo"])
        let first = app.images.matching(NSPredicate(format: "label BEGINSWITH 'Photo,'")).firstMatch
        XCTAssertTrue(first.waitForExistence(timeout: 30), app.debugDescription)
        first.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        let hasPhoto = expectation(for: NSPredicate(format: "value BEGINSWITH 'With your photo'"), evaluatedWith: picture)
        wait(for: [hasPhoto], timeout: 30)
        shoot("16-share-photo")
        tap(app.buttons["Save to Photos"])
        let allow = XCUIApplication(bundleIdentifier: "com.apple.springboard").buttons["Allow"].firstMatch
        if allow.waitForExistence(timeout: 5) { allow.tap() }
        XCTAssertTrue(app.staticTexts["Saved to Photos"].waitForExistence(timeout: 20), app.debugDescription)
        shoot("17-share-saved")
    }

    /// A made-up Strong file, because a test cannot pick one from Files (S8).
    func testImportsHistoryAndUndoesIt() {
        open("import-preview")
        XCTAssertTrue(app.navigationBars["Check the import"].waitForExistence(timeout: 60), app.debugDescription)
        XCTAssertTrue(app.buttons["Pendulum Squat"].waitForExistence(timeout: 10), app.debugDescription)
        shoot("8-import-check")
        tap(app.buttons["Pendulum Squat"])
        tap(app.buttons["Keep as my own"])
        tap(app.navigationBars["Check the import"].buttons["Import"])
        XCTAssertTrue(app.navigationBars["Imported"].waitForExistence(timeout: 30), app.debugDescription)
        shoot("9-imported")
        tap(app.navigationBars["Imported"].buttons["Done"])
        tap(app.buttons["Undo the import of 2 workouts"])
        tap(app.buttons["Remove 2 workouts"])
        XCTAssertTrue(app.buttons["Undo the import of 2 workouts"].waitForNonExistence(timeout: 20), app.debugDescription)
        shoot("10-undone")
    }

    /// A split as a picture, a plan from someone else, and lifts next to ratios (C3, S42, S43).
    func testSharesASplitAndAddsAPlan() {
        open("share-split")
        XCTAssertTrue(app.buttons["Share"].waitForExistence(timeout: 60), app.debugDescription)
        shoot("11-split")
        open("plan-preview")
        XCTAssertTrue(app.navigationBars["Add a plan"].waitForExistence(timeout: 60), app.debugDescription)
        shoot("12-plan-file")
        tap(app.navigationBars["Add a plan"].buttons["Add"])
        XCTAssertTrue(app.buttons["Make active"].waitForExistence(timeout: 20), "The new routine must open\n\(app.debugDescription)")
        shoot("13-plan-added")
        open("strength-balance")
        XCTAssertTrue(app.navigationBars["Strength balance"].waitForExistence(timeout: 60), app.debugDescription)
        shoot("14-balance")
    }

    // MARK: Helpers

    private func open(_ screen: String) {
        app.launchArguments = ["-FLEXDemo", "YES", "-FLEXScreen", screen]
        app.launch()
    }

    private func tap(_ element: XCUIElement) {
        XCTAssertTrue(element.waitForExistence(timeout: 60), "Missing: \(element)\n\(app.debugDescription)")
        // Also out from under the tab bar, which would get the tap.
        let tabBar = app.otherElements["Tab bar"]
        for _ in 0..<8 where !element.isHittable || (tabBar.isHittable && !tabBar.frame.contains(element.frame) && tabBar.frame.intersects(element.frame)) {
            app.swipeUp(velocity: .slow)
        }
        element.tap()
    }

    private func shoot(_ name: String) {
        let screenshot = XCUIScreen.main.screenshot()
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
        guard let folder = ProcessInfo.processInfo.environment["SHOTS_DIR"] else { return }
        XCTAssertNoThrow(try screenshot.pngRepresentation.write(to: URL(filePath: folder).appending(path: "uitest-share-\(name).png")))
    }
}
