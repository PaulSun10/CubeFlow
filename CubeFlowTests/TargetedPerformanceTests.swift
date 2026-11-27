#if DEBUG && os(iOS)
import CoreData
import SwiftUI
import UIKit
import XCTest
@testable import CubeFlow

@MainActor final class TargetedPerformanceTests: XCTestCase {
    private func mount<V: View>(_ view: V) throws -> UIWindow {
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        window.frame = CGRect(x: 0, y: 0, width: 393, height: 852)
        window.rootViewController = UIHostingController(rootView: view)
        window.windowLevel = .alert + 1
        window.makeKeyAndVisible()
        return window
    }

    private func close(_ window: UIWindow) {
        window.isHidden = true
        window.rootViewController = nil
    }

    private func wait(_ predicate: () -> Bool) async throws {
        let deadline = ProcessInfo.processInfo.systemUptime + 5
        while !predicate(), ProcessInfo.processInfo.systemUptime < deadline {
            try await Task.sleep(nanoseconds: 10_000_000)
        }
        try XCTUnwrap(predicate() ? true : nil)
    }

    func testMountedTrainerClockAndParentWork() async throws {
        let probe = AppPerformanceProbe()
        let window = try mount(AlgRecognitionTrainerView(title: "Trainer", scopeTitle: "Fixture",
            languageCode: "en", setID: "OLL", scopeID: "fixture", level: .caseName, seeds: [])
            .environment(\.scenePhase, .active)
            .environment(\.appPerformanceProbe, probe))
        defer { close(window) }
        try await wait { probe.trainerClockBodies > 0 }
        try await Task.sleep(nanoseconds: 200_000_000)
        let before = (probe.trainerBodies, probe.trainerClockBodies)
        try await Task.sleep(nanoseconds: 3_200_000_000)
        print("[TargetedTrainer] parent=\(probe.trainerBodies - before.0) clock=\(probe.trainerClockBodies - before.1) window_s=3.2")
        XCTAssertGreaterThanOrEqual(probe.trainerClockBodies - before.1, 2)
        XCTAssertEqual(probe.trainerBodies, before.0, "Presentation ticks must not rebuild the Trainer")
    }

    func testMountedTouchDisplayCadenceAndSavedPrecision() async throws {
        let store = PersistenceController(inMemory: true), context = store.container.viewContext
        let session = Session(name: "Cadence", context: context)
        try context.save()
        let suite = "CubeFlow-display-test-\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set(session.id.uuidString, forKey: "selectedSessionID")
        defaults.set("classic", forKey: "timerArrangement")
        defaults.set(false, forKey: "wcaInspectionEnabled")
        let probe = AppPerformanceProbe(), timer = SmartCubeTimerGuidanceProbe()
        timer.generate = { owner, _, done in done(.init(context: owner, scrambles: ["R U F2"])) }
        for accuracy in [SolveTimeAccuracy.thousandths, .hundredths] {
            let window = try mount(TimerTabView()
                .environment(\.managedObjectContext, context)
                .defaultAppStorage(defaults)
                .environment(\.solveTimeAccuracy, accuracy)
                .environment(\.appPerformanceProbe, probe)
                .environment(\.smartCubeTimerGuidanceProbe, timer))
            do {
                defer { close(window); timer.reset() }
                timer.generate = { owner, _, done in done(.init(context: owner, scrambles: ["R U F2"])) }
                try await wait { timer.snapshot?().scramble == "R U F2" }
                probe.timerDisplayTicks = 0
                timer.start?()
                try await wait { probe.timerDisplayTicks > 0 }
                let start = ProcessInfo.processInfo.systemUptime
                let ticks = probe.timerDisplayTicks
                try await Task.sleep(nanoseconds: 1_500_000_000)
                print("[TargetedCadence] precision=\(accuracy.rawValue) callbacks=\(probe.timerDisplayTicks - ticks) wall_s=\(ProcessInfo.processInfo.systemUptime - start)")
                let finish = try XCTUnwrap(timer.finish)
                finish(1.234)
                let rows = try context.fetch(Solve.fetchRequest())
                XCTAssertEqual(try XCTUnwrap(rows.last).time, 1.234, accuracy: 0.000001)
                let stopped = probe.timerDisplayTicks
                try await Task.sleep(nanoseconds: 100_000_000)
                XCTAssertEqual(probe.timerDisplayTicks, stopped)
                rows.forEach(context.delete); try context.save()
                defaults.set("off", forKey: "timerUpdatingMode")
                try await wait { timer.snapshot?().assignment == nil }
                try await Task.sleep(nanoseconds: 150_000_000)
                timer.start?()
                try await wait { timer.snapshot?().assignment != nil }
                try await Task.sleep(nanoseconds: 100_000_000)
                XCTAssertEqual(probe.timerDisplayTicks, stopped, "Hidden live digits need no presentation callbacks")
                finish(1.237)
                let suppressed = try context.fetch(Solve.fetchRequest())
                XCTAssertEqual(try XCTUnwrap(suppressed.last).time, 1.237, accuracy: 0.000001)
                suppressed.forEach(context.delete); try context.save()
                defaults.set("on", forKey: "timerUpdatingMode")
            }
        }
    }

