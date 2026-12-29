import XCTest

/// Progress pictures: the timeline, the slider, a new picture and a sprint time (C7).
@MainActor
final class ProgressPictureTests: XCTestCase {
    private let app = XCUIApplication()

    override func setUp() async throws {
        continueAfterFailure = false
    }

    func testComparesTwoPictures() {
        open("progress-pictures")
        XCTAssertTrue(row("end of the block").waitForExistence(timeout: 60), app.debugDescription)
        shoot("1-timeline")
        tap(app.buttons["Compare before and after"])
        XCTAssertTrue(app.staticTexts["12 weeks apart"].waitForExistence(timeout: 10), app.debugDescription)
        let slider = app.descendants(matching: .any)["Before and after"].firstMatch
        XCTAssertEqual(slider.value as? String, "50 percent before")
        shoot("2-compare")
        slider.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            .press(forDuration: 0.1, thenDragTo: slider.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.5)))
        let share = Int((slider.value as? String)?.split(separator: " ").first ?? "") ?? -1
        XCTAssertTrue((10...30).contains(share), "The line follows the finger, but it is at \(share)")
        shoot("3-dragged")
    }

    func testAddsAPictureThenDeletesIt() {
        open("progress-pictures")
        tap(app.buttons["Dunk"])
        tap(app.buttons["Add a picture"])
        let save = app.navigationBars["New entry"].buttons["Save"]
        XCTAssertTrue(save.waitForExistence(timeout: 10))
        XCTAssertFalse(save.isEnabled, "There is nothing to save yet")
        tap(app.buttons["Pick a photo"])
        let photo = app.images.matching(NSPredicate(format: "label BEGINSWITH 'Photo,'")).firstMatch
        XCTAssertTrue(photo.waitForExistence(timeout: 30), app.debugDescription)
        var frame = CGRect.null // the picker slides in, and a tap before it rests is lost
        for _ in 0..<20 where photo.frame != frame { frame = photo.frame; Thread.sleep(forTimeInterval: 0.5) }
        photo.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap() // another process draws it, so iOS 26 calls it covered
        XCTAssertTrue(app.images["Chosen picture"].waitForExistence(timeout: 20), app.debugDescription)
        let note = app.textFields["Note"].exists ? app.textFields["Note"] : app.textViews["Note"]
        for _ in 0..<3 where !note.isHittable { app.swipeUp(velocity: .slow) }
        tap(note)
        note.typeText("Self alley-oop")
        shoot("4-new")
        tap(save)
        tap(row("Self alley-oop"))
        XCTAssertTrue(app.images["Progress picture"].waitForExistence(timeout: 10), app.debugDescription)
        shoot("5-entry")
        for _ in 0..<4 where !app.buttons["Delete"].isHittable { app.swipeUp(velocity: .slow) }
        tap(app.buttons["Delete"])
        tap(app.buttons["Delete for good"])
        XCTAssertTrue(app.buttons["Add a picture"].waitForExistence(timeout: 10), app.debugDescription)
        XCTAssertTrue(row("Self alley-oop").waitForNonExistence(timeout: 10))
    }

    func testAddsAndCorrectsASprintTime() {
        open("progress-pictures")
        tap(app.buttons["Sprint"])
        XCTAssertTrue(row("40 yd in 4.71 s").waitForExistence(timeout: 10), app.debugDescription)
        tap(app.buttons["Add a time"])
        let time = app.textFields["Sprint time"]
        tap(time)
        time.typeText("4.6x")
        XCTAssertFalse(app.navigationBars["New entry"].buttons["Save"].isEnabled)
        time.typeText(XCUIKeyboardKey.delete.rawValue + "2")
        tap(app.navigationBars["New entry"].buttons["Save"])
        let new = row("40 yd in 4.62 s")
        XCTAssertTrue(new.waitForExistence(timeout: 10), app.debugDescription)
        XCTAssertTrue(new.label.contains("Fastest"), new.label)
        XCTAssertFalse(row("40 yd in 4.71 s").label.contains("Fastest"))
        shoot("6-sprints")
        tap(new)
        tap(app.navigationBars["Sprint"].buttons["Edit"])
        XCTAssertEqual(time.value as? String, "4.62")
    }

    private func row(_ text: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
    }

    private func open(_ screen: String) {
        app.launchArguments = ["-FLEXDemo", "YES", "-FLEXScreen", screen]
        app.launch()
        XCTAssertTrue(app.navigationBars["Progress pictures"].waitForExistence(timeout: 60), app.debugDescription)
    }

    private func tap(_ element: XCUIElement) {
        XCTAssertTrue(element.waitForExistence(timeout: 15), "Missing: \(element)\n\(app.debugDescription)")
        element.tap()
    }

    private func shoot(_ name: String) {
        let screenshot = XCUIScreen.main.screenshot()
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
        guard let folder = ProcessInfo.processInfo.environment["SHOTS_DIR"] else { return }
        XCTAssertNoThrow(try screenshot.pngRepresentation.write(to: URL(filePath: folder).appending(path: "uitest-progress-\(name).png")))
    }
}
