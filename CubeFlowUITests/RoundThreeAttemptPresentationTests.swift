import XCTest

#if targetEnvironment(simulator)
final class RoundThreeAttemptPresentationTests: XCTestCase {
    @MainActor private func launchTimer(_ app: XCUIApplication, arrangement: String = "classic",
                                        textSize: String? = nil) {
        app.launchEnvironment["CUBEFLOW_TIMER_TOUCH_UI_TEST"] = "1"
        if app.launchEnvironment["CUBEFLOW_EVENT_ATTEMPT_UI_TEST_ID"] == nil {
            app.launchEnvironment["CUBEFLOW_EVENT_ATTEMPT_UI_TEST_ID"] = UUID().uuidString
        }
        app.launchArguments = ["-requestedIPhoneTab", "timer", "-appLanguage", "en",
            "-selectedSessionID", "", "-timerArrangement", arrangement, "-scrambleDisplayMode", "shrinkFont"]
        if let textSize { app.launchArguments += ["-timerTextFontSize", textSize] }
        app.launch()
    }

    @MainActor private func capture(_ app: XCUIApplication, _ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    @MainActor func testMultiBlindListsOpenScrollAndDismissAtFiftyAndOneHundred() {
        continueAfterFailure = false
        let app = XCUIApplication()
        launchTimer(app)
        defer { app.terminate() }
        let event = app.buttons["timer-event-menu"].firstMatch
        XCTAssertTrue(event.waitForExistence(timeout: 15))
        event.tap()
        app.buttons["BLD"].firstMatch.tap()
        app.buttons["3x3 MBLD"].firstMatch.tap()
        let listButton = app.buttons["timer-mbld-scrambles"].firstMatch
        let initial = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "label CONTAINS %@", "3. "), object: listButton)
        XCTAssertEqual(XCTWaiter.wait(for: [initial], timeout: 15), .completed)

