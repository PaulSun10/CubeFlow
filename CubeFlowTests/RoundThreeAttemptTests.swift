#if os(iOS)
import CoreData
import XCTest
@testable import CubeFlow

@MainActor final class RoundThreeAttemptTests: XCTestCase {
    func testFMCReplayCountsWideMovesAndDoesNotCountRotations() {
        let result = FewestMovesValidation.evaluate(scramble: "2Rw", solution: ["L'", "x'", "z2"])
        XCTAssertEqual(result, .fewestMoves(solution: ["L'", "x'", "z2"], moves: 1, valid: true))
        XCTAssertEqual(FewestMovesValidation.evaluate(scramble: "R U", solution: ["R'", "U'"]),
                       .fewestMoves(solution: ["R'", "U'"], moves: 2, valid: false))
    }

    func testFMCRejectsUnsupportedWCA3x3Notation() {
        for token in ["r", "R2'", "3Rw", "1Rw", "M", "[x]", "X", "R'2", "Uw3"] {
            XCTAssertNil(FewestMovesValidation.Move(token), token)
        }
        for token in ["R", "L2", "Fw'", "2Bw2", "y", "z'"] {
            XCTAssertNotNil(FewestMovesValidation.Move(token), token)
        }
    }

    func testFMCExecutionLimitIncludesRotations() {
        let eighty = ["R'"] + Array(repeating: "x", count: 79)
        XCTAssertEqual(FewestMovesValidation.evaluate(scramble: "R", solution: eighty),
                       .fewestMoves(solution: eighty, moves: 1, valid: true))
        let eightyOne = eighty + ["x"]
        XCTAssertEqual(FewestMovesValidation.evaluate(scramble: "R", solution: eightyOne),
                       .fewestMoves(solution: eightyOne, moves: 1, valid: false))
    }

    func testContinuousClockClampsAtDeadlineAndOptionalSplitDoesNotRestartIt() {
        XCTAssertEqual([2, 3, 4, 5, 6, 12, 100].map(EventAttemptClock.multiBlindLimit), [1200, 1800, 2400, 3000, 3600, 3600, 3600])
        let clock = EventAttemptClock(start: 25, limit: 1200, date: .now)
        let split = clock.elapsed(at: 40)
        XCTAssertEqual(split, 15)
        XCTAssertEqual(clock.elapsed(at: 52) - split, 12)
        XCTAssertFalse(clock.expired(at: 1224.99))
        XCTAssertTrue(clock.expired(at: 1225))
        XCTAssertEqual(clock.elapsed(at: 2000), 1200)
    }

    func testMultiBlindValidityAndRankingUsePointsTimeAndUnsolved() {
        func attempt(_ attempted: Int, _ solved: Int, time: Double = 1200, penalties: Int = 0) -> EventAttempt {
            EventAttempt(id: UUID(), scrambles: Array(repeating: "R U", count: attempted),
                         startedAt: .now, elapsed: time, reachedLimit: true,
                         outcome: .multiBlind(solved: solved, memo: nil), timePenalties: penalties)
        }
        XCTAssertTrue(attempt(2, 1).isDNF)
        XCTAssertTrue(attempt(5, 2).isDNF)
        XCTAssertFalse(attempt(4, 2).isDNF)
        XCTAssertEqual(attempt(4, 2).points, 0)
        XCTAssertEqual(attempt(60, 56).points, 52)
        XCTAssertTrue(attempt(5, 4, time: 99).ranksAhead(of: attempt(5, 4, time: 100)))
        XCTAssertTrue(attempt(3, 3).ranksAhead(of: attempt(5, 4)))
        XCTAssertTrue(attempt(3, 3).ranksAhead(of: attempt(4, 2)))
        XCTAssertTrue(attempt(3, 3, time: 1200.9).ranksAhead(of: attempt(5, 4, time: 1200.1)))
        XCTAssertFalse(attempt(3, 3, time: 1199, penalties: 1).ranksAhead(of: attempt(3, 3, time: 1200)))
        XCTAssertEqual(attempt(6, 6, time: 3600, penalties: 2).officialMultiBlindTime, 3604)
    }

