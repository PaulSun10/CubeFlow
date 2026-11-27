#if os(iOS)
import CoreData
import Foundation
import XCTest
@testable import CubeFlow

final class RustScrambleIntegrationTests: XCTestCase {
    func testTimerProducesAndOwnsEveryEventIncludingMultiBlindMembers() async throws {
        let results = await Task.detached {
            PuzzleEvent.allCases.map { event in
                let context = TimerScrambleGenerationContext(sessionID: UUID(), event: event,
                    multiBlindCount: 3, unavailableMessage: "Unavailable")
                return (context, TimerScrambleGenerator.generateSynchronously(for: context))
            }
        }.value
        XCTAssertEqual(results.count, PuzzleEvent.allCases.count)
        for (context, payload) in results {
            let event = context.event
            XCTAssertEqual(payload.context, context)
            XCTAssertEqual(payload.scrambles.count, event == .threeByThreeMBLD ? 3 : 1, event.rawValue)
            for text in payload.scrambles {
                XCTAssertFalse(text.isEmpty || text.contains("Unavailable"), event.rawValue)
            }
            switch event {
            case .square1:
                var state = SquareOneState()
                XCTAssertTrue(state.apply(payload.primaryScramble))
                XCTAssertNotEqual(state, SquareOneState())
            case .fto:
                XCTAssertNotEqual(FTOScrambler.facelets(after: payload.primaryScramble), FTOScrambler.facelets(after: ""))
                XCTAssertNotNil(FTOScrambler.facelets(after: payload.primaryScramble))
            case .fourByFourFast:
                let groups = ["RL", "UD", "FB"]
                let tokens = payload.primaryScramble.split(whereSeparator: \.isWhitespace)
                let axes = tokens.compactMap { token in groups.firstIndex(where: { $0.contains(token.first!) }) }
                XCTAssertEqual(tokens.count, 40)
                XCTAssertEqual(axes.count, tokens.count)
                XCTAssertTrue(zip(axes, axes.dropFirst()).allSatisfy { $0.0 != $0.1 })
            default:
                break
            }
        }
    }

    @MainActor func testHistoricalClockPinsStillAffectRenderedDiagram() async throws {
        let modern = "UR1+ DR2- DL3+ UL4- U5+ R6+ D1+ L2- ALL3+ y2 U4+ R5- D6+ L1- ALL2+"
        let historical = modern + " UR DL"
        let plain = try await ScrambleExportRenderer.diagramForDisplay(puzzleKey: "clk", scramble: modern, colorScheme: "default")
        let withPins = try await ScrambleExportRenderer.diagramForDisplay(puzzleKey: "clk", scramble: historical, colorScheme: "default")
        let plainBytes = try XCTUnwrap(plain.pngData())
        let pinBytes = try XCTUnwrap(withPins.pngData())
        XCTAssertNotEqual(plainBytes, pinBytes, "Legacy pin positions must survive diagram replay")
        XCTAssertEqual(plain.size, withPins.size)

        let storage = PersistenceController(inMemory: true)
        let context = storage.container.viewContext
        let session = Session(name: "Clock history", context: context)
        session.selectedEventRawValue = PuzzleEvent.clock.rawValue
        let solve = Solve(time: 5.80, scramble: historical, event: PuzzleEvent.clock.rawValue,
                          session: session, context: context)
        let exported = try DataTransferManager.prepareExport(format: .cubeFlow, sessions: [session], solves: [solve])
        let imported = try DataTransferManager.prepareImport(exported.document.data,
            existingSessions: [DataTransferExistingSessionReference]())
        guard case .cubeFlow(let backup) = imported.plan else { return XCTFail("Expected native backup") }
        XCTAssertEqual(backup.payload.solves.first?.scramble, historical)
    }
}
#endif
