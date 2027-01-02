import XCTest

/// Uses every screen again and again, then fails on freezes, growing memory or
/// leaks. scripts/ui-test.sh measures memory from outside the app.
@MainActor
final class PerformanceTests: XCTestCase {
    private let app = XCUIApplication()

    override func setUp() async throws {
        continueAfterFailure = false
    }

    func testStaysFastAndSmallWithUse() throws {
        guard let folder = ProcessInfo.processInfo.environment["PERF_DIR"] else {
            throw XCTSkip("Run scripts/ui-test.sh, which measures memory")
        }
        let perf = URL(filePath: folder)
        let hangs = perf.appending(path: "hangs.txt")
        app.launchArguments = ["-FLEXDemo", "YES", "-FLEXScreen", "workouts", "-FLEXOverload", "YES", "-FLEXStreakWin", "YES", "-FLEXIntro", "YES"]
        app.launchEnvironment["FLEX_HANG_LOG"] = hangs.path(percentEncoded: false)
        app.launch()
        XCTAssertTrue(app.buttons["Create"].waitForExistence(timeout: 60))

        useEveryScreen() // fills caches, so it is not counted
        let before = try measure("before", in: perf)
        var times = [Date()]
        for _ in 0..<5 {
            useEveryScreen()
            times.append(Date())
        }
        let seconds = times[5].timeIntervalSince(times[0])
        let after = try measure("after", in: perf)

        let log = try String(contentsOf: hangs, encoding: .utf8)
        let waits = log.split(separator: "\n").map { $0.split(separator: " ").compactMap { Int($0) } }.filter { $0.count == 2 }
        // Reading memory pauses the app, so only count the time in between.
        let rounds = zip(times, times.dropFirst()).map { start, end in
            waits.filter { $0[0] > Int(start.timeIntervalSince1970) && $0[0] < Int(end.timeIntervalSince1970) }.map { $0[1] }
        }
        let freezes = rounds.flatMap(\.self)
        // GitHub's shared Macs sometimes stall for a whole round. A freeze in
        // FLEX comes back every round, so the middle round decides.
        let longest = rounds.map { $0.max() ?? 0 }
        let usual = longest.sorted()[2]
        // One more round, not measured, while scripts/ui-test.sh records what the app spends its time on.
        try Data().write(to: perf.appending(path: "profile.ask"))
        useEveryScreen()

        let long = freezes.filter { $0 >= 1000 }
        let summary = """
            Main thread waits over 100 ms: \(freezes.count) in \(Int(seconds)) s. Longest: \(freezes.max() ?? 0) ms. Over 1 s: \(long.count)
            Longest wait in each round: \(longest) ms. The middle one, \(usual) ms, decides.
            Memory: \(before.megabytes) MB, then \(after.megabytes) MB after 5 more rounds of every screen
            Leaks in FLEX code: \(after.leaks)
            """
        try summary.write(to: perf.appending(path: "summary.txt"), atomically: true, encoding: .utf8)
        XCTAssertGreaterThan(before.megabytes, 0, "Memory was not measured")
        XCTAssertLessThan(usual, 1500, summary)
        XCTAssertLessThan(after.megabytes - before.megabytes, 40, summary)
        XCTAssertEqual(after.leaks, 0, summary)
    }

