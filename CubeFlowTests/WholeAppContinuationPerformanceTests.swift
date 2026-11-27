#if os(iOS) && DEBUG
import CoreData
import SwiftUI
import UIKit
import XCTest
@testable import CubeFlow

@MainActor final class WholeAppContinuationPerformanceTests: XCTestCase {
    func testScheduleAxisBatchFormattingPreservesLocaleAndMeasuresEquivalentWork() {
        let dates = (0..<33).map { Date(timeIntervalSince1970: 1_793_592_000 + Double($0 * 1800)) }
        func reference(_ language: String) -> [String] {
            dates.map { date in
                let formatter = DateFormatter()
                formatter.locale = appLocale(for: language)
                formatter.timeZone = CubingChinaDetailAdapter.timeZone
                formatter.dateFormat = "HH:mm"
                return formatter.string(from: date)
            }
        }
        for language in ["en", "zh-Hans", "zh-Hant", "ja", "ko", "es", "pt-BR", "fr", "de", "it",
                         "pl", "pt-PT", "id", "tr", "vi", "ru", "th", "hi", "ar"] {
            let expected = reference(language)
            XCTAssertEqual(CompetitionScheduleTimeLabels.strings(dates, language: language), expected)
            XCTAssertEqual(CompetitionScheduleTimeLabels.strings([], language: language), [])
        }
        var before: [Double] = [], after: [Double] = []
        let expected = reference("en")
        for trial in 0..<7 {
            // Alternate order to reduce systematic warm-up/order bias.
            for optimized in trial.isMultiple(of: 2) ? [false, true] : [true, false] {
                let start = ProcessInfo.processInfo.systemUptime
                let values = (0..<20).map { _ in optimized
                    ? CompetitionScheduleTimeLabels.strings(dates, language: "en") : reference("en") }
                let elapsed = (ProcessInfo.processInfo.systemUptime - start) * 1_000
                XCTAssertTrue(values.allSatisfy { $0 == expected })
                if optimized { after.append(elapsed) } else { before.append(elapsed) }
            }
        }
        print("[SchedulePerf] builds=20 labels_per_build=33 before_ms=\(before) after_ms=\(after)")
    }