    func testPersistentInsertionStagesAndSettingsRoot() async throws {
        let model = PersistenceController(inMemory: true).container.managedObjectModel
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("CubeFlow-targeted-\(UUID())")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let container = NSPersistentContainer(name: "Targeted", managedObjectModel: model)
        let description = NSPersistentStoreDescription(url: directory.appendingPathComponent("fixture.sqlite"))
        container.persistentStoreDescriptions = [description]
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            container.loadPersistentStores { _, error in
                if let error { continuation.resume(throwing: error) }
                else { continuation.resume() }
            }
        }
        defer { try? FileManager.default.removeItem(at: directory) }
        let writer = container.newBackgroundContext(), context = container.viewContext
        let sizes = [1_000, 10_000, 50_000, 100_000]
        for size in sizes {
            let id = try await writer.perform {
                let session = Session(name: "Fixture", context: writer)
                try writer.save()
                let id = session.objectID
                for _ in 0..<(size / 1000) {
                    let owner = try XCTUnwrap(writer.existingObject(with: id) as? Session)
                    for _ in 0..<1000 {
                        _ = Solve(time: 12, scramble: "R U", event: "3x3", session: owner, context: writer)
                    }
                    try writer.save(); writer.reset()
                }
                return id
            }
            let owner = try XCTUnwrap(context.existingObject(with: id) as? Session)
            var stages: [String] = []
            var tick = ProcessInfo.processInfo.systemUptime
            func sample(_ stage: String) {
                let end = ProcessInfo.processInfo.systemUptime
                let solves = context.registeredObjects.compactMap { $0 as? Solve }
                stages.append("\(stage):\(solves.count)/\(solves.filter { !$0.isFault }.count)/\(owner.hasFault(forRelationshipNamed: "solves"))/\((end-tick)*1000)")
                tick = ProcessInfo.processInfo.systemUptime
            }
            sample("before")
            let solve = Solve(time: 1.234, scramble: "F2 U", event: "3x3", result: .plusTwo,
                inputSource: .appTimer, session: nil, context: context)
            sample("construct")
            solve.session = owner
            sample("assign")
            context.processPendingChanges()
            sample("notifications")
            try context.save()
            sample("save")
            print("[TargetedSQLite] size=\(size) registration/realized/relationshipFault/ms=\(stages)")
            let request = Solve.fetchRequest()
            request.predicate = NSPredicate(format: "session == %@", owner)
            XCTAssertEqual(try context.count(for: request), size + 1)
            XCTAssertEqual(solve.result, .plusTwo)
            XCTAssertEqual(solve.inputSource, .appTimer)
            XCTAssertEqual(solve.scramble, "F2 U")
            context.reset()
            if size <= 10_000 {
                let suite = "CubeFlow-settings-test-\(UUID())"
                let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
                defer { defaults.removePersistentDomain(forName: suite) }
                let window = try mount(SettingsTabView()
                    .environment(\.managedObjectContext, context).defaultAppStorage(defaults))
                defer { close(window) }
                try await wait { context.registeredObjects.contains { $0 is Session } }
                window.rootViewController?.view.layoutIfNeeded()
                print("[TargetedSettings] accumulated_rows=\(size == 1000 ? 1001 : 11002) root_registered_solves=\(context.registeredObjects.filter { $0 is Solve }.count)")
                XCTAssertFalse(context.registeredObjects.contains { $0 is Solve }, "Root Settings does not use solve history")
            }
        }
    }

    func testMountedSettingsPreviewStreakTracksInsertedDeletedAndMovedSolves() async throws {
        let store = PersistenceController(inMemory: true), context = store.container.viewContext
        let first = Session(name: "First", context: context), second = Session(name: "Second", context: context)
        let yesterday = try XCTUnwrap(Calendar.current.date(byAdding: .day, value: -1, to: .now))
        let previous = Solve(time: 10, date: yesterday, event: "3x3", session: first, context: context)
        try context.save()
        let probe = AppPerformanceProbe()
        var value: (Int, Bool)?
        probe.settingsPreviewStreak = { value = ($0, $1) }
        let window = try mount(SettingsTimerPreviewStreak { count, today in
            Text("\(count) \(today)")
        }.environment(\.managedObjectContext, context).environment(\.appPerformanceProbe, probe))
        defer { close(window); probe.settingsPreviewStreak = nil }
        try await wait { value?.0 == 1 && value?.1 == false }
        let current = Solve(time: 11, event: "3x3", session: second, context: context)
        try context.save()
        try await wait { value?.0 == 2 && value?.1 == true }
        previous.session = second
        try context.save()
        XCTAssertEqual(value?.0, 2, "The preview streak is global, not session-specific")
        context.delete(current); try context.save()
        try await wait { value?.0 == 1 && value?.1 == false }
    }
}
#endif