    private func useEveryScreen() {
        tap(app.buttons["Dash"])
        for _ in 0..<2 { app.swipeDown(velocity: .fast) }
        for (card, title) in [("Muscles", "Muscles"), ("Streak", "Streak"), ("Training load", "Training load"), ("Body weight", "Body weight"), ("Total lifted", "Lifetime")] {
            let button = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", card)).firstMatch
            XCTAssertTrue(button.waitForExistence(timeout: 15), app.debugDescription)
            for _ in 0..<6 where button.frame.maxY > app.frame.maxY - 110 { app.swipeUp(velocity: .slow) }
            button.tap()
            tap(app.navigationBars[title].buttons.firstMatch)
        }
        for _ in 0..<3 { app.swipeDown(velocity: .fast) }
        tap(app.buttons["Learn more"])
        app.swipeUp(velocity: .fast)
        tap(app.navigationBars["Training load"].buttons.firstMatch)
        for tab in ["Logs", "Music"] { tap(app.buttons[tab]) }
        useHistory()
        app.openStartPage()
        for tool in ["Interval timer", "Sprint timer"] {
            tap(app.buttons[tool])
            tap(app.buttons["Close"])
        }
        useALiveWorkout()
        // One that is saved, so that the streak page comes.
        app.openStartPage()
        tap(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Start Leg day'")).firstMatch)
        tap(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Mark ' AND label ENDSWITH ' done'")).firstMatch)
        app.finishWorkout()
        tap(app.buttons["Save workout"])
        Thread.sleep(forTimeInterval: 2) // the dots fly
        tap(app.buttons["Continue"])
        tap(app.buttons["Workouts"])

        // Profile uses the same controls as the welcome screens.
        tap(app.buttons["Profile and settings"])
        for answer in ["About you", "Height", "Body weight", "Body fat", "Goals"] {
            tap(app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", answer)).firstMatch)
            let page = app.navigationBars[answer]
            XCTAssertTrue(page.buttons["Save"].waitForExistence(timeout: 10))
            if answer == "Body weight" {
                // The title has the same label, and a swipe on it goes back.
                let ruler = app.descendants(matching: .any)
                    .matching(NSPredicate(format: "label == 'Body weight' AND value CONTAINS 'pounds'")).firstMatch
                XCTAssertTrue(ruler.waitForExistence(timeout: 10))
                ruler.swipeLeft(velocity: .fast)
                ruler.swipeRight(velocity: .fast)
            }
            tap(page.buttons.firstMatch)
        }
        open("My gyms") // the list only makes the rows it shows
        tap(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Home Planet Fitness'")).firstMatch)
        XCTAssertTrue(app.textFields["Gym name"].waitForExistence(timeout: 10))
        for page in ["Gym", "My gyms"] { tap(app.navigationBars[page].buttons.firstMatch) }
        open("Equipment")
        XCTAssertTrue(app.switches["Dumbbells"].firstMatch.waitForExistence(timeout: 10))
        tap(app.navigationBars["Equipment"].buttons.firstMatch)
        tap(app.buttons["Progress pictures"])
        tap(app.buttons["Compare before and after"])
        let slider = app.descendants(matching: .any)["Before and after"].firstMatch
        XCTAssertTrue(slider.waitForExistence(timeout: 10))
        slider.swipeLeft()
        slider.swipeRight()
        tap(app.navigationBars["Compare"].buttons.firstMatch)
        tap(app.buttons["Add a picture"])
        tap(app.navigationBars["New entry"].buttons["Cancel"])
        tap(app.navigationBars["Progress pictures"].buttons.firstMatch)
        open("Import from another app")
        XCTAssertTrue(app.buttons["Choose a file"].waitForExistence(timeout: 10))
        tap(app.navigationBars["Import"].buttons.firstMatch)
        for _ in 0..<4 where !app.buttons["Settings"].isHittable { app.swipeDown(velocity: .slow) }
        tap(app.buttons["Settings"])
        tap(app.buttons["Your data"])
        XCTAssertTrue(app.buttons["Erase all data"].waitForExistence(timeout: 10))
        tap(app.navigationBars["Your data"].buttons.firstMatch)
        tap(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Apple Health'")).firstMatch)
        XCTAssertTrue(app.switches["Use Apple Health"].firstMatch.waitForExistence(timeout: 10))
        tap(app.navigationBars["Apple Health"].buttons.firstMatch)
        tap(app.buttons["Done"])

        tap(app.buttons["Library and more"])
        tap(app.buttons["Exercise library"])
        XCTAssertTrue(app.searchFields.firstMatch.waitForExistence(timeout: 10))
        for _ in 0..<3 { app.swipeUp(velocity: .fast) }
        for _ in 0..<3 { app.swipeDown(velocity: .fast) }
        for name in ["Back group", "Bookmarks"] {
            set(app.buttons[name], on: true)
            set(app.buttons[name], on: false)
        }
        tap(app.buttons["Bookmark 3/4 Sit-Up"]) // on in one round, off in the next
        tap(app.searchFields.firstMatch)
        app.searchFields.firstMatch.typeText("cable row")
        tap(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Seated Cable Rows'")).firstMatch)
        XCTAssertTrue(app.buttons["Edit"].waitForExistence(timeout: 10))
        tap(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Set machine'")).firstMatch)
        tap(app.navigationBars["Machine"].buttons["Cancel"])
        tap(app.buttons["Add to workout"])
        tap(app.navigationBars["Add to workout"].buttons["Cancel"])
        tap(app.navigationBars.buttons.firstMatch)
        XCTAssertTrue(app.searchFields.firstMatch.waitForExistence(timeout: 10))
        app.terminateSearch()
        tap(app.navigationBars.buttons.firstMatch)

        tap(app.buttons["Library and more"])
        tap(app.buttons["Create exercise"])
        XCTAssertTrue(app.textFields["Exercise name"].waitForExistence(timeout: 10))
        tap(app.buttons["Cancel"])

        usePlans()
    }

    /// Ready-made plans, a program, a routine and two saved workouts.
    private func usePlans() {
        tap(app.buttons["Create"])
        tap(app.buttons["Close menu"])
        XCTAssertTrue(app.buttons["Close menu"].waitForNonExistence(timeout: 5))
        tap(app.buttons["Library and more"])
        tap(app.buttons["Dictionary"])
        for group in ["Combinations", "Intensity"] { tap(app.buttons[group]) }
        tap(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Drop set'")).firstMatch)
        XCTAssertTrue(app.staticTexts["Drop, don't rest, Only as long as it takes to change the weight"].waitForExistence(timeout: 10), app.debugDescription)
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.1)).tap()
        tap(app.navigationBars["Dictionary"].buttons.firstMatch)
        tap(app.buttons["See all routines and programs"])
        open("PPL")
        XCTAssertTrue(app.buttons["Use this plan"].waitForExistence(timeout: 10))
        useTabs()
        for page in ["Plan", "Routines and programs"] { tap(app.navigationBars[page].buttons.firstMatch) }
        open("Preseason camp")
        useTabs()
        app.swipeUp(velocity: .fast)
        tap(app.buttons["Edit"])
        tap(app.navigationBars["Edit program"].buttons["Cancel"])
        tap(app.navigationBars.buttons.firstMatch)

        for _ in 0..<2 { app.swipeDown(velocity: .fast) }
        open("Upper lower 4")
        XCTAssertTrue(app.buttons["Edit"].waitForExistence(timeout: 10))
        useTabs()
        app.swipeUp(velocity: .fast)
        app.swipeDown(velocity: .fast)
        tap(app.buttons["Edit"])
        XCTAssertTrue(app.buttons["Change Monday"].waitForExistence(timeout: 10))
        // The page behind the editor has a Back button too.
        app.buttons.matching(NSPredicate(format: "label == 'Back'")).allElementsBoundByIndex.first(where: \.isHittable)?.tap()
        tap(app.buttons["Build a plan for me"])
        XCTAssertTrue(app.navigationBars["Build a plan"].waitForExistence(timeout: 10))
        tap(app.navigationBars["Build a plan"].buttons["Cancel"])
        tap(app.buttons["Close"])
        tap(app.buttons["Discard changes"])
        tap(app.navigationBars.buttons.firstMatch)

        tap(app.buttons["See all workouts"])
        for kind in ["Warm-up", "All"] { tap(app.buttons[kind]) }
        open("Engine circuit")
        tap(app.buttons["Edit"])
        open("Timing and order")
        for _ in 0..<2 { app.swipeUp(velocity: .fast) }
        tap(app.navigationBars.buttons.firstMatch)
        tap(app.buttons["Cancel"])
        tap(app.navigationBars.buttons.firstMatch)

        open("Push and pull")
        tap(app.buttons["Edit"])
        tap(app.buttons["Change order"])
        tap(app.buttons["Done"])
        tap(app.buttons["Cancel"])
        tap(app.navigationBars.buttons.firstMatch)
        tap(app.navigationBars["Workouts"].buttons.firstMatch)
        for _ in 0..<3 { app.swipeDown(velocity: .fast) } // the next round starts at the top
        XCTAssertTrue(app.buttons["Create"].waitForExistence(timeout: 10))
    }

    /// Overview, then Details and back (S67).
    private func useTabs() {
        for tab in ["Details", "Overview", "Details"] { tap(app.buttons[tab]) }
    }

    /// Every finished workout, down past the first 50, then one workout's page.
    private func useHistory() {
        tap(app.buttons["Logs"])
        XCTAssertTrue(app.descendants(matching: .any)["Activity grid"].firstMatch.waitForExistence(timeout: 15))
        tap(app.buttons["Previous 3 months"])
        tap(app.buttons["Next 3 months"])
        tap(app.buttons["Show month"])
        for _ in 0..<3 { tap(app.buttons["Previous month"]) }
        tap(app.buttons["Show activity grid"])
        tap(app.buttons["Search notes"])
        tap(app.searchFields.firstMatch)
        app.searchFields.firstMatch.typeText("elbow")
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label CONTAINS 'elbow'")).firstMatch.waitForExistence(timeout: 10))
        app.terminateSearch()
        tap(app.navigationBars["Notes"].buttons.firstMatch)
        tap(app.buttons["Log past workout"])
        tap(app.collectionViews.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Push and pull'")).firstMatch)
        tap(app.navigationBars["Log past workout"].buttons["Cancel"])
        tap(app.buttons["Discard workout"])
        for _ in 0..<4 { app.swipeUp(velocity: .fast) }
        for _ in 0..<5 { app.swipeDown(velocity: .fast) }
        open("Push and pull")
        for _ in 0..<4 where !app.buttons["Your story"].isHittable { app.swipeUp(velocity: .slow) }
        tap(app.buttons["Your story"])
        tap(app.buttons["Close"])
        for _ in 0..<3 { app.swipeDown(velocity: .fast) }
        // The camera must stop, and leave nothing behind, when it closes.
        tap(app.buttons["Share workout"])
        tap(app.buttons["Take a photo"])
        XCTAssertTrue(app.buttons["Take the picture"].waitForExistence(timeout: 15))
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.4, dy: 0.45)).tap() // focuses there
        tap(app.buttons["Take the picture"])
        // Stickers on that picture. The large drawings must not stay in memory.
        for (button, name) in [("Stickers", "Pixel kettlebell"), ("Add sticker", "Glass dumbbell"), ("Add sticker", "Metal plate"), ("Add sticker", "Stats")] {
            tap(app.buttons[button])
            for _ in 0..<8 where !(app.buttons[name].exists && app.buttons[name].isHittable) { app.swipeUp(velocity: .slow) }
            tap(app.buttons[name])
            XCTAssertTrue(app.buttons["Remove \(name)"].waitForExistence(timeout: 10), app.debugDescription)
        }
        let picture = app.descendants(matching: .any)["Picture"].firstMatch
        picture.swipeUp(velocity: .slow)
        picture.pinch(withScale: 1.3, velocity: 1)
        tap(app.buttons["Done"])
        picture.swipeLeft()
        tap(app.navigationBars["Share"].buttons["Close"])
        // "Post to story" opens the camera without the Share screen.
        tap(app.buttons["Post to story"])
        tap(app.buttons["Take the picture"])
        tap(app.navigationBars["Share"].buttons["Close"])
        app.swipeUp(velocity: .fast)
        app.swipeDown(velocity: .fast)
        tap(app.navigationBars.buttons.firstMatch)
    }

    private func useALiveWorkout() {
        tap(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Start Push and pull'")).firstMatch)
        tap(app.buttons["Mark warm-up 1 done"])
        tap(app.buttons["Rest time"])
        let ruler = app.otherElements.matching(NSPredicate(format: "label == 'Rest limit' AND value != ''")).firstMatch
        XCTAssertTrue(ruler.waitForExistence(timeout: 15))
        ruler.swipeLeft(velocity: .slow)
        tap(app.buttons["Set limit"])
        tap(app.buttons["Skip rest"])
        tap(app.buttons["Plates"])
        tap(app.buttons["Add 10 pound plate"])
        tap(app.buttons["Weight"])
        let weight = app.otherElements.matching(NSPredicate(format: "label ENDSWITH 'weight ruler'")).firstMatch
        XCTAssertTrue(weight.waitForExistence(timeout: 15))
        weight.swipeLeft(velocity: .fast)
        weight.swipeRight(velocity: .fast)
        for _ in 0..<2 { // there and back, also when a stopped run left it on the list
            tap(app.buttons["Workout options"])
            tap(app.buttons.matching(NSPredicate(format: "label IN {'Show all exercises', 'Show one exercise'}")).firstMatch)
            app.swipeUp(velocity: .fast)
            app.swipeDown(velocity: .fast)
        }
        // The Tabata at the end shows the ring.
        tap(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Exercise 4'")).firstMatch)
        tap(app.buttons["Start Tabata"])
        tap(app.buttons["Skip"])
        tap(app.buttons["Workout options"])
        tap(app.buttons["Stop block"])
        tap(app.buttons["Stop now"])
        tap(app.buttons["Minimize workout"])
        tap(app.buttons["Continue workout"])
        app.finishWorkout()
        tap(app.buttons["Discard workout"])
        tap(app.buttons["Discard for good"])
        XCTAssertTrue(app.buttons["Dash"].waitForExistence(timeout: 10))
    }

    /// Taps a row by the start of its name, scrolling down to it first.
    private func open(_ name: String) {
        let row = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", name)).firstMatch
        // Looking for a row reads the whole screen on the main thread. Let the last screen finish opening first.
        _ = row.waitForExistence(timeout: 2)
        for _ in 0..<8 where !(row.exists && row.isHittable) { app.swipeUp(velocity: .slow) }
        // The tab bar floats over the list, and would get the tap.
        for _ in 0..<3 where row.exists && row.frame.midY > app.frame.maxY - 130 {
            let place = row.frame.minY
            app.swipeUp(velocity: .slow)
            if row.exists, row.frame.minY == place { break } // the end of the list
        }
        tap(row)
    }

    /// On a busy Mac, the first tap may only stop a list that still scrolls. So this goes by what the filter shows.
    private func set(_ filter: XCUIElement, on: Bool) {
        let done = NSPredicate(format: "isSelected == %@", NSNumber(value: on))
        for _ in 0..<3 where filter.isSelected != on {
            tap(filter)
            _ = XCTWaiter.wait(for: [expectation(for: done, evaluatedWith: filter)], timeout: 10)
        }
        XCTAssertEqual(filter.isSelected, on, "\(filter) did not switch")
    }

    private func tap(_ element: XCUIElement) {
        XCTAssertTrue(element.waitForExistence(timeout: 15), "Missing: \(element)\n\(app.debugDescription)")
        element.tap()
    }

    private func measure(_ name: String, in folder: URL) throws -> (megabytes: Double, leaks: Int) {
        try Data().write(to: folder.appending(path: "\(name).ask"))
        let answer = folder.appending(path: "\(name).done")
        // A busy Mac has taken over 90 seconds.
        for _ in 0..<240 {
            if let text = try? String(contentsOf: answer, encoding: .utf8) {
                let parts = text.split(whereSeparator: \.isWhitespace)
                return (Double(parts.first ?? "") ?? 0, Int(parts.last ?? "") ?? 0)
            }
            Thread.sleep(forTimeInterval: 1)
        }
        XCTFail("No memory reading")
        return (0, 0)
    }
}

private extension XCUIApplication {
    /// Closes the search field, whatever this iOS version calls its button.
    func terminateSearch() {
        for label in ["Cancel", "Close", "close"] where buttons[label].exists {
            buttons[label].tap()
            return
        }
    }
}
