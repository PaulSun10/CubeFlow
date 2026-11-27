#if os(iOS) && DEBUG
import CoreData
import SwiftUI
import UIKit
import XCTest
@testable import CubeFlow

@MainActor final class PostRustScramblePipelineBenchmarks: XCTestCase {
    func testMountedCardsAcrossRepresentativeEvents() async throws {
        let persistence = PersistenceController(inMemory: true)
        let context = persistence.container.viewContext
        let session = Session(name: "Pipeline matrix", context: context)
        try context.save()
        let defaults = UserDefaults.standard
        let settings: [String: Any] = [
            "selectedSessionID": session.id.uuidString, "enteringTimesWith": "timer",
            "timerArrangement": "cards", "timerMinimalMode": false, "appLanguage": "en",
            "wcaInspectionEnabled": false, "showNextScrambleButton": true
        ]
        let saved = settings.map { ($0.key, defaults.object(forKey: $0.key)) }
        settings.forEach { defaults.set($0.value, forKey: $0.key) }
        defer { saved.forEach { defaults.set($0.1, forKey: $0.0) } }

        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let probe = SmartCubeTimerGuidanceProbe()
        let window = UIWindow(windowScene: scene)
        window.frame = CGRect(x: 0, y: 0, width: 393, height: 852)
        window.rootViewController = UIHostingController(rootView: TimerTabView()
            .environment(\.managedObjectContext, context).environment(\.smartCubeTimerGuidanceProbe, probe))
        window.windowLevel = .alert + 1
        window.makeKeyAndVisible()
        defer { window.isHidden = true; window.rootViewController = nil; probe.reset() }

        func wait(for event: PuzzleEvent, excluding previous: String?) async throws -> String {
            let deadline = ProcessInfo.processInfo.systemUptime + 15
            repeat {
                if let state = probe.snapshot?(),
                   state.sessionID == session.id, state.event == event,
                   !state.scramble.isEmpty, state.scramble != "…", state.scramble != previous {
                    if let key = event.scrambleDiagramPuzzleKey {
                        if state.diagram?.scramble == state.scramble, state.diagram?.puzzleKey == key {
                            return state.scramble
                        }
                    } else if state.diagram == nil {
                        let unavailable = appLocalizedString("timer.scramble_unavailable", languageCode: "en")
                        if !state.scramble.hasPrefix(unavailable) { return state.scramble }
                    }
                }
                try await Task.sleep(nanoseconds: 2_000_000)
            } while ProcessInfo.processInfo.systemUptime < deadline
            XCTFail("Cards did not publish matching text and diagram for \(event.rawValue)")
            throw NSError(domain: "PostRustCardsDeadline", code: 1)
        }

        let events: [PuzzleEvent] = [.threeByThree, .twoByTwo, .fourByFour, .fiveByFive, .sevenBySeven,
            .square1, .clock, .fto, .threeByThreeFM, .threeByThreeBLD, .threeByThreeMBLD, .fourByFourFast]
        var previous: String?
        for (index, event) in events.enumerated() {
            let requested = ProcessInfo.processInfo.systemUptime
            if index > 0 { probe.selectEvent?(event) }
            let published = try await wait(for: event, excluding: previous)
            let first = (ProcessInfo.processInfo.systemUptime - requested) * 1_000
            var next: [Double] = []
            var readyHits = 0
            var displayed = published
            if let key = event.scrambleDiagramPuzzleKey, NativeScrambleDiagramRenderer.supports(key) {
                guard case .vector? = probe.snapshot?().diagram?.content else {
                    return XCTFail("\(event.rawValue) silently fell back to WebKit")
                }
            }
            for _ in 0..<3 {
                if probe.snapshot?().prefetchIsReady == true { readyHits += 1 }
                let start = ProcessInfo.processInfo.systemUptime
                probe.next?()
                displayed = try await wait(for: event, excluding: displayed)
                next.append((ProcessInfo.processInfo.systemUptime - start) * 1_000)
            }
            previous = displayed
            print("[PipelineMatrix] event=\(event.rawValue) matched_publication_ms=\(first) next_ms=\(next) ready_hits=\(readyHits)")
        }
    }
}
#endif
