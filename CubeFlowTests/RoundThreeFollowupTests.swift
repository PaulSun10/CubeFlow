#if os(iOS)
import XCTest
import CoreData
@testable import CubeFlow

@MainActor final class RoundThreeFollowupTests: XCTestCase {
    private func temporaryDirectory() -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
    }

    private func anchor(_ wall: Double, _ continuous: Double, boot: String? = "A") -> EventAttemptCheckpoint.Anchor {
        .init(wall: Date(timeIntervalSince1970: wall), continuous: continuous, boot: boot)
    }

    func testCheckpointRestoresEditsWithoutRewritingBatchAndRejectsStaleWrites() throws {
        let dir = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: dir) }
        let store = EventAttemptCheckpointStore(directory: dir)
        var draft = EventAttemptCheckpoint(id: UUID(), sessionID: UUID(), event: PuzzleEvent.threeByThreeFM.rawValue, count: 1)
        draft.phase = .active
        draft.start = anchor(1_000, 100)
        let original = try store.create(draft, scrambles: ["R U"])
        let batch = dir.appendingPathComponent("ordered-batch-v1.json")
        let originalBatchInode = try FileManager.default.attributesOfItem(atPath: batch.path)[.systemFileNumber] as? NSNumber
        var edited = original
        edited.solution = ["U'", "R'"]
        edited.cursor = 1
        edited.keyboard = "wide"
        edited.scratchpad = "Try insertion here"
        edited.notesOpen = true
        edited.warningIssued = true
        let latest = try store.update(edited)
        XCTAssertThrowsError(try store.update(original))
        XCTAssertEqual(try FileManager.default.attributesOfItem(atPath: batch.path)[.systemFileNumber] as? NSNumber, originalBatchInode)

        let restarted = EventAttemptCheckpointStore(directory: dir)
        XCTAssertEqual(try restarted.restore()?.draft, latest)
        XCTAssertEqual(try restarted.restore()?.scrambles, ["R U"])
        XCTAssertFalse(try restarted.canSave(latest))
        try restarted.discard(id: latest.id)
        XCTAssertThrowsError(try restarted.update(latest))
        XCTAssertNil(try EventAttemptCheckpointStore(directory: dir).restore())
    }

    func testHundredCubeRecoveryConcealmentAndExpiredStates() throws {
        let dir = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: dir) }
        let store = EventAttemptCheckpointStore(directory: dir)
        var draft = EventAttemptCheckpoint(id: UUID(), sessionID: UUID(), event: PuzzleEvent.threeByThreeMBLD.rawValue, count: 100)
        draft.phase = .scrambling
        let batch = (0..<100).map { "Scramble " + String($0) }
        draft = try store.create(draft, scrambles: batch)
        XCTAssertTrue(draft.exposesPreparationList)
        XCTAssertEqual(TimerMultiBlindListSheet.Batch(batch)?.scrambles, batch)
        XCTAssertEqual(TimerMultiBlindListSheet.Batch(Array(batch.prefix(50)))?.scrambles, Array(batch.prefix(50)))
        XCTAssertNil(TimerMultiBlindListSheet.Batch(batch + ["overflow"]))
        draft.start = anchor(10_000, 100)
        draft.phase = .active
        draft.memo = 1200
        _ = try store.update(draft)
        let restarted = EventAttemptCheckpointStore(directory: dir)
        let restored = try XCTUnwrap(restarted.restore())
        XCTAssertEqual(restored.scrambles, batch)
        XCTAssertEqual(restored.draft.memo, 1200)
        XCTAssertFalse(restored.draft.exposesPreparationList)
        var expired = restored.draft
        expired.reconcile(at: anchor(14_000, 4100))
        XCTAssertEqual(expired.phase, .entry)
        XCTAssertEqual(expired.elapsed, 3600)
        XCTAssertFalse(expired.exposesPreparationList)

        var fmc = EventAttemptCheckpoint(id: UUID(), sessionID: UUID(), event: "3x3 fm", count: 1)
        fmc.start = anchor(10000, 100)
        fmc.phase = .active
        fmc.notesOpen = true
        fmc.reconcile(at: anchor(14000, 4100))
        XCTAssertEqual(fmc.phase, .expired)
        XCTAssertFalse(fmc.notesOpen)
        XCTAssertFalse(try restarted.canSave(fmc))
    }

    func testClockAdjustmentsAndRebootCannotResetDeadline() {
        var draft = EventAttemptCheckpoint(id: UUID(), sessionID: UUID(), event: "3x3 fm", count: 1)
        draft.phase = .active
        draft.start = anchor(5000, 100)
        draft.recordTiming(at: anchor(6200, 1300))
        XCTAssertEqual(draft.elapsed(at: anchor(3000, 1500)), 1400)
        XCTAssertEqual(draft.elapsed(at: anchor(9900, 1500)), 1400)
        XCTAssertEqual(draft.elapsed(at: anchor(6400, 80, boot: "B")), 1400)
        XCTAssertEqual(draft.elapsed(at: anchor(4000, 80, boot: "B")), 3600)
        XCTAssertEqual(draft.elapsed(at: anchor(4000, 80, boot: nil)), 3600)
    }

    func testExplicitSaveAuthorizationRejectsStaleAndDiscardedResults() throws {
        let dir = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: dir) }
        let store = EventAttemptCheckpointStore(directory: dir)
        var draft = EventAttemptCheckpoint(id: UUID(), sessionID: UUID(), event: "3x3 fm", count: 1)
        draft.start = anchor(100, 100)
        draft.phase = .result
        draft.elapsed = 60
        let result = try store.create(draft, scrambles: ["R"])
        var copy = result
        copy.scratchpad = "A"
        let latest = try store.update(copy)
        XCTAssertFalse(try store.canSave(result))
        XCTAssertTrue(try store.canSave(latest))
        try store.discard(id: result.id)
        XCTAssertFalse(try store.canSave(latest))
        XCTAssertThrowsError(try store.update(latest))
    }

    func testActualBackupExportImportAndPersistencePreserveTypedMetadata() async throws {
        let source = PersistenceController(inMemory: true)
        let context = source.container.viewContext
        let session = Session(name: "Typed events", context: context)
        let fmc = EventAttempt(id: UUID(), scrambles: ["R"], startedAt: Date(timeIntervalSince1970: 1000),
            elapsed: 164.125, reachedLimit: false, outcome: .fewestMoves(solution: ["R'"], moves: 1, valid: true),
            scratchpad: "Private notes\nFirst insertion")
        let batch = (0..<100).map { "Test notation " + String($0) }
        let mbld = EventAttempt(id: UUID(), scrambles: batch, startedAt: Date(timeIntervalSince1970: 2000),
            elapsed: 3599.9, reachedLimit: false, outcome: .multiBlind(solved: 56, memo: 900), timePenalties: 2)
        let saved = [
            try Solve.saveEventAttempt(fmc, event: "3x3 fm", session: session, context: context),
            try Solve.saveEventAttempt(mbld, event: "3x3 mbld", session: session, context: context)
        ]
        let backup = try DataTransferManager.prepareExport(format: .cubeFlow, sessions: [session], solves: saved)
        let target = PersistenceController(inMemory: true)
        let imported = try DataTransferManager.prepareImport(backup.document.data, existingSessions: [Session]())
        try await DataTransferManager.importPreparedImport(imported, modelContext: target.container.viewContext, progress: { _ in })
        let reload = target.container.viewContext
        reload.reset()
        XCTAssertEqual(try reload.fetchSolve(with: fmc.id)?.eventAttempt, fmc)
        XCTAssertEqual(try reload.fetchSolve(with: mbld.id)?.eventAttempt, mbld)
        XCTAssertFalse(fmc.shareText().contains("Private notes"))
    }

    func testOfficialPrecisionAndFMCEventStatistics() {
        let preferences = NumeralPreferencesSnapshot.defaults
        XCTAssertEqual(SolveMetrics.formatOfficialSingle(7.769, decimals: 2, numeralPreferences: preferences), "7.76")
        XCTAssertEqual(SolveMetrics.formatOfficialSingle(9.999, decimals: 3, numeralPreferences: preferences), "9.99")
        XCTAssertEqual(SolveMetrics.formatOfficialSingle(599.999, decimals: 2, numeralPreferences: preferences), "9:59.99")
        XCTAssertEqual(SolveMetrics.formatOfficialSingle(600.999, decimals: 2, numeralPreferences: preferences), "10:00")
        let now = Date.now
        func sample(_ moves: Int, valid: Bool = true, elapsed: Double) -> SessionSolveSample {
            let id = UUID()
            let attempt = EventAttempt(id: id, scrambles: ["R"], startedAt: now, elapsed: elapsed, reachedLimit: false,
                outcome: .fewestMoves(solution: [], moves: moves, valid: valid))
            return .init(id: id, date: now, time: elapsed, resultRaw: valid ? "solved" : "dnf", scramble: "R",
                comment: "", eventRawValue: "3x3 fm", inputSourceRaw: EventAttempt.storageSource, eventAttempt: attempt)
        }
        let solves = [sample(57, elapsed: 10), sample(31, elapsed: 600), sample(34, elapsed: 50)]
        XCTAssertNil(solves[0].adjustedTime)
        let stats = EventAttemptStatistics(samples: solves)
        XCTAssertEqual(stats.bestFMC?.validMoveCount, 31)
        XCTAssertEqual(stats.recentFMCMean, 40.67)
        XCTAssertTrue(EventAttemptStatistics(samples: [sample(3, valid: false, elapsed: 5)] + solves)
            .recentFMCMean?.isNaN == true)
    }

    func testFMCManualPausePersistsAndWarningUsesEffectiveTime() throws {
        let directory = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = EventAttemptCheckpointStore(directory: directory)
        var draft = EventAttemptCheckpoint(id: UUID(), sessionID: UUID(), event: "3x3 fm", count: 1)
        draft.phase = .active
        draft.start = anchor(10000, 100)
        draft.notesOpen = true
        draft.scratchpad = "Private notes"
        draft.solution = ["R'"]
        draft = try store.create(draft, scrambles: ["R"])
        draft.togglePause(at: anchor(13299, 3399))
        _ = try store.update(draft)

        let restarted = EventAttemptCheckpointStore(directory: directory)
        draft = try XCTUnwrap(restarted.restore()?.draft)
        XCTAssertFalse(draft.notesOpen)
        XCTAssertEqual(draft.scratchpad, "Private notes")
        XCTAssertEqual(draft.elapsed(at: anchor(15000, 10, boot: "B")), 3299)
        XCTAssertFalse(draft.consumeFMCWarning(at: anchor(15000, 10, boot: "B")))
        draft.togglePause(at: anchor(15000, 10, boot: "B"))
        XCTAssertEqual(draft.accumulatedPausedTime, 1701)
        XCTAssertTrue(draft.consumeFMCWarning(at: anchor(15001, 11, boot: "B")))
        draft = try restarted.update(draft)
        XCTAssertFalse(draft.consumeFMCWarning(at: anchor(15002, 12, boot: "B")))
        draft.reconcile(at: anchor(15301, 311, boot: "B"))
        XCTAssertEqual(draft.phase, .expired)
        XCTAssertEqual(draft.elapsed, 3600)
    }

    func testFMCZeroMovesAndSubmissionWhilePaused() throws {
        let dir = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: dir) }
        var draft = EventAttemptCheckpoint(id: UUID(), sessionID: UUID(), event: "3x3 fm", count: 1)
        draft.phase = .active
        draft.start = anchor(1000, 100)
        draft.scratchpad = " \n"
        XCTAssertEqual(draft.submission, .discardEmpty)
        draft.scratchpad = "Keep this"
        XCTAssertEqual(draft.submission, .confirmDiscardNotes)
        draft.finish(at: anchor(1020, 120))
        XCTAssertEqual(draft.phase, .active)
        draft.solution = ["U"]
        draft.togglePause(at: anchor(1030, 130))
        draft.finish(at: anchor(1065, 165))
        XCTAssertEqual(draft.phase, .result)
        XCTAssertEqual(draft.elapsed, 30)
        XCTAssertEqual(draft.accumulatedPausedTime, 35)
        XCTAssertFalse(draft.isPaused)
        let store = EventAttemptCheckpointStore(directory: dir)
        let saved = try store.create(draft, scrambles: ["R"])
        let restarted = EventAttemptCheckpointStore(directory: dir)
        XCTAssertEqual(try restarted.restore()?.draft, saved)
        XCTAssertTrue(try restarted.canSave(saved))
    }

    func testPersistedMixedEventSnapshotsStayIsolatedAfterEqualCountEdits() async throws {
        let persistence = PersistenceController(inMemory: true)
        let context = persistence.container.viewContext
        let session = Session(name: "Mixed", context: context)
        let other = Session(name: "Other", context: context)
        let slow = Solve(time: 12, event: "3x3", session: session)
        let alias = Solve(time: 8, event: "333", session: session)
        let regular = Solve(time: 30, event: "444", session: session)
        let fast = Solve(time: 3, event: PuzzleEvent.fourByFourFast.rawValue, session: session)
        let elsewhere = Solve(time: 1, event: "3x3", session: other)
        let legacy = Solve(time: 45, event: "333fm", session: session)
        try context.save()
        let official = EventAttempt(id: UUID(), scrambles: ["R"], startedAt: .now, elapsed: 90, reachedLimit: false,
            outcome: .fewestMoves(solution: ["R'"], moves: 1, valid: true))
        let paused = EventAttempt(id: UUID(), scrambles: ["R"], startedAt: .now, elapsed: 95, reachedLimit: false,
            outcome: .fewestMoves(solution: ["R'"], moves: 1, valid: true), scratchpad: "private", pausedDuration: 20)
        _ = try Solve.saveEventAttempt(official, event: "3x3 fm", session: session, context: context)
        let pausedSolve = try Solve.saveEventAttempt(paused, event: "333fm", session: session, context: context)
        XCTAssertEqual(pausedSolve.date, paused.startedAt.addingTimeInterval(115))
        XCTAssertEqual(try Solve.saveEventAttempt(paused, event: "333fm", session: session, context: context).id, paused.id)
        let reader = SessionSolveSnapshotReader(viewContext: context)
        func load(_ event: PuzzleEvent, sessionID: UUID? = nil) async throws -> [SessionSolveSample] {
            try await reader.load(sessionID: sessionID ?? session.id, event: event)
        }
        let three = try await load(.threeByThree)
        XCTAssertEqual(Set(three.map(\.id)), Set([slow.id, alias.id]))
        let four = try await load(.fourByFour)
        XCTAssertEqual(four.map(\.id), [regular.id])
        let fourFast = try await load(.fourByFourFast)
        XCTAssertEqual(fourFast.map(\.id), [fast.id])
        let otherThree = try await load(.threeByThree, sessionID: other.id)
        XCTAssertEqual(otherThree.map(\.id), [elsewhere.id])
        let all = try await reader.load(sessionID: session.id)
        let scoped = EventScopedSolveStatistics(samples: all, event: .threeByThreeFM)
        XCTAssertTrue(scoped.timed.isEmpty)
        XCTAssertEqual(Set(scoped.attempts.map(\.id)), Set([official.id, paused.id]))
        let stats = EventAttemptStatistics(samples: scoped.attempts)
        XCTAssertEqual(stats.bestFMC?.id, official.id)
        XCTAssertEqual(stats.pausedFMCCount, 1)
        XCTAssertTrue(all.contains { $0.id == legacy.id })
        XCTAssertFalse(paused.shareText().contains("private"))

        alias.time = 20
        try context.save()
        let revised = try await load(.threeByThree)
        XCTAssertEqual(revised.count, three.count)
        XCTAssertEqual(revised.compactMap(\.adjustedTime).min(), 12)
    }

    func testFMCReplayPreservesOriginalRotationAndDNFSteps() throws {
        let solution = ["x", "R'"]
        let frames = try XCTUnwrap(FewestMovesValidation.replay(scramble: "R U", solution: solution))
        XCTAssertEqual(frames.count, 3)
        XCTAssertNotEqual(frames[0], frames[1])
        XCTAssertNotEqual(frames[1], frames[2])
        XCTAssertEqual(FewestMovesValidation.evaluate(scramble: "R U", solution: solution),
                       .fewestMoves(solution: solution, moves: 1, valid: false))
        XCTAssertEqual(FewestMovesValidation.evaluate(scramble: "R", solution: ["R'"]),
                       .fewestMoves(solution: ["R'"], moves: 1, valid: true))
    }

    func testEventScopedHistoryAndMeanRefreshAcrossMixedCaseImportAndMutations() async throws {
        let source = PersistenceController(inMemory: true)
        let sourceContext = source.container.viewContext
        let sourceSession = Session(name: "Imported", selectedEventRawValue: "4X4", context: sourceContext)
        let three = Solve(time: 41.4, event: "3x3", session: sourceSession)
        let package = try DataTransferManager.prepareExport(format: .cubeFlow, sessions: [sourceSession], solves: [three])
        let target = PersistenceController(inMemory: true)
        let context = target.container.viewContext
        let prepared = try DataTransferManager.prepareImport(package.document.data, existingSessions: [Session]())
        try await DataTransferManager.importPreparedImport(prepared, modelContext: context, progress: { _ in })
        let session = try XCTUnwrap(context.fetchSessionsSortedByCreationDate().first)
        XCTAssertEqual(session.selectedEventRawValue, "4X4")
        XCTAssertEqual(PuzzleEvent.fromSolveEvent(session.selectedEventRawValue), .fourByFour)
        XCTAssertEqual(PuzzleEvent.fromSolveEvent("4X4 FAST"), .fourByFourFast)
        XCTAssertEqual(PuzzleEvent.fromSolveEvent("444"), .fourByFour)
        let reader = SessionSolveSnapshotReader(viewContext: context)
        let importedInventory = try await reader.events(sessionID: session.id)
        XCTAssertEqual(importedInventory, [.threeByThree])
        XCTAssertTrue(DataEventSelectorVisibility.shows(events: importedInventory, scramble: .fourByFour, viewed: .fourByFour))
        XCTAssertFalse(DataEventSelectorVisibility.shows(events: importedInventory, scramble: .threeByThree, viewed: .threeByThree))
        XCTAssertTrue(DataEventSelectorVisibility.shows(events: importedInventory, scramble: .threeByThree, viewed: .fourByFour))
        let empty = try await reader.load(sessionID: session.id, event: .fourByFour)
        let emptyScope = EventScopedSolveStatistics(samples: empty, event: .fourByFour)
        XCTAssertTrue(emptyScope.history.isEmpty)
        XCTAssertEqual(DataTabComputation.buildSessionStatisticsSnapshot(from: emptyScope.timed), .empty)
        XCTAssertTrue(SessionSolveTrend(solves: emptyScope.timed).points.isEmpty)

        let first = Solve(time: 40, date: Date(timeIntervalSince1970: 1), event: "4X4", session: session)
        let second = Solve(time: 50, date: Date(timeIntervalSince1970: 2), event: "4x4", session: session)
        let fast = Solve(time: 4, event: "4X4 FAST", session: session)
        try context.save()
        let mixedInventory = try await reader.events(sessionID: session.id)
        XCTAssertEqual(mixedInventory, [.threeByThree, .fourByFour, .fourByFourFast])
        XCTAssertTrue(DataEventSelectorVisibility.shows(events: mixedInventory, scramble: .threeByThree, viewed: .threeByThree))
        let mixed = try await reader.load(sessionID: session.id, event: .fourByFour)
        let four = EventScopedSolveStatistics(samples: mixed, event: .fourByFour)
        XCTAssertEqual(Set(four.history.map(\.id)), Set([first.id, second.id]))
        XCTAssertEqual(DataTabComputation.buildSessionStatisticsSnapshot(from: four.timed).mean, 45)
        XCTAssertEqual(try DataSessionDerivedIndex(four.history).personalBests, [first.id])
        second.time = 20
        context.delete(first)
        try context.save()
        let updated = try await reader.load(sessionID: session.id, event: .fourByFour)
        XCTAssertEqual(updated.map(\.id), [second.id])
        XCTAssertEqual(DataTabComputation.buildSessionStatisticsSnapshot(from: updated).mean, 20)
        let unchanged = try await reader.load(sessionID: session.id, event: .threeByThree)
        XCTAssertEqual(DataTabComputation.buildSessionStatisticsSnapshot(from: unchanged).mean, 41.4)

        let destination = Session(name: "Destination", context: context)
        second.session = destination
        fast.event = "4X4"
        fast.session = destination
        try context.save()
        let sourceInventory = try await reader.events(sessionID: session.id)
        let destinationInventory = try await reader.events(sessionID: destination.id)
        XCTAssertEqual(sourceInventory, [.threeByThree])
        XCTAssertEqual(destinationInventory, [.fourByFour])
        context.delete(second)
        context.delete(fast)
        try context.save()
        let emptyInventory = try await reader.events(sessionID: destination.id)
        XCTAssertTrue(emptyInventory.isEmpty)
        XCTAssertFalse(DataEventSelectorVisibility.shows(events: emptyInventory, scramble: .threeByThree, viewed: .fourByFour))
    }

    func testTwoThreeAndTenPlayerRoundsScopeResultsAndScoreOnce() throws {
        for size in [2, 3, 10] {
            let host = UUID()
            var state = NearbyBattleRoundState(host: host, name: "Host")
            let players = [host] + (1..<size).map { _ in UUID() }
            for guest in players.dropFirst() { XCTAssertTrue(state.join(id: guest, name: "Guest")) }
            XCTAssertEqual(state.connectedCount, size)
            if size == 10 { XCTAssertFalse(state.join(id: UUID(), name: "Overflow")) }
            XCTAssertFalse(state.begin(id: "EMPTY", event: "3x3", scramble: " "))
            XCTAssertTrue(state.begin(id: "a", event: "3x3", scramble: "R U"))
            XCTAssertEqual(state.round?.scramble, "R U")
            XCTAssertFalse(state.apply(.start, player: UUID(), round: "a"))
            for id in players {
                XCTAssertTrue(state.apply(.start, player: id, round: "a"))
            }
            XCTAssertFalse(state.lock())
            for (index, id) in players.enumerated() {
                XCTAssertTrue(state.apply(.finish, player: id, round: "a", seconds: 7.76 + Double(index)))
                XCTAssertFalse(state.apply(.finish, player: id, round: "a", seconds: 0.1))
            }
            XCTAssertTrue(state.lock())
            XCTAssertFalse(state.lock())
            XCTAssertEqual(state.players.first(where: { $0.id == host })?.wins, 1)
            XCTAssertTrue(state.begin(id: "b", event: "3x3", scramble: "U2"))
            XCTAssertFalse(state.apply(.start, player: host, round: "a"))
        }
    }

    func testPlayerJoiningLateAndReconnectCannotWriteToOldRound() {
        let host = UUID(), guest = UUID(), late = UUID()
        var state = NearbyBattleRoundState(host: host, name: "Host")
        XCTAssertTrue(state.join(id: guest, name: "Guest"))
        XCTAssertTrue(state.begin(id: "first", event: "3x3", scramble: "R"))
        XCTAssertTrue(state.apply(.start, player: guest, round: "first"))
        XCTAssertTrue(state.join(id: late, name: "Late"))
        XCTAssertFalse(state.apply(.start, player: late, round: "first"))
        XCTAssertTrue(state.leave(guest))
        XCTAssertTrue(state.join(id: guest, name: "Guest"))
        XCTAssertFalse(state.apply(.finish, player: guest, round: "first", seconds: 12))
        XCTAssertTrue(state.lock())
        XCTAssertTrue(state.begin(id: "second", event: "3x3", scramble: "U"))
        XCTAssertTrue(state.apply(.start, player: guest, round: "second"))
        XCTAssertTrue(state.apply(.start, player: late, round: "second"))
    }
}
#endif
