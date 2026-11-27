import XCTest

#if targetEnvironment(simulator)
final class WholeAppLaunchPerformanceTests: XCTestCase {
    @MainActor func testIsolatedTimerLaunchMetricAndWarmForeground() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        // Use the existing isolated fixture, never the simulator user's solve database.
        app.launchEnvironment["CUBEFLOW_TIMER_TOUCH_UI_TEST"] = "1"
        app.launchEnvironment["CUBEFLOW_EXPERIENCE_TRACE"] = "1"
        app.launchArguments = ["-requestedIPhoneTab", "timer", "-appLanguage", "en",
            "-selectedSessionID", "", "-enteringTimesWith", "timer", "-timerArrangement", "cards",
            "-wcaInspectionEnabled", "NO", "-timerMinimalMode", "NO"]
        defer { app.terminate() }
        let options = XCTMeasureOptions()
        options.iterationCount = 5
        measure(metrics: [XCTApplicationLaunchMetric()], options: options) { app.launch() }
        let input = app.buttons["timer-input-menu"].firstMatch
        let scramble = app.descendants(matching: .any)["timer-scramble-control"].firstMatch
        XCTAssertTrue(input.waitForExistence(timeout: 10))
        let assigned = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "label CONTAINS %@", "R U R' U' F2"), object: scramble)
        XCTAssertEqual(XCTWaiter.wait(for: [assigned], timeout: 10), .completed)
        XCTAssertEqual(input.label, "Timer")
        var samples: [Double] = []
        for _ in 0..<3 {
            XCUIDevice.shared.press(.home)
            let start = ProcessInfo.processInfo.systemUptime
            app.activate()
            let ready = XCTNSPredicateExpectation(predicate: NSPredicate(format: "hittable == YES"), object: input)
            XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 10), .completed)
            samples.append((ProcessInfo.processInfo.systemUptime - start) * 1_000)
            XCTAssertTrue(scramble.label.contains("R U R' U' F2"))
        }
        print("[StartupPerf] isolated_touch_fixture=true warm_foreground_controls_ms=\(samples)")
    }
}
#endif