    func testInMemorySessionCountsKeepCommittedOwnershipAndReloadCorrections() async throws {
        // The app's inMemory helper is SQLite at /dev/null, not NSInMemoryStoreType.
        let container = NSPersistentContainer(name: "NonSQLiteCounts",
            managedObjectModel: PersistenceController(inMemory: true).container.managedObjectModel)
        let description = NSPersistentStoreDescription()
        description.type = NSInMemoryStoreType
        container.persistentStoreDescriptions = [description]
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            container.loadPersistentStores { _, error in
                if let error { continuation.resume(throwing: error) } else { continuation.resume() }
            }
        }
        XCTAssertEqual(container.persistentStoreCoordinator.persistentStores.map(\.type), [NSInMemoryStoreType])
        let context = container.viewContext
        let first = Session(name: "First", context: context), second = Session(name: "Second", context: context)
        let solve = Solve(time: 10, event: "3x3", session: first, context: context)
        try context.save()
        let reader = SessionSolveSnapshotReader(viewContext: context), missing = UUID()
        let original = try await reader.counts(sessionIDs: [first.id, second.id, missing])
        XCTAssertEqual(original, [first.id: 1, second.id: 0, missing: 0])
        solve.session = second
        let unsaved = try await reader.counts(sessionIDs: [first.id, second.id])
        XCTAssertEqual(unsaved, [first.id: 1, second.id: 0], "Private snapshots read committed data")
        try context.save()
        let moved = try await reader.counts(sessionIDs: [first.id, second.id])
        XCTAssertEqual(moved, [first.id: 0, second.id: 1])
        context.delete(solve); try context.save()
        let deleted = try await reader.counts(sessionIDs: [first.id, second.id])
        XCTAssertEqual(deleted, [first.id: 0, second.id: 0])
    }

    func testMountedFTOGenerationDiagramPrefetchAndRapidNavigation() async throws {
        let persistence = PersistenceController(inMemory: true), context = persistence.container.viewContext
        let first = Session(name: "FTO first", selectedEventRawValue: PuzzleEvent.fto.rawValue, context: context)
        let second = Session(name: "FTO second", selectedEventRawValue: PuzzleEvent.fto.rawValue, context: context)
        try context.save()
        let defaults = UserDefaults.standard
        let settings: [String: Any] = ["selectedSessionID": first.id.uuidString, "enteringTimesWith": "timer",
            "timerArrangement": "cards", "timerMinimalMode": false, "appLanguage": "en",
            "wcaInspectionEnabled": false, "smartCubeReadySound": false, "showNextScrambleButton": true]
        let previous = settings.map { ($0.key, defaults.object(forKey: $0.key)) }
        settings.forEach { defaults.set($0.value, forKey: $0.key) }
        defer { previous.forEach { defaults.set($0.1, forKey: $0.0) } }
        let probe = SmartCubeTimerGuidanceProbe()
        var generationTimes: [Double] = [], reasons: [String] = []
        // Observe real generation; the mounted Timer still prepares and commits its own diagram.
        probe.generate = { owner, reason, complete in
            let start = ProcessInfo.processInfo.systemUptime
            reasons.append(reason)
            TimerScrambleGenerator.generate(for: owner, reason: reason) { payload in
                generationTimes.append((ProcessInfo.processInfo.systemUptime - start) * 1_000)
                complete(payload)
            }
        }
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        window.frame = CGRect(x: 0, y: 0, width: 393, height: 852)
        let start = ProcessInfo.processInfo.systemUptime
        window.rootViewController = UIHostingController(rootView: TimerTabView()
            .environment(\.managedObjectContext, context).environment(\.smartCubeTimerGuidanceProbe, probe))
        window.windowLevel = .alert + 1; window.makeKeyAndVisible()
        defer { window.isHidden = true; window.rootViewController = nil; probe.reset() }
        func wait(_ predicate: () -> Bool) async throws {
            let deadline = ProcessInfo.processInfo.systemUptime + 15
            while !predicate() && ProcessInfo.processInfo.systemUptime < deadline {
                try await Task.sleep(nanoseconds: 2_000_000)
            }
            XCTAssertTrue(predicate(), "FTO mounted lifecycle exceeded 15 s; do not count an incomplete request as fast")
            if !predicate() { throw NSError(domain: "FTOMountedDeadline", code: 1) }
        }
        func ready() -> Bool {
            guard let snapshot = probe.snapshot?(), snapshot.event == .fto,
                  let diagram = snapshot.diagram, diagram.scramble == snapshot.scramble,
                  diagram.puzzleKey == "fto", FTOScrambler.isValidNotation(snapshot.scramble),
                  !snapshot.scramble.isEmpty else { return false }
            switch diagram.content {
            case .vector: return true
            case .png(let bytes): return UIImage(data: bytes) != nil
            }
        }
        try await wait { ready() }
        print("[FTOMounted] first_text_diagram_ms=\((ProcessInfo.processInfo.systemUptime - start) * 1_000)")
        var nextTimes: [Double] = [], readyHits = 0, texts = Set<String>()
        for index in 0..<24 {
            let old = try XCTUnwrap(probe.snapshot?().scramble)
            texts.insert(old)
            if index.isMultiple(of: 3) { try await wait { probe.snapshot?().prefetchIsReady == true } }
            if probe.snapshot?().prefetchIsReady == true { readyHits += 1 }
            let requested = ProcessInfo.processInfo.systemUptime
            // Multiple taps while waiting must join the same prefetch rather than enqueue extra work.
            for _ in 0..<(index.isMultiple(of: 3) ? 1 : 6) { probe.next?() }
            try await wait { ready() && probe.snapshot?().scramble != old }
            nextTimes.append((ProcessInfo.processInfo.systemUptime - requested) * 1_000)
        }
        XCTAssertEqual(texts.count, 24)
        probe.selectEvent?(.fourByFourFast)
        probe.selectEvent?(.fto)
        defaults.set(second.id.uuidString, forKey: "selectedSessionID")
        try await wait { ready() && probe.snapshot?().sessionID == second.id }
        defaults.set(first.id.uuidString, forKey: "selectedSessionID")
        try await wait { ready() && probe.snapshot?().sessionID == first.id }
        probe.start?()
        let assigned = try XCTUnwrap(probe.snapshot?().assignment)
        XCTAssertEqual(assigned.scramble, probe.snapshot?().diagram?.scramble)
        XCTAssertEqual(assigned.sessionID, first.id)
        XCTAssertEqual(assigned.event, .fto)
        probe.stop?(10)
        print("[FTOMounted] next_samples=24 ready_prefetch_hits=\(readyHits) next_text_diagram_ms=\(nextTimes) generation_delivery_ms=\(generationTimes) reasons=\(reasons)")
    }

    func testSQLiteCountsAggregateDistinctObjectsWithSameSessionUUID() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("CountIdentity-\(UUID())")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let container = NSPersistentContainer(name: "CountIdentity",
            managedObjectModel: PersistenceController(inMemory: true).container.managedObjectModel)
        container.persistentStoreDescriptions = [NSPersistentStoreDescription(url: directory.appendingPathComponent("isolated.sqlite"))]
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            container.loadPersistentStores { _, error in
                if let error { continuation.resume(throwing: error) } else { continuation.resume() }
            }
        }
        defer {
            for store in container.persistentStoreCoordinator.persistentStores {
                try? container.persistentStoreCoordinator.remove(store)
            }
            try? FileManager.default.removeItem(at: directory)
        }
        let context = container.viewContext
        let first = Session(name: "Original", context: context), second = Session(name: "Imported twin", context: context)
        second.id = first.id
        for session in [first, first, second] { _ = Solve(time: 10, event: "3x3", session: session, context: context) }
        try context.save()
        let reference = NSFetchRequest<NSFetchRequestResult>(entityName: Solve.entityName)
        reference.predicate = NSPredicate(format: "session.id == %@", first.id as CVarArg)
        let reader = SessionSolveSnapshotReader(viewContext: context)
        let counts = try await reader.counts(sessionIDs: [first.id])
        XCTAssertEqual(counts[first.id], try context.count(for: reference))
        XCTAssertEqual(counts[first.id], 3)
    }

    func testObsoleteSessionGenerationDoesNotCreateDiagramWebViews() async throws {
        let persistence = PersistenceController(inMemory: true), context = persistence.container.viewContext
        let first = Session(name: "Obsolete", context: context), second = Session(name: "Current", context: context)
        try context.save()
        let defaults = UserDefaults.standard
        let settings: [String: Any] = ["selectedSessionID": first.id.uuidString, "enteringTimesWith": "timer",
            "timerArrangement": "cards", "timerMinimalMode": false, "appLanguage": "en"]
        let previous = settings.map { ($0.key, defaults.object(forKey: $0.key)) }
        settings.forEach { defaults.set($0.value, forKey: $0.key) }
        defer { previous.forEach { defaults.set($0.1, forKey: $0.0) } }
        let probe = SmartCubeTimerGuidanceProbe()
        var pending: [(TimerScrambleGenerationContext, @MainActor (TimerScrambleGenerationPayload) -> Void)] = []
        var requested: [TimerScrambleGenerationContext] = []
        probe.generate = { owner, _, complete in pending.append((owner, complete)) }
        probe.diagramRequested = { requested.append($0) }
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        window.frame = CGRect(x: 0, y: 0, width: 393, height: 852)
        window.rootViewController = UIHostingController(rootView: TimerTabView()
            .environment(\.managedObjectContext, context).environment(\.smartCubeTimerGuidanceProbe, probe))
        window.windowLevel = .alert + 1; window.makeKeyAndVisible()
        defer { window.isHidden = true; window.rootViewController = nil; probe.reset() }
        func wait(_ predicate: () -> Bool) async throws {
            for _ in 0..<300 {
                if predicate() { return }
                try await Task.sleep(nanoseconds: 10_000_000)
            }
            XCTFail("Mounted diagram ownership fixture did not settle")
            throw NSError(domain: "DiagramOwnershipFixture", code: 1)
        }
        try await wait { pending.contains { $0.0.sessionID == first.id } }
        try await wait { probe.snapshot?().bottomCardFrames.filter { !$0.isEmpty }.count == 2 }
        let pendingFrames = try XCTUnwrap(probe.snapshot?().bottomCardFrames)
        XCTAssertNil(probe.snapshot?().diagram, "The card must have a frame before diagram preparation")
        defaults.set(second.id.uuidString, forKey: "selectedSessionID")
        try await wait { pending.contains { $0.0.sessionID == second.id } }
        XCTAssertEqual(probe.snapshot?().bottomCardFrames, pendingFrames)
        let obsolete = pending.filter { $0.0.sessionID == first.id }
        for (owner, complete) in obsolete { complete(.init(context: owner, scrambles: ["R U F2"])) }
        // Drain scheduled MainActor work, without creating a renderer or waiting for a network.
        for _ in 0..<20 { await Task.yield() }
        XCTAssertEqual(requested.filter { $0.sessionID == first.id }.count, 0,
            "Stale generation must be rejected before allocating its WKWebView")
        print("[DiagramOwnership] obsolete_responses=\(obsolete.count) obsolete_diagrams=\(requested.filter { $0.sessionID == first.id }.count)")
        let current = try XCTUnwrap(pending.last { $0.0.sessionID == second.id })
        current.1(.init(context: current.0, scrambles: ["L D B2"]))
        try await wait { probe.snapshot?().diagram?.scramble == "L D B2" }
        XCTAssertEqual(probe.snapshot?().sessionID, second.id)
        XCTAssertEqual(probe.snapshot?().scramble, "L D B2")
        XCTAssertEqual(probe.snapshot?().bottomCardFrames, pendingFrames)
        XCTAssertEqual(requested.filter { $0.sessionID == second.id }.count, 1)
    }
}
#endif