        for count in [50, 100] {
            let picker = app.buttons["timer-mbld-count"].firstMatch
            XCTAssertTrue(picker.waitForExistence(timeout: 10))
            picker.tap()
            let wheel = app.pickerWheels.firstMatch
            guard wheel.waitForExistence(timeout: 5) else {
                let screenshot = XCTAttachment(screenshot: app.screenshot())
                screenshot.lifetime = .keepAlways
                add(screenshot)
                let hierarchy = XCTAttachment(string: app.debugDescription)
                hierarchy.lifetime = .keepAlways
                add(hierarchy)
                return XCTFail("Count sheet wheel missing. Scramble Count navigation is \(app.navigationBars["Scramble Count"].exists).")
            }
            wheel.adjust(toPickerWheelValue: "\(count) scrambles")
            app.navigationBars["Scramble Count"].buttons["Done"].tap()

            let ready = XCTNSPredicateExpectation(
                predicate: NSPredicate(format: "label CONTAINS %@", String(count)), object: listButton)
            XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 60), .completed)
            listButton.tap()

            let list = app.navigationBars["Scrambles"]
            XCTAssertTrue(list.waitForExistence(timeout: 5))
            XCTAssertTrue(app.staticTexts["attempt-scramble-1"].firstMatch.exists)
            let scroll = app.scrollViews.firstMatch
            let last = app.staticTexts["attempt-scramble-\(count)"].firstMatch
            for _ in 0..<24 where !last.isHittable { scroll.swipeUp(velocity: .fast) }
            XCTAssertTrue(last.isHittable)
            list.buttons["Done"].tap()
            XCTAssertTrue(event.waitForExistence(timeout: 5))
        }
    }

    @MainActor func testFMCDirectStartRestoresAfterProcessTermination() {
        continueAfterFailure = false
        let app = XCUIApplication()
        launchTimer(app)
        defer { app.terminate() }
        let event = app.buttons["timer-event-menu"].firstMatch
        XCTAssertTrue(event.waitForExistence(timeout: 15))
        let ordinaryTimer = app.staticTexts["timer-time-display"].firstMatch
        XCTAssertTrue(ordinaryTimer.exists)
        let timeCenter = ordinaryTimer.frame.midY
        let ordinaryMenuY = event.frame.midY
        capture(app, "classic-ordinary-timer")
        event.tap()
        app.buttons["3x3 FMC"].firstMatch.tap()
        let start = app.buttons["timer-fmc-start"].firstMatch
        XCTAssertTrue(start.waitForExistence(timeout: 10))
        let enabled = XCTNSPredicateExpectation(predicate: NSPredicate(format: "enabled == YES"), object: start)
        XCTAssertEqual(XCTWaiter.wait(for: [enabled], timeout: 20), .completed)
        let title = app.staticTexts["timer-fmc-title"].firstMatch
        XCTAssertTrue(title.exists)
        XCTAssertEqual(title.frame.midY, timeCenter, accuracy: 2)
        XCTAssertGreaterThan(start.frame.minY, title.frame.maxY)
        let countdown = app.staticTexts["fmc-countdown"].firstMatch
        XCTAssertEqual(countdown.value as? String, "60:00")
        let originalCountdownCenter = countdown.frame.midY
        XCTAssertEqual(event.frame.midY, ordinaryMenuY, accuracy: 1, "FMC must not add another toolbar inset")
        capture(app, "classic-fmc-before-start")
        let key = app.buttons["event-attempt-key-R"].firstMatch
        XCTAssertFalse(key.exists)
        start.tap()
        XCTAssertTrue(key.waitForExistence(timeout: 10))
        XCTAssertFalse(start.exists)
        XCTAssertEqual(countdown.frame.midY, originalCountdownCenter, accuracy: 1)
        XCTAssertFalse(app.tabBars.firstMatch.isHittable)
        let pause = app.buttons["event-attempt-pause-resume"]
        let close = app.buttons["event-attempt-discard"]
        XCTAssertLessThan(pause.frame.midX, close.frame.midX)
        XCTAssertLessThan(close.frame.maxY, countdown.frame.minY)
        key.tap()
        app.terminate()
        launchTimer(app)

        XCTAssertTrue(key.waitForExistence(timeout: 10))
        XCTAssertFalse(start.exists)
        XCTAssertTrue(app.buttons["1. R"].firstMatch.exists)
        app.buttons["event-attempt-discard"].tap()
        app.buttons["Discard Attempt"].firstMatch.tap()
        XCTAssertTrue(event.waitForExistence(timeout: 10))
        XCTAssertTrue(app.tabBars.firstMatch.isHittable)
    }

    @MainActor func testFMCPausedEditorAndUnsavedDNFSurviveRelaunch() {
        continueAfterFailure = false
        let app = XCUIApplication()
        launchTimer(app)
        defer { app.terminate() }
        let event = app.buttons["timer-event-menu"].firstMatch
        XCTAssertTrue(event.waitForExistence(timeout: 15))
        event.tap()
        app.buttons["3x3 FMC"].firstMatch.tap()
        let start = app.buttons["timer-fmc-start"].firstMatch
        let ready = XCTNSPredicateExpectation(predicate: NSPredicate(format: "enabled == YES"), object: start)
        XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 20), .completed)
        start.tap()
        let key = app.buttons["event-attempt-key-R"].firstMatch
        XCTAssertTrue(key.waitForExistence(timeout: 8))
        key.tap()
        let pause = app.buttons["event-attempt-pause-resume"].firstMatch
        pause.tap()
        XCTAssertEqual(pause.label, "Resume")
        XCTAssertFalse(key.isEnabled)
        let countdown = app.staticTexts["fmc-countdown"].firstMatch.value as? String
        app.terminate()
        launchTimer(app)
        XCTAssertTrue(pause.waitForExistence(timeout: 8))
        XCTAssertEqual(pause.label, "Resume")
        XCTAssertEqual(app.staticTexts["fmc-countdown"].firstMatch.value as? String, countdown)
        XCTAssertFalse(key.isEnabled)
        let submit = app.buttons["event-attempt-submit"].firstMatch
        XCTAssertTrue(submit.isHittable)
        submit.tap()
        let headline = app.staticTexts["fmc-result-headline"].firstMatch
        XCTAssertTrue(headline.waitForExistence(timeout: 8))
        XCTAssertEqual(headline.label, "DNF")
        XCTAssertTrue(app.buttons["event-attempt-save"].firstMatch.isHittable)
        capture(app, "fmc-dnf-review")
        XCTAssertFalse(submit.exists)
        app.terminate()
        launchTimer(app)
        XCTAssertTrue(headline.waitForExistence(timeout: 8))
        XCTAssertEqual(headline.label, "DNF")
        app.buttons["event-attempt-discard"].tap()
        app.buttons["Continue Attempt"].tap()
        XCTAssertTrue(headline.exists)
        app.buttons["event-attempt-discard"].tap()
        app.buttons["Discard Attempt"].firstMatch.tap()
        XCTAssertTrue(event.waitForExistence(timeout: 8))
    }

    @MainActor func testFMCNotesProtectEmptySubmitAndRemainLocalDuringReview() {
        continueAfterFailure = false
        let app = XCUIApplication()
        launchTimer(app)
        defer { app.terminate() }
        let event = app.buttons["timer-event-menu"].firstMatch
        XCTAssertTrue(event.waitForExistence(timeout: 15))
        event.tap()
        app.buttons["3x3 FMC"].firstMatch.tap()
        let start = app.buttons["timer-fmc-start"].firstMatch
        let ready = XCTNSPredicateExpectation(predicate: NSPredicate(format: "enabled == YES"), object: start)
        XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 20), .completed)
        start.tap()
        let noteButton = app.buttons["event-attempt-notes"].firstMatch
        XCTAssertTrue(noteButton.waitForExistence(timeout: 10))
        noteButton.tap()
        let editor = app.textViews["event-attempt-notes-editor"].firstMatch
        XCTAssertTrue(editor.waitForExistence(timeout: 5))
        editor.tap()
        editor.typeText("Keep this insertion")
        app.terminate()
        launchTimer(app)
        XCTAssertTrue(editor.waitForExistence(timeout: 8))
        XCTAssertEqual(editor.value as? String, "Keep this insertion")
        app.buttons["Done"].firstMatch.tap()
        let submit = app.buttons["event-attempt-submit"].firstMatch
        submit.tap()
        XCTAssertTrue(app.buttons["Continue Attempt"].waitForExistence(timeout: 5))
        app.buttons["Continue Attempt"].tap()
        XCTAssertFalse(app.staticTexts["fmc-result-headline"].exists)
        noteButton.tap()
        XCTAssertEqual(editor.value as? String, "Keep this insertion")
        app.buttons["Done"].firstMatch.tap()

        app.buttons["event-attempt-key-R"].firstMatch.tap()
        app.buttons["event-attempt-backspace"].firstMatch.tap()
        XCTAssertFalse(app.buttons["1. R"].exists)
        app.buttons["event-attempt-key-R"].firstMatch.tap()
        submit.tap()
        let headline = app.staticTexts["fmc-result-headline"].firstMatch
        XCTAssertTrue(headline.waitForExistence(timeout: 5))
        XCTAssertTrue(app.navigationBars.firstMatch.buttons["statistics-copy-text"].exists)
        XCTAssertTrue(app.staticTexts["fmc-result-scramble"].exists)
        app.buttons["event-attempt-notes"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["Keep this insertion"].waitForExistence(timeout: 5))
        XCTAssertFalse(editor.exists)
        app.buttons["Done"].firstMatch.tap()
        let current = app.staticTexts["fmc-replay-current"].firstMatch
        XCTAssertTrue(current.waitForExistence(timeout: 5))
        XCTAssertEqual(current.label, "Scramble")
        app.buttons["Next Move"].firstMatch.tap()
        XCTAssertEqual(current.label, "R")
        app.buttons["First Step"].firstMatch.tap()
        XCTAssertEqual(current.label, "Scramble")
        app.buttons["event-attempt-save"].firstMatch.tap()
        XCTAssertTrue(event.waitForExistence(timeout: 8))
        app.tabBars.buttons["Data"].tap()
        let savedSolve = app.buttons["data-solve-row"].firstMatch
        if !savedSolve.waitForExistence(timeout: 2) {
            let statisticsEvent = app.buttons["data-statistics-event"].firstMatch
            XCTAssertTrue(statisticsEvent.waitForExistence(timeout: 8))
            statisticsEvent.tap()
            app.buttons["3x3 FMC"].firstMatch.tap()
        }
        XCTAssertTrue(savedSolve.waitForExistence(timeout: 8))
        savedSolve.tap()
        XCTAssertTrue(headline.waitForExistence(timeout: 8))
        XCTAssertTrue(current.waitForExistence(timeout: 5))
        XCTAssertEqual(current.label, "Scramble")
        capture(app, "fmc-saved-detail")
        app.buttons["Next Move"].firstMatch.tap()
        XCTAssertEqual(current.label, "R")
    }

    @MainActor func testFMCCardsFixedBarsAndValidReview() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["CUBEFLOW_FMC_VISUAL_FIXTURE"] = "1"
        launchTimer(app, arrangement: "cards", textSize: "64")
        defer { app.terminate() }
        let event = app.buttons["timer-event-menu"].firstMatch
        XCTAssertTrue(event.waitForExistence(timeout: 15))
        let normalMenuY = event.frame.midY
        let ordinaryDigits = app.staticTexts["timer-time-display"].firstMatch
        XCTAssertTrue(ordinaryDigits.exists)
        let ordinaryFrame = ordinaryDigits.frame
        capture(app, "cards-ordinary-timer")
        event.tap()
        app.buttons["3x3 FMC"].firstMatch.tap()
        let start = app.buttons["timer-fmc-start"].firstMatch
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate:
            NSPredicate(format: "enabled == YES"), object: start)], timeout: 15), .completed)
        let countdown = app.staticTexts["fmc-countdown"].firstMatch
        let preStartClock = countdown.frame
        let title = app.staticTexts["timer-fmc-title"].firstMatch
        XCTAssertTrue(title.exists)
        XCTAssertEqual(title.frame.midX, ordinaryFrame.midX, accuracy: 1)
        XCTAssertEqual(title.frame.midY, ordinaryFrame.midY, accuracy: 1)
        XCTAssertEqual(title.frame.height, ordinaryFrame.height, accuracy: 1)
        XCTAssertGreaterThanOrEqual(title.frame.minX, app.frame.minX)
        XCTAssertLessThanOrEqual(title.frame.maxX, app.frame.maxX)
        XCTAssertGreaterThan(start.frame.minY, title.frame.maxY)
        XCTAssertEqual(event.frame.midY, normalMenuY, accuracy: 1)
        capture(app, "cards-fmc-before-start")

        start.tap()
        let editor = app.scrollViews["fmc-editor-scroll"].firstMatch
        XCTAssertTrue(editor.waitForExistence(timeout: 8))
        let scramble = app.staticTexts["fmc-scramble"].firstMatch
        let submit = app.buttons["event-attempt-submit"].firstMatch
        XCTAssertTrue(scramble.exists)
        XCTAssertTrue(submit.isHittable)
        XCTAssertNotEqual(submit.value as? String, "Native bottom edge")
        let activeClock = countdown.frame, activeScramble = scramble.frame, footer = submit.frame
        XCTAssertEqual(preStartClock.minY, activeClock.minY, accuracy: 1)
        let firstCell = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "1.")).firstMatch
        XCTAssertTrue(firstCell.exists)
        let firstY = firstCell.frame.minY
        let notes = app.buttons["event-attempt-notes"].firstMatch
        XCTAssertTrue(notes.exists)
        let key = app.buttons["event-attempt-key-F2"].firstMatch
        let backspace = app.buttons["event-attempt-backspace"].firstMatch
        XCTAssertTrue(notes.isHittable && key.isHittable && backspace.isHittable)
        let notesFrame = notes.frame, keyFrame = key.frame, backspaceFrame = backspace.frame
        XCTAssertEqual(footer.minY - backspaceFrame.maxY, backspaceFrame.minY - keyFrame.maxY, accuracy: 2)
        capture(app, "cards-fmc-editor-top")
        let origin = app.coordinate(withNormalizedOffset: .zero)
        let x = editor.frame.midX - app.frame.minX
        let editorTop = origin.withOffset(CGVector(dx: x, dy: activeScramble.maxY - app.frame.minY + 18))
        let editorBottom = origin.withOffset(CGVector(dx: x, dy: keyFrame.minY - app.frame.minY - 52))
        editorBottom.press(forDuration: 0.05, thenDragTo: editorTop)
        XCTAssertTrue(key.isHittable)
        let scrolledFirstY = firstCell.frame.minY
        XCTAssertTrue(!firstCell.exists || firstY - scrolledFirstY > 10,
                      "Expected actual content movement, got y=\(firstY) → \(scrolledFirstY)")
        XCTAssertEqual(countdown.frame.minY, activeClock.minY, accuracy: 1)
        XCTAssertEqual(scramble.frame.minY, activeScramble.minY, accuracy: 1)
        XCTAssertEqual(submit.frame.minY, footer.minY, accuracy: 1)
        XCTAssertEqual(notes.frame, notesFrame)
        XCTAssertEqual(key.frame, keyFrame)
        XCTAssertEqual(backspace.frame, backspaceFrame)
        XCTAssertTrue(submit.isHittable)
        capture(app, "cards-fmc-editor-bottom")
        XCTAssertTrue(notes.isHittable)
        notes.tap()
        let notesCard = app.descendants(matching: .any)["fmc-notes-card"].firstMatch
        XCTAssertTrue(notesCard.waitForExistence(timeout: 4))
        XCTAssertEqual(notesCard.frame.midY, app.frame.midY, accuracy: 36)
        XCTAssertFalse(app.buttons["event-attempt-backspace"].firstMatch.isHittable)
        XCTAssertFalse(submit.isHittable)
        capture(app, "cards-fmc-notes")
        let done = app.buttons["Done"].firstMatch
        XCTAssertTrue(done.waitForExistence(timeout: 4))
        done.tap()
        for move in ["F2", "U", "R", "U'", "R'"] {
            let button = app.buttons["event-attempt-key-" + move].firstMatch
            XCTAssertTrue(button.isHittable)
            button.tap()
        }
        app.buttons["Rotation"].firstMatch.tap()
        let rotation = app.buttons["event-attempt-key-x2"].firstMatch
        for _ in 0..<12 { rotation.tap() }
        editorTop.press(forDuration: 0.05, thenDragTo: editorBottom)
        XCTAssertFalse(submit.frame.intersects(notes.frame))
        XCTAssertEqual(submit.frame, footer)
        submit.tap()
        let headline = app.staticTexts["fmc-result-headline"].firstMatch
        XCTAssertTrue(headline.waitForExistence(timeout: 8))
        XCTAssertEqual(headline.label, "5 moves")
        let save = app.buttons["event-attempt-save"].firstMatch
        XCTAssertTrue(save.isHittable)
        XCTAssertEqual(save.value as? String, "Native bottom edge")
        capture(app, "cards-fmc-valid-review")
        let saveFrame = save.frame
        let firstMove = app.buttons["fmc-replay-move-1"].firstMatch
        XCTAssertTrue(firstMove.exists)
        let beforeScroll = firstMove.frame.minY
        // The SceneKit replay consumes drags in its own bounds. Scroll in the
        // gutter so this check exercises the Review scroll view.
        origin.withOffset(CGVector(dx: 8, dy: saveFrame.minY - 95))
            .press(forDuration: 0.05, thenDragTo:
                origin.withOffset(CGVector(dx: 8, dy: saveFrame.minY - 280)))
        XCTAssertGreaterThan(beforeScroll - firstMove.frame.minY, 10)
        XCTAssertEqual(save.frame.minY, saveFrame.minY, accuracy: 1)
        XCTAssertTrue(save.isHittable)
        capture(app, "cards-fmc-save-after-scroll")
        save.tap()
        XCTAssertTrue(start.waitForExistence(timeout: 8))
    }

    @MainActor func testFMCNotesMorphAndPress() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["CUBEFLOW_FMC_VISUAL_FIXTURE"] = "1"
        launchTimer(app, arrangement: "cards", textSize: "64")
        defer { app.terminate() }
        let event = app.buttons["timer-event-menu"].firstMatch
        XCTAssertTrue(event.waitForExistence(timeout: 15))
        event.tap()
        // Bring FMC into the native menu viewport before tapping its accessibility item.
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.45, dy: 0.60))
            .press(forDuration: 0.05, thenDragTo:
                app.coordinate(withNormalizedOffset: CGVector(dx: 0.45, dy: 0.28)))
        app.buttons["3x3 FMC"].firstMatch.tap()
        let start = app.buttons["timer-fmc-start"].firstMatch
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate:
            NSPredicate(format: "enabled == YES"), object: start)], timeout: 15), .completed)
        start.tap()
        let editor = app.scrollViews["fmc-editor-scroll"].firstMatch
        XCTAssertTrue(editor.waitForExistence(timeout: 8))
        let notes = app.buttons["event-attempt-notes"].firstMatch
        let backspace = app.buttons["event-attempt-backspace"].firstMatch
        let submit = app.buttons["event-attempt-submit"].firstMatch
        XCTAssertTrue(notes.isHittable)
        let buttonFrame = notes.frame, backspaceFrame = backspace.frame, footerFrame = submit.frame
        XCTAssertEqual(buttonFrame.height, 44, accuracy: 1)
        capture(app, "notes-pass5-closed")
        notes.tap()
        let card = app.descendants(matching: .any)["fmc-notes-card"].firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 4))
        XCTAssertFalse(backspace.isHittable)
        XCTAssertFalse(submit.isHittable)
        capture(app, "notes-pass5-open")
        // Hold the blank header, away from Done and the text editor's selection gestures.
        card.coordinate(withNormalizedOffset: CGVector(dx: 0.55, dy: 0.035)).press(forDuration: 1.5)
        XCTAssertTrue(card.exists)
        let scratchpad = app.textViews["event-attempt-notes-editor"].firstMatch
        XCTAssertTrue(scratchpad.isHittable)
        scratchpad.tap()
        let keyboard = app.keyboards.firstMatch
        XCTAssertTrue(keyboard.waitForExistence(timeout: 4))
        let done = app.buttons["Done"].firstMatch
        XCTAssertTrue(done.isHittable)
        XCTAssertLessThanOrEqual(done.frame.maxY, keyboard.frame.minY)
        XCTAssertFalse(backspace.isHittable)
        XCTAssertFalse(submit.isHittable)
        scratchpad.typeText("R")
        XCTAssertEqual(scratchpad.value as? String, "R")
        scratchpad.typeText(XCUIKeyboardKey.delete.rawValue)
        capture(app, "notes-keyboard-open")
        let dismissArea = app.buttons["fmc-notes-dismiss-keyboard"].firstMatch
        XCTAssertTrue(dismissArea.isHittable)
        XCTAssertFalse(dismissArea.frame.intersects(scratchpad.frame))
        dismissArea.tap()
        XCTAssertTrue(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate:
            NSPredicate(format: "exists == NO"), object: keyboard)], timeout: 4) == .completed)
        XCTAssertTrue(card.exists)
        XCTAssertFalse(submit.isHittable)
        capture(app, "notes-keyboard-dismissed")
        done.tap()
        XCTAssertTrue(notes.waitForExistence(timeout: 4))
        XCTAssertFalse(keyboard.exists)
        XCTAssertEqual(notes.frame, buttonFrame)
        XCTAssertEqual(backspace.frame, backspaceFrame)
        XCTAssertEqual(submit.frame, footerFrame)
        capture(app, "notes-pass5-returned")

        notes.tap()
        XCTAssertTrue(scratchpad.waitForExistence(timeout: 4))
        XCTAssertTrue(done.waitForExistence(timeout: 4))
        done.tap()
        XCTAssertTrue(notes.waitForExistence(timeout: 4))
        XCTAssertEqual(notes.frame, buttonFrame)
    }

    @MainActor func testFMCBackspaceRepeatAndDarkNotes() {
        continueAfterFailure = false
        let appearance = XCUIDevice.shared.appearance
        XCUIDevice.shared.appearance = .dark
        defer { XCUIDevice.shared.appearance = appearance }
        let app = XCUIApplication()
        launchTimer(app)
        defer { app.terminate() }
        let event = app.buttons["timer-event-menu"].firstMatch
        XCTAssertTrue(event.waitForExistence(timeout: 15))
        event.tap()
        app.buttons["3x3 FMC"].firstMatch.tap()
        let start = app.buttons["timer-fmc-start"].firstMatch
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate:
            NSPredicate(format: "enabled == YES"), object: start)], timeout: 15), .completed)
        start.tap()
        let editor = app.scrollViews["fmc-editor-scroll"].firstMatch
        XCTAssertTrue(editor.waitForExistence(timeout: 8))
        editor.swipeUp()
        let key = app.buttons["event-attempt-key-R"].firstMatch
        let backspace = app.buttons["event-attempt-backspace"].firstMatch
        let count = app.staticTexts["fmc-entry-count"].firstMatch
        for _ in 0..<8 { key.tap() }
        XCTAssertEqual(count.label, "8/80")
        backspace.tap()
        XCTAssertEqual(count.label, "7/80")
        let away = editor.coordinate(withNormalizedOffset: CGVector(dx: 0.22, dy: 0.25))
        backspace.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            .press(forDuration: 0.1, thenDragTo: away)
        XCTAssertEqual(count.label, "7/80", "Moving off before repeat starts must not delete")
        if !backspace.isHittable { editor.swipeUp() }
        backspace.press(forDuration: 2)
        let remaining = Int(count.label.split(separator: "/").first ?? "") ?? -1
        XCTAssertTrue((0...5).contains(remaining), "Holding Backspace must delete more than one move")
        if remaining > 0 { backspace.press(forDuration: 5) }
        XCTAssertEqual(count.label, "0/80")
        XCTAssertFalse(backspace.isEnabled)
        key.tap()
        let pause = app.buttons["event-attempt-pause-resume"].firstMatch
        pause.tap()
        XCTAssertFalse(backspace.isEnabled)
        XCTAssertEqual(count.label, "1/80")
        pause.tap()
        let notes = app.buttons["event-attempt-notes"].firstMatch
        capture(app, "classic-fmc-dark-editor")
        notes.tap()
        let card = app.descendants(matching: .any)["fmc-notes-card"].firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 5))
        capture(app, "classic-fmc-notes-dark")
        app.buttons["Done"].firstMatch.tap()
        XCTAssertTrue(backspace.isHittable)
        backspace.tap()
        XCTAssertEqual(count.label, "0/80")
    }

    @MainActor func testFMCNotesKeyboardAndDismissalWithSystemReduceMotion() {
        continueAfterFailure = false
        let settings = XCUIApplication(bundleIdentifier: "com.apple.Preferences")
        settings.launch()
        let accessibility = settings.staticTexts["Accessibility"].firstMatch
        for _ in 0..<4 where !accessibility.isHittable { settings.swipeUp() }
        XCTAssertTrue(accessibility.isHittable)
        accessibility.tap()
        settings.staticTexts["Motion"].firstMatch.tap()
        let motion = settings.switches["Reduce Motion"].firstMatch
        XCTAssertTrue(motion.waitForExistence(timeout: 5))
        let originallyEnabled = motion.value as? String == "1"
        let switchEnd = motion.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5))
        if !originallyEnabled { switchEnd.tap() }
        defer {
            if !originallyEnabled {
                settings.activate()
                if motion.exists, motion.value as? String == "1" { switchEnd.tap() }
            }
        }
        let enabled = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == %@", "1"), object: motion)
        XCTAssertEqual(XCTWaiter.wait(for: [enabled], timeout: 5), .completed)

        let app = XCUIApplication()
        launchTimer(app)
        defer { app.terminate() }
        let event = app.buttons["timer-event-menu"].firstMatch
        XCTAssertTrue(event.waitForExistence(timeout: 15))
        event.tap()
        app.buttons["3x3 FMC"].firstMatch.tap()
        let start = app.buttons["timer-fmc-start"].firstMatch
        let ready = XCTNSPredicateExpectation(predicate: NSPredicate(format: "enabled == YES"), object: start)
        XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 20), .completed)
        start.tap()
        let notes = app.buttons["event-attempt-notes"].firstMatch
        XCTAssertTrue(notes.waitForExistence(timeout: 8))
        XCTAssertTrue(notes.isHittable)
        XCTAssertEqual(notes.label, "Notes")
        notes.tap()
        let editor = app.textViews["event-attempt-notes-editor"].firstMatch
        XCTAssertTrue(editor.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["event-attempt-pause-resume"].exists)
        editor.tap()
        editor.typeText("Local")
        app.buttons["Done"].firstMatch.tap()
        app.buttons["event-attempt-key-R"].firstMatch.tap()
        XCTAssertTrue(app.buttons["1. R"].exists)
        app.buttons["event-attempt-discard"].tap()
        app.alerts.firstMatch.buttons["Discard Attempt"].tap()
        XCTAssertTrue(event.waitForExistence(timeout: 8))
    }
}
#endif