    func testTypedResultsRemainSeparateFromLegacyAcrossStoreReopen() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let model = PersistenceController(inMemory: true).container.managedObjectModel
        let url = directory.appendingPathComponent("attempts.sqlite")
        func open() throws -> NSManagedObjectContext {
            let context = NSManagedObjectContext(concurrencyType: .mainQueueConcurrencyType)
            let coordinator = NSPersistentStoreCoordinator(managedObjectModel: model)
            _ = try coordinator.addPersistentStore(type: .sqlite, at: url)
            context.persistentStoreCoordinator = coordinator
            return context
        }

        let fmc = EventAttempt(id: UUID(), scrambles: ["R"], startedAt: .now, elapsed: 16, reachedLimit: false,
                               outcome: .fewestMoves(solution: ["R'"], moves: 1, valid: true))
        let mbld = EventAttempt(id: UUID(), scrambles: ["R", "U", "B", "D"], startedAt: .now, elapsed: 120,
                                reachedLimit: false, outcome: .multiBlind(solved: 2, memo: 35), timePenalties: 1)
        var legacyID: UUID?
        do {
            let context = try open()
            let session = Session(name: "Test", context: context)
            let legacy = Solve(time: 28, scramble: "R", event: PuzzleEvent.threeByThreeFM.rawValue,
                               session: session, context: context)
            try context.save()
            legacyID = legacy.id
            XCTAssertNil(try context.fetchSolve(with: fmc.id))
            let first = try Solve.saveEventAttempt(fmc, event: PuzzleEvent.threeByThreeFM.rawValue,
                                                   session: session, context: context)
            let retry = try Solve.saveEventAttempt(fmc, event: PuzzleEvent.threeByThreeFM.rawValue,
                                                   session: session, context: context)
            XCTAssertEqual(first.objectID, retry.objectID)
            _ = try Solve.saveEventAttempt(mbld, event: PuzzleEvent.threeByThreeMBLD.rawValue, session: session, context: context)
        }
        let reopened = try open()
        XCTAssertEqual(try reopened.fetchSolvesSortedByDateDescending().count, 3)
        let restored = try XCTUnwrap(reopened.fetchSolve(with: fmc.id))
        XCTAssertEqual(restored.eventAttempt, fmc)
        XCTAssertEqual(try reopened.fetchSolve(with: mbld.id)?.eventAttempt, mbld)
        XCTAssertNil(SolveMetrics.adjustedTime(for: restored))
        let legacy = try XCTUnwrap(reopened.fetchSolve(with: try XCTUnwrap(legacyID)))
        XCTAssertNil(legacy.eventAttempt)
        XCTAssertEqual(SolveMetrics.adjustedTime(for: legacy), 28)
    }

    func testNearbyPrefetchCoalescesAndConsumesOnlyTheExactRound() throws {
        var slot = NearbyRoundPreparation()
        let key = NearbyRoundPreparation.Key(connection: UUID(), priorRound: "first", event: .threeByThree)
        XCTAssertNil(NearbyRoundPreparation.Key.forHost(false, connection: key.connection, priorRound: "first", event: .threeByThree))
        XCTAssertNil(NearbyRoundPreparation.Key.forHost(true, connection: nil, priorRound: "first", event: .threeByThree))
        let changedEvent = NearbyRoundPreparation.Key(connection: key.connection, priorRound: "first", event: .twoByTwo)
        let reconnected = NearbyRoundPreparation.Key(connection: UUID(), priorRound: "first", event: .twoByTwo)
        let first = try XCTUnwrap(slot.begin(key: key))
        XCTAssertNil(slot.begin(key: key))
        XCTAssertNil(slot.consume(key: key))
        let changed = try XCTUnwrap(slot.begin(key: changedEvent))
        XCTAssertFalse(slot.finish(first, scramble: "old"))
        XCTAssertTrue(slot.finish(changed, scramble: "reserved"))
        XCTAssertNil(slot.consume(key: reconnected))
        XCTAssertEqual(slot.consume(key: changedEvent), "reserved")
        XCTAssertNil(slot.consume(key: changedEvent))
        let next = try XCTUnwrap(slot.begin(key: reconnected))
        slot = NearbyRoundPreparation()
        XCTAssertFalse(slot.finish(next, scramble: "disconnected"))
    }
}
#endif
