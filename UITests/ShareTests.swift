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
        for (index, name) in ["Volume", "Top lifts", "Sets", "Muscles", "At a glance", "Just the name", "No text"].enumerated() {
            if index > 0 { picture.swipeLeft() }
            let isShown = expectation(for: NSPredicate(format: "value CONTAINS %@", name), evaluatedWith: picture)
            wait(for: [isShown], timeout: 10)
            shoot("look-\(index + 1)")
        }
        XCTAssertFalse(app.buttons["Stats"].exists, "Stickers have a screen of their own")
        XCTAssertTrue(app.buttons["Pick a photo"].exists, app.debugDescription)
        tap(app.buttons["Share"].firstMatch)
        XCTAssertTrue(app.otherElements["ActivityListView"].waitForExistence(timeout: 30), app.debugDescription)
        shoot("7-share-sheet")
    }

    /// Drawn stickers and the workout's own, on top of the look (S13).
    func testPutsStickersOnAStory() {
        open("share")
        let picture = app.descendants(matching: .any)["Picture"].firstMatch
        XCTAssertTrue(picture.waitForExistence(timeout: 60), app.debugDescription)
        tap(app.buttons["Stickers"])
        // One sheet with every style below the other. A tap adds a sticker and closes it.
        let pixel = app.buttons["Pixel kettlebell"]
        XCTAssertTrue(pixel.waitForExistence(timeout: 10), app.debugDescription)
        Thread.sleep(forTimeInterval: 1)
        shoot("24-stickers-sheet")
        tap(pixel)
        XCTAssertTrue(app.navigationBars["Stickers"].waitForExistence(timeout: 10), app.debugDescription)
        XCTAssertTrue(pixel.waitForNonExistence(timeout: 5))
        XCTAssertTrue(value(picture).contains("Pixel kettlebell"), value(picture))
        tap(app.buttons["Remove Pixel kettlebell"])
        XCTAssertFalse(value(picture).contains("Pixel"), value(picture))
        tap(app.buttons["Add sticker"])
        tap(app.buttons["Glass dumbbell"])
        XCTAssertTrue(app.buttons["Remove Glass dumbbell"].waitForExistence(timeout: 10), app.debugDescription)
        XCTAssertTrue(value(picture).contains("Glass dumbbell"), value(picture))
        tap(app.buttons["Add sticker"])
        tap(app.buttons["Stats"])
        XCTAssertTrue(app.buttons["Remove Stats"].waitForExistence(timeout: 10), app.debugDescription)
        XCTAssertTrue(value(picture).contains("Stats"), value(picture))
        shoot("25-stickers-added")

        // A finger on the dumbbell moves it, and not the one added last.
        let old = value(picture)
        picture.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 200.0 / 640))
            .press(forDuration: 0.1, thenDragTo: picture.coordinate(withNormalizedOffset: CGVector(dx: 0.7, dy: 0.55)), withVelocity: .slow, thenHoldForDuration: 0.2)
        XCTAssertNotEqual(value(picture), old, "The one that was touched comes to the front")
        XCTAssertTrue(value(picture).hasSuffix("Glass dumbbell"), value(picture))
        shoot("26-stickers-moved")
        picture.pinch(withScale: 1.5, velocity: 1)
        picture.rotate(0.5, withVelocity: 1)
        shoot("27-stickers-sized-and-turned")

        // A second tap in the sheet takes it away. The rest stays on the picture, under every look.
        tap(app.buttons["Add sticker"])
        let stats = app.buttons["Stats"]
        tap(stats)
        XCTAssertFalse(stats.isSelected)
        shoot("27b-stickers-removed")
        // Down by its handle, which closes it.
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.335))
            .press(forDuration: 0.1, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.98)), withVelocity: .fast, thenHoldForDuration: 0)
        XCTAssertTrue(stats.waitForNonExistence(timeout: 10), app.debugDescription)
        XCTAssertFalse(value(picture).contains("Stats"), value(picture))
        tap(app.buttons["Done"])
        XCTAssertTrue(app.buttons["Share"].waitForExistence(timeout: 10), app.debugDescription)
        XCTAssertTrue(value(picture).contains("Glass dumbbell"), value(picture))
        picture.swipeLeft()
        wait(for: [expectation(for: NSPredicate(format: "value CONTAINS 'Top lifts' AND value CONTAINS 'Glass dumbbell'"), evaluatedWith: picture)], timeout: 10)
        shoot("28-stickers-on-a-look")
    }

    /// The location shows only on its own look, and only after the user adds it (C12).
    func testAddsTheLocationToAStory() {
        open("share-place")
        let picture = app.descendants(matching: .any)["Picture"].firstMatch, add = app.buttons["Add your location"]
        XCTAssertTrue(add.waitForExistence(timeout: 60), app.debugDescription)
        XCTAssertFalse(app.buttons["Share"].exists, "An empty stamp must not be shared")
        shoot("7b-location-empty")
        tap(add)
        wait(for: [expectation(for: NSPredicate(format: "value CONTAINS '40.75° N, 73.98° W'"), evaluatedWith: picture)], timeout: 10)
        XCTAssertTrue(app.buttons["Share"].waitForExistence(timeout: 5))
        shoot("7c-location")
        picture.swipeLeft()
        wait(for: [expectation(for: NSPredicate(format: "value CONTAINS 'Top lifts' AND NOT value CONTAINS '40.75'"), evaluatedWith: picture)], timeout: 10)
    }

    /// The story starts on the finish screen, and the workout is saved before it opens.
    func testPostsAStoryFromTheFinishScreen() {
        open("finish")
        XCTAssertTrue(app.buttons["Save workout"].waitForExistence(timeout: 60), app.debugDescription)
        shoot("18-finish-buttons")
        tap(app.buttons["Post to story"])
        // The camera is first. Closing it still leaves the numbers to share.
        let shutter = app.buttons["Take the picture"], picture = app.descendants(matching: .any)["Picture"].firstMatch
        XCTAssertTrue(shutter.waitForExistence(timeout: 20), app.debugDescription)
        XCTAssertFalse(app.navigationBars["Share"].exists, "Nothing may show before the camera")
        tap(app.buttons["Close"].firstMatch)
        XCTAssertTrue(picture.waitForExistence(timeout: 10), app.debugDescription)
        XCTAssertTrue(value(picture).hasPrefix("No photo"), value(picture))
        shoot("19-story")
        tap(app.navigationBars["Share"].buttons["Close"])
        XCTAssertTrue(app.buttons["Logs"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["Continue workout"].exists, "The workout must be saved and closed")
        tap(app.buttons["Logs"])
        let row = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Push and pull' AND label CONTAINS ' 2 sets'")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 10), app.debugDescription)
        // Missed it? The workout's own page opens the camera again.
        tap(row)
        shoot("19-logs-post")
        tap(app.buttons["Post to story"])
        XCTAssertTrue(shutter.waitForExistence(timeout: 20), app.debugDescription)
        XCTAssertFalse(app.navigationBars["Share"].exists, "Nothing may show before the camera")
        // Changed your mind? Closing the camera goes back to the workout, not to an empty story.
        tap(app.buttons["Close"].firstMatch)
        XCTAssertTrue(shutter.waitForNonExistence(timeout: 10), app.debugDescription)
        XCTAssertFalse(app.navigationBars["Share"].exists)
        XCTAssertTrue(app.buttons["Post to story"].isHittable, app.debugDescription)
        // A picture leads to the looks, with the picture already in place.
        tap(app.buttons["Post to story"])
        XCTAssertTrue(shutter.waitForExistence(timeout: 20), app.debugDescription)
        tap(shutter)
        XCTAssertTrue(picture.waitForExistence(timeout: 15), app.debugDescription)
        XCTAssertTrue(value(picture).hasPrefix("With your photo"), value(picture))
        shoot("19-logs-story")
    }

    /// Front, Back and Both, the swap and the timer, with drawn pictures (C12).
    func testTakesAPictureWithBothCameras() {
        open("story-camera")
        let shutter = app.buttons["Take the picture"], swap = app.buttons["Swap the two pictures"].firstMatch
        XCTAssertTrue(shutter.waitForExistence(timeout: 60), app.debugDescription)
        XCTAssertTrue(app.buttons["camera-front"].isSelected, "It opens on the front camera")
        XCTAssertFalse(swap.exists)
        shoot("20a-camera-front")
        for mode in ["back", "both"] { tap(app.buttons["camera-\(mode)"]) } // the back camera stays large
        XCTAssertTrue(app.buttons["camera-both"].isSelected && swap.waitForExistence(timeout: 5))
        shoot("20-camera-both")
        tap(swap)
        Thread.sleep(forTimeInterval: 1)
        shoot("21-camera-swapped")
        tap(swap)

        // The small picture goes where a finger drags it, and ends on a side. The controls go to the other one.
        let middle = app.frame.midX, close = app.buttons["Close"].firstMatch, start = swap.frame
        XCTAssertLessThan(start.midX, middle)
        XCTAssertGreaterThan(close.frame.midX, middle)
        let grip = swap.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        grip.press(forDuration: 0.05, thenDragTo: grip.withOffset(CGVector(dx: 150, dy: 150)), withVelocity: .slow, thenHoldForDuration: 0.3)
        Thread.sleep(forTimeInterval: 1)
        XCTAssertGreaterThan(swap.frame.midX, middle)
        XCTAssertGreaterThan(swap.frame.minY, start.minY + 50)
        XCTAssertEqual(app.frame.maxX - swap.frame.maxX, start.minX, accuracy: 2, "Flush with the side")
        XCTAssertLessThan(close.frame.midX, middle)
        XCTAssertTrue(close.isHittable)

        // Quick zooms, one at a time.
        XCTAssertTrue(app.buttons["Zoom 1 times"].isSelected)
        tap(app.buttons["Zoom 0.5 times"])
        XCTAssertTrue(app.buttons["Zoom 0.5 times"].isSelected)
        XCTAssertFalse(app.buttons["Zoom 1 times"].isSelected)
        shoot("21b-camera-moved")
        for mode in ["front", "back", "front", "both", "back"] { app.buttons["camera-\(mode)"].tap() } // faster than cameras start
        XCTAssertTrue(app.buttons["camera-back"].isSelected)
        XCTAssertTrue(swap.waitForNonExistence(timeout: 5))
        shoot("22-camera-back")
        // A tap on the picture focuses there, and the mark goes away by itself.
        let mark = app.descendants(matching: .any)["Focused here"].firstMatch
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.4, dy: 0.4)).tap()
        XCTAssertTrue(mark.waitForExistence(timeout: 3), app.debugDescription)
        shoot("22b-camera-focus")
        XCTAssertTrue(mark.waitForNonExistence(timeout: 10))
        tap(app.buttons["Turn the camera around"])
        XCTAssertTrue(app.buttons["camera-front"].isSelected)
        app.buttons["camera-both"].tap()

        // The timer counts down, and a second press stops it.
        tap(app.buttons["Timer"])
        XCTAssertEqual(value(app.buttons["Timer"]), "3 seconds")
        tap(app.buttons["Timer"]) // a busy simulator can need more than 3 seconds to press stop
        XCTAssertEqual(value(app.buttons["Timer"]), "10 seconds")
        tap(shutter)
        tap(app.buttons["Stop the timer"])
        XCTAssertTrue(shutter.waitForExistence(timeout: 5))
        Thread.sleep(forTimeInterval: 11)
        XCTAssertTrue(shutter.exists, "A stopped timer takes no picture")
        tap(app.buttons["Timer"]) // off again
        tap(shutter)
        let picture = app.descendants(matching: .any)["Picture"].firstMatch
        XCTAssertTrue(app.buttons["Share"].waitForExistence(timeout: 15), app.debugDescription)
        wait(for: [expectation(for: NSPredicate(format: "value BEGINSWITH 'With your photo'"), evaluatedWith: picture)], timeout: 10)
        shoot("23-camera-result")
        tap(app.buttons["Swap the two pictures"])
        Thread.sleep(forTimeInterval: 1)
        shoot("24-result-swapped")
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
        for _ in 0..<6 where !app.staticTexts["Muscles"].exists {
            picture.swipeLeft()
            Thread.sleep(forTimeInterval: 0.7)
        }
        shoot("16b-share-muscles")
        tap(app.buttons["Save to Photos"])
        let allow = XCUIApplication(bundleIdentifier: "com.apple.springboard").buttons["Allow"].firstMatch
        if allow.waitForExistence(timeout: 5) { allow.tap() }
        XCTAssertTrue(app.staticTexts["Saved to Photos and your calendar"].waitForExistence(timeout: 20), app.debugDescription)
        shoot("17-share-saved")
        // The workout's page has it now, in place of the demo's picture, and so has the month.
        tap(app.navigationBars["Share"].buttons["Close"])
        let story = app.buttons["Your story"]
        for _ in 0..<4 where !story.isHittable { app.swipeUp(velocity: .slow) }
        XCTAssertTrue(story.waitForExistence(timeout: 10), app.debugDescription)
        XCTAssertTrue(app.staticTexts["Shared \(Date.now.formatted(date: .abbreviated, time: .omitted))"].exists, app.debugDescription)
        app.swipeDown(velocity: .fast)
        app.navigationBars.buttons.firstMatch.tap()
        tap(app.buttons["Show month"])
        XCTAssertTrue(app.buttons["Previous month"].waitForExistence(timeout: 10))
        Thread.sleep(forTimeInterval: 1)
        shoot("18-month-with-photo")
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
        XCTAssertTrue(app.descendants(matching: .any)["Shared with me"].firstMatch.exists, app.debugDescription)
        shoot("13-plan-added")
        open("strength-balance")
        XCTAssertTrue(app.navigationBars["Strength balance"].waitForExistence(timeout: 60), app.debugDescription)
        shoot("14-balance")
    }

    // MARK: Helpers

    private func value(_ element: XCUIElement) -> String { element.value as? String ?? "" }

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
