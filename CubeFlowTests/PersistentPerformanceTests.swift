import CoreData
#if DEBUG && os(iOS)
import SwiftUI
import UIKit
#endif
import XCTest
@testable import CubeFlow

@MainActor final class PersistentPerformanceTests: XCTestCase {
    func testSQLiteHistoryAndManySessionCounts() async throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("CubeFlow-SQLite-Benchmark-\(UUID())", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let model = PersistenceController(inMemory: true).container.managedObjectModel
        let container = NSPersistentContainer(name: "Benchmark", managedObjectModel: model)
        let description = NSPersistentStoreDescription(url: directory.appendingPathComponent("isolated.sqlite"))
        description.type = NSSQLiteStoreType
        container.persistentStoreDescriptions = [description]
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            container.loadPersistentStores { _, error in
                if let error { continuation.resume(throwing: error) }
                else { continuation.resume() }
            }
        }
        var canCloseStore = true
        defer {
            if canCloseStore {
                for store in container.persistentStoreCoordinator.persistentStores {
                    try? container.persistentStoreCoordinator.remove(store)
                }
                try? FileManager.default.removeItem(at: directory)
            }
        }
        let writer = container.newBackgroundContext()
        let sizes = [1_000, 10_000, 50_000, 100_000]
        let ids = try await writer.perform {
            var ids: [UUID] = []
            for (offset, size) in (sizes + Array(repeating: 0, count: 252)).enumerated() {
                let session = Session(name: "Fixture \(offset)", context: writer)
                ids.append(session.id)
                try writer.save()
                let objectID = session.objectID
                for first in stride(from: 0, to: size, by: 1_000) {
                    let owner = try writer.existingObject(with: objectID) as! Session
                    for index in first..<min(first + 1_000, size) {
                        let solve = Solve(time: 8 + Double(index % 171) / 100,
                            scramble: "R U R' U'", event: "3x3", session: owner, context: writer)
                        solve.date = Date(timeIntervalSince1970: Double(index))
                        solve.result = index % 31 == 0 ? .dnf : index % 17 == 0 ? .plusTwo : .solved
                        solve.inputSourceRaw = SolveInputSource.appTimer.rawValue
                    }
                    try writer.save()
                    writer.reset()
                }
            }
            return ids
        }
        let reader = SessionSolveSnapshotReader(viewContext: container.viewContext)
        for (id, size) in zip(ids, sizes) {
            var durations: [Double] = []
            for _ in 0..<3 {
                let start = ProcessInfo.processInfo.systemUptime
                let rows = try await reader.load(sessionID: id)
                durations.append((ProcessInfo.processInfo.systemUptime - start) * 1_000)
                XCTAssertEqual(rows.count, size)
                XCTAssertEqual(rows.first?.date, Date(timeIntervalSince1970: Double(size - 1)))
                XCTAssertEqual(rows.last?.date, Date(timeIntervalSince1970: 0))
                XCTAssertTrue(rows.allSatisfy { $0.inputSourceRaw == SolveInputSource.appTimer.rawValue })
            }
            print("[SQLitePerf] history rows=\(size) trials_ms=\(durations)")
        }
        for _ in 0..<3 {
            let start = ProcessInfo.processInfo.systemUptime
            let counts = try await reader.counts(sessionIDs: ids)
            let ms = (ProcessInfo.processInfo.systemUptime - start) * 1_000
            XCTAssertEqual(ids.enumerated().map { counts[$0.element] }, sizes.map(Optional.some) + Array(repeating: 0, count: 252))
            print("[SQLitePerf] session_counts sessions=\(ids.count) solves=161000 ms=\(ms)")
        }
        // Candidate query shape only: compare against the production reader before adopting it.
        for _ in 0..<3 {
            let start = ProcessInfo.processInfo.systemUptime
            let grouped = try await writer.perform {
                writer.reset()
                let sessions = NSFetchRequest<Session>(entityName: Session.entityName)
                sessions.predicate = NSPredicate(format: "id IN %@", ids)
                sessions.returnsObjectsAsFaults = false
                let identities = Dictionary(uniqueKeysWithValues: try writer.fetch(sessions).map { ($0.objectID, $0.id) })
                let count = NSExpressionDescription()
                count.name = "solveCount"
                count.expression = NSExpression(forFunction: "count:", arguments: [NSExpression(forKeyPath: "id")])
                count.expressionResultType = .integer64AttributeType
                let request = NSFetchRequest<NSDictionary>(entityName: Solve.entityName)
                request.resultType = .dictionaryResultType
                request.propertiesToFetch = ["session", count]
                request.propertiesToGroupBy = ["session"]
                request.predicate = NSPredicate(format: "session.id IN %@", ids)
                request.includesPendingChanges = false
                var values = Dictionary(uniqueKeysWithValues: ids.map { ($0, 0) })
                for row in try writer.fetch(request) {
                    guard let objectID = row["session"] as? NSManagedObjectID, let id = identities[objectID],
                          let value = row["solveCount"] as? NSNumber else {
                        throw NSError(domain: "SQLiteFixture", code: 1)
                    }
                    values[id] = value.intValue
                }
                return values
            }
            let ms = (ProcessInfo.processInfo.systemUptime - start) * 1_000
            XCTAssertEqual(ids.map { grouped[$0] }, sizes.map(Optional.some) + Array(repeating: 0, count: 252))
            print("[SQLitePerf] grouped_candidate sessions=\(ids.count) solves=161000 ms=\(ms)")
        }
        let missingID = UUID()
        let empty = try await reader.counts(sessionIDs: [])
        XCTAssertTrue(empty.isEmpty)
        let subset = try await reader.counts(sessionIDs: [ids[0], ids[255], missingID])
        XCTAssertEqual(subset, [ids[0]: 1_000, ids[255]: 0, missingID: 0])
        let movedID = try await writer.perform {
            let request = NSFetchRequest<Solve>(entityName: Solve.entityName)
            request.predicate = NSPredicate(format: "session.id == %@", ids[0] as CVarArg)
            request.fetchLimit = 1
            let solve = try XCTUnwrap(writer.fetch(request).first)
            let destination = NSFetchRequest<Session>(entityName: Session.entityName)
            destination.predicate = NSPredicate(format: "id == %@", ids[255] as CVarArg)
            solve.session = try XCTUnwrap(writer.fetch(destination).first)
            try writer.save()
            return solve.objectID
        }
        let moved = try await reader.counts(sessionIDs: [ids[0], ids[255]])
        XCTAssertEqual(moved, [ids[0]: 999, ids[255]: 1])
        try await writer.perform {
            writer.delete(try writer.existingObject(with: movedID))
            try writer.save()
        }
        let deleted = try await reader.counts(sessionIDs: [ids[0], ids[255]])
        XCTAssertEqual(deleted, [ids[0]: 999, ids[255]: 0])
        #if DEBUG && os(iOS)
        if ProcessInfo.processInfo.environment["CUBEFLOW_SQLITE_MOUNTED_BENCHMARK"] == "1" {
            canCloseStore = false
            try await mountedWorkload(container: container, sessionIDs: ids)
            canCloseStore = true
        }
        #endif
    }

    #if DEBUG && os(iOS)
    private func mountedWorkload(container: NSPersistentContainer, sessionIDs: [UUID]) async throws {
        let name = "MountedSQLite.\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        defaults.set(sessionIDs[1].uuidString, forKey: "selectedSessionID")
        defaults.set("en", forKey: "appLanguage")
        defaults.set("all", forKey: "dataSolveResultFilter")
        defaults.set("newest", forKey: "dataSolveSortOption")
        let context = container.viewContext, probe = AppPerformanceProbe()
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        window.frame = CGRect(x: 0, y: 0, width: 393, height: 852)
        let started = ProcessInfo.processInfo.systemUptime
        window.rootViewController = UIHostingController(rootView: DataTabView(isSelectingSolves: .constant(false))
            .environment(\.managedObjectContext, context).environment(\.appPerformanceProbe, probe)
            .environment(\.locale, Locale(identifier: "en"))
            .defaultAppStorage(defaults))
        window.windowLevel = .alert + 1; window.makeKeyAndVisible()
        weak var hostingController = window.rootViewController
        weak var hostingView = window.rootViewController?.view
        func detach() {
            window.isHidden = true; window.rootViewController = nil
            probe.dataSelect = nil; probe.dataToggleAll = nil; probe.dataToggleOne = nil
            probe.dataSelection = nil; probe.dataOpenSessionSheet = nil
            probe.dataChooseSession = nil; probe.dataCloseSessionSheet = nil; probe.dataSessionSelection = nil
        }
        defer { detach() }
        func wait(_ predicate: () -> Bool) async throws {
            let deadline = ProcessInfo.processInfo.systemUptime + 30
            while !predicate() && ProcessInfo.processInfo.systemUptime < deadline {
                try await Task.sleep(nanoseconds: 10_000_000)
            }
            XCTAssertTrue(predicate(), "Persistent mounted workload exceeded its state deadline")
            if !predicate() { throw NSError(domain: "MountedSQLiteDeadline", code: 1) }
        }
        try await wait { probe.dataCount == 10_000 && probe.dataOpenSessionSheet != nil }
        print("[MountedSQLite] initial_10000_publication_ms=\((ProcessInfo.processInfo.systemUptime-started)*1000)")
        print("[MountedSQLite] registered_after_10000=\(context.registeredObjects.filter { $0 is Solve }.count)")
        let initialLoads = probe.dataRequests
        try XCTUnwrap(probe.dataOpenSessionSheet)()
        try await wait { probe.dataChooseSession != nil }
        var actions: [Double] = []
        for id in [sessionIDs[3], sessionIDs[1], sessionIDs[2], sessionIDs[3]] {
            let start = ProcessInfo.processInfo.systemUptime
            try XCTUnwrap(probe.dataChooseSession)(id)
            XCTAssertEqual(probe.dataSessionSelection?(), id.uuidString)
            actions.append((ProcessInfo.processInfo.systemUptime-start)*1000)
            await Task.yield()
        }
        XCTAssertEqual(probe.dataRequests, initialLoads)
        XCTAssertEqual(probe.dataCount, 10_000)
        let close = ProcessInfo.processInfo.systemUptime
        try XCTUnwrap(probe.dataCloseSessionSheet)()
        try await wait { probe.dataCount == 100_000 && probe.dataSelection?().visible.count == 100_000 }
        XCTAssertEqual(probe.dataRequests, initialLoads + 1)
        print("[MountedSQLite] selector_actions_ms=\(actions) final_100000_publication_ms=\((ProcessInfo.processInfo.systemUptime-close)*1000)")
        print("[MountedSQLite] registered_after_100000=\(context.registeredObjects.filter { $0 is Solve }.count)")
        try XCTUnwrap(probe.dataSelect)(true)
        let selecting = ProcessInfo.processInfo.systemUptime
        try XCTUnwrap(probe.dataToggleAll)()
        try await wait { probe.dataSelection?().selected.count == 100_000 }
        let all = (ProcessInfo.processInfo.systemUptime-selecting)*1000
        let deselecting = ProcessInfo.processInfo.systemUptime
        try XCTUnwrap(probe.dataToggleAll)()
        try await wait { probe.dataSelection?().selected.isEmpty == true }
        print("[MountedSQLite] select_all_100000_ms=\(all) deselect_all_ms=\((ProcessInfo.processInfo.systemUptime-deselecting)*1000)")
        try XCTUnwrap(probe.dataSelect)(false)
        let request = NSFetchRequest<Session>(entityName: Session.entityName)
        request.predicate = NSPredicate(format: "id == %@", sessionIDs[3] as CVarArg)
        let session = try XCTUnwrap(context.fetch(request).first)
        print("[MountedSQLite] registered_before_insert=\(context.registeredObjects.filter { $0 is Solve }.count)")
        let insertionStart = ProcessInfo.processInfo.systemUptime
        let solve = Solve(time: 12.34, scramble: "R U F2", event: "3x3", inputSource: .manualEntry,
            session: session, context: context)
        let insertionTime = (ProcessInfo.processInfo.systemUptime-insertionStart)*1000
        print("[MountedSQLite] insertion_ms=\(insertionTime) registered_after_insert=\(context.registeredObjects.filter { $0 is Solve }.count)")
        let saveStart = ProcessInfo.processInfo.systemUptime
        try context.save()
        NotificationCenter.default.post(name: Notification.Name("CubeFlowSolvesDidChange"), object: nil)
        try await wait { probe.dataCount == 100_001 && probe.dataSelection?().visible.contains(solve.id) == true }
        print("[MountedSQLite] save_to_publication_ms=\((ProcessInfo.processInfo.systemUptime-saveStart)*1000) main_registered_solves=\(context.registeredObjects.filter { $0 is Solve }.count)")
        detach()
        try await wait { hostingController == nil && hostingView == nil }
        context.reset()
    }
    #endif
}
