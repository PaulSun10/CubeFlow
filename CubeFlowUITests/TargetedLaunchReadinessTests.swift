import XCTest

#if targetEnvironment(simulator)
final class TargetedLaunchReadinessTests: XCTestCase {
    @MainActor func testRealFTOProcessColdReservationAndTimerReadiness() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["CUBEFLOW_FTO_STARTUP_UI_TEST"] = "1"
        app.launchEnvironment["CUBEFLOW_EXPERIENCE_TRACE"] = "1"
        app.launchArguments = ["-requestedIPhoneTab", "timer", "-appLanguage", "en",
            "-selectedSessionID", "16AAE16F-FF81-41AD-ABDE-667370754200", "-enteringTimesWith", "timer",
            "-timerArrangement", "cards", "-wcaInspectionEnabled", "NO", "-timerMinimalMode", "NO"]
        defer { app.terminate() }
        var launch: [Double] = [], usable: [Double] = []
        for _ in 0..<5 {
            let start = ProcessInfo.processInfo.systemUptime
            app.launch()
            launch.append((ProcessInfo.processInfo.systemUptime - start) * 1000)
            let control = app.descendants(matching: .any)["timer-scramble-control"].firstMatch
            let pattern = "^(?:(?:BL|BR|B|D|F|L|R|U)'? ?)+$"
            let ready = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label MATCHES %@", pattern), object: control)
            XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 15), .completed)
            usable.append((ProcessInfo.processInfo.systemUptime - start) * 1000)
            XCTAssertTrue(app.buttons["timer-input-menu"].firstMatch.isHittable)
            app.terminate()
        }
        print("[TargetedStartup] process_launch_ms=\(launch) cards_pair_visible_ms=\(usable)")
    }
}
#endif
