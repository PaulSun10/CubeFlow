import XCTest

#if targetEnvironment(simulator)
final class TimerStatisticsNavigationTests: XCTestCase {
    @MainActor func testTimerCardsClearMeanAndAllWindowsWhenSwitchingToEmptyEvent() async throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["CUBEFLOW_EVENT_SCOPE_UI_TEST"] = "timer"
        app.launchArguments = ["-requestedIPhoneTab", "timer", "-appLanguage", "en",
            "-selectedSessionID", "", "-timerArrangement", "cards",
            "-timerCardsStatisticsSelection", "mean,ao5,ao12,ao100"]
        app.launch()
        defer { app.terminate() }

        let card = app.buttons["timer-statistics-card"].firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 15))
        func countOccurrences(_ text: String, in element: XCUIElement) -> Int {
            let combined = element.label.components(separatedBy: text).count - 1
            if combined > 0 { return combined }
            return element.staticTexts.allElementsBoundByIndex.reduce(into: 0) {
                $0 += $1.label.components(separatedBy: text).count - 1
            }
        }
        XCTAssertEqual(countOccurrences("41.", in: card), 4)
        let event = app.buttons["timer-event-menu"].firstMatch
        event.tap()
        app.buttons["4x4"].firstMatch.tap()
        app.buttons["4x4 Standard (Official)"].firstMatch.tap()
        for _ in 0..<20 where countOccurrences("—", in: card) != 4 {
            try await Task.sleep(nanoseconds: 100_000_000)
        }
        XCTAssertEqual(countOccurrences("—", in: card), 4)
        XCTAssertEqual(countOccurrences("41.", in: card), 0)
    }

    @MainActor func testEmptyEventDoesNotShowPreviousMeanOrHistoryDuringSwitches() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["CUBEFLOW_EVENT_SCOPE_UI_TEST"] = "1"
        app.launchArguments = ["-requestedIPhoneTab", "data", "-appLanguage", "en", "-selectedSessionID", ""]
        app.launch()
        defer { app.terminate() }

        let rows = app.buttons.matching(identifier: "data-solve-row")
        let menu = app.buttons["data-statistics-event"].firstMatch
        let empty = app.staticTexts["No solves yet"].firstMatch
        let mean = app.staticTexts["Session Mean"].firstMatch
        func choose(_ label: String) {
            menu.tap()
            app.buttons[label].firstMatch.tap()
        }
        XCTAssertTrue(rows.firstMatch.waitForExistence(timeout: 10))
        XCTAssertEqual(rows.count, 2)
        XCTAssertFalse(menu.exists, "Aliases of the current scramble event do not need a second selector")
        app.tabBars.buttons["Timer"].tap()
        let timerEvent = app.buttons["timer-event-menu"].firstMatch
        XCTAssertTrue(timerEvent.waitForExistence(timeout: 8))
        timerEvent.tap()
        app.buttons["2x2"].firstMatch.tap()
        app.tabBars.buttons["Data"].tap()
        XCTAssertTrue(menu.waitForExistence(timeout: 8), "A different scramble event must not hide this session's 3x3 results")
        choose("3x3")
        XCTAssertTrue(rows.firstMatch.waitForExistence(timeout: 8))
        app.buttons["Record"].firstMatch.tap()
        XCTAssertTrue(mean.waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "41.4")).firstMatch.exists)
        choose("4x4")
        XCTAssertTrue(empty.waitForExistence(timeout: 5))
        XCTAssertFalse(mean.exists)
        app.buttons["Time"].firstMatch.tap()
        XCTAssertTrue(empty.waitForExistence(timeout: 5))
        XCTAssertEqual(rows.count, 0)
        XCTAssertFalse(app.buttons["data-bottom-search"].exists)
        choose("3x3")
        choose("4x4")
        XCTAssertTrue(empty.waitForExistence(timeout: 5))
        XCTAssertEqual(rows.count, 0)
        choose("3x3")
        XCTAssertTrue(rows.firstMatch.waitForExistence(timeout: 5))
        XCTAssertEqual(rows.count, 2)
    }

    @MainActor func testStatisticsCardOpensDataAndReturningKeepsScramble() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["CUBEFLOW_DATA_TOOLBAR_UI_TEST"] = "1"
        app.launchArguments = ["-requestedIPhoneTab", "timer", "-appLanguage", "en",
            "-selectedSessionID", "", "-enteringTimesWith", "timer",
            "-timerArrangement", "cards", "-wcaInspectionEnabled", "NO", "-timerMinimalMode", "NO"]
        app.launch()
        defer { app.terminate() }

        let scramble = app.descendants(matching: .any)["timer-scramble-control"].firstMatch
        let ready = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "label MATCHES %@", "^(?:[UDFBLR][2']? ?)+$"),
            object: scramble)
        XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 15), .completed)
        let original = scramble.label

        let statistics = app.buttons["timer-statistics-card"]
        XCTAssertTrue(statistics.waitForExistence(timeout: 10))
        statistics.tap()

        let data = app.tabBars.buttons["Data"]
        let selected = XCTNSPredicateExpectation(predicate: NSPredicate(format: "selected == YES"), object: data)
        XCTAssertEqual(XCTWaiter.wait(for: [selected], timeout: 10), .completed)
        XCTAssertTrue(app.staticTexts["Toolbar source"].firstMatch.waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["data-solve-row"].firstMatch.exists)

        app.tabBars.buttons["Timer"].tap()
        XCTAssertTrue(statistics.waitForExistence(timeout: 10))
        XCTAssertEqual(scramble.label, original)
    }

    @MainActor func testSolveDetailCopyUsesTemporaryFeedbackAndKeepsShare() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["CUBEFLOW_DATA_TOOLBAR_UI_TEST"] = "1"
        app.launchArguments = ["-requestedIPhoneTab", "data", "-appLanguage", "en", "-selectedSessionID", ""]
        app.launch()
        defer { app.terminate() }

        let solve = app.buttons["data-solve-row"].firstMatch
        XCTAssertTrue(solve.waitForExistence(timeout: 15))
        solve.tap()

        let copy = app.buttons["statistics-copy-text"]
        let share = app.buttons["Share this solve"]
        XCTAssertTrue(copy.waitForExistence(timeout: 10))
        XCTAssertEqual(copy.label, "Copy")
        XCTAssertTrue(share.exists)
        copy.tap()
        // The first predicate poll can land after the two-second feedback window.
        XCTAssertEqual(copy.label, "Copied")
        let reset = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == %@", "Copy"), object: copy)
        XCTAssertEqual(XCTWaiter.wait(for: [reset], timeout: 6), .completed)
        XCTAssertTrue(share.exists)

        app.buttons["Done"].tap()
        XCTAssertTrue(solve.waitForExistence(timeout: 10))
        solve.tap()
        XCTAssertTrue(copy.waitForExistence(timeout: 10))
        XCTAssertEqual(copy.label, "Copy")
    }

    @MainActor func testTimeTrendDoesNotOfferStatisticsCopy() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["CUBEFLOW_DATA_TOOLBAR_UI_TEST"] = "1"
        app.launchArguments = ["-requestedIPhoneTab", "data", "-appLanguage", "en", "-selectedSessionID", ""]
        app.launch()
        defer { app.terminate() }

        let graph = app.navigationBars["Data"].buttons["Time Trend"]
        XCTAssertTrue(graph.waitForExistence(timeout: 15))
        graph.tap()
        let trend = app.navigationBars["Time Trend"]
        XCTAssertTrue(trend.waitForExistence(timeout: 10))
        let copy = trend.buttons["statistics-copy-text"]
        XCTAssertFalse(copy.exists)
        app.buttons["Graph"].tap()
        XCTAssertFalse(copy.exists, "The histogram mean is not presented in Graph mode")
        app.buttons["Histogram"].tap()
        XCTAssertFalse(copy.exists)
    }
}
#endif
