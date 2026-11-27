#if DEBUG
import XCTest
import SwiftUI
import SceneKit
import Combine
import simd
@testable import CubeFlow

@MainActor final class SmartCubeAnimationRegressionTests: XCTestCase {
    func testReplayTiltUsesCameraRightAtAllFourYawQuadrantsAndReleaseKeepsYaw() throws {
        let state = try XCTUnwrap(FewestMovesValidation.replay(scramble: "R U", solution: [])?.first)
        let coordinator = SmartCube3DView.Coordinator()
        let view = coordinator.makeView(owner: "camera-relative-drag")
        defer { coordinator.stop(); view.scene = nil }
        coordinator.update(facelets: state, stateRevision: 0, fixedView: .uf, size: 3,
            events: nil, attemptID: nil, trusted: true, tps: 5, temporaryVerticalPeek: true,
            appearance: .classic, plastic: .black, reflections: false, customColor: .purple)
        let cameraRight = coordinator.debugViewingCameraTransform.columns.0
        let axis = simd_normalize(SIMD3(cameraRight.x, cameraRight.y, cameraRight.z))
        let cameraUp = coordinator.debugViewingCameraTransform.columns.1
        let horizontalStep = CGFloat.pi / (2 * 0.008)
        for quadrant in 0..<4 {
            let baseline = coordinator.debugApplyReplayDrag(.init(x: quadrant == 0 ? 0 : horizontalStep, y: 0))
            let pitched = coordinator.debugApplyReplayDrag(.init(x: 0, y: 48))
            let delta = pitched * simd_inverse(baseline)
            let expected = simd_quatf(angle: 48 * 0.008, axis: axis)
                .act(SIMD3(cameraUp.x, cameraUp.y, cameraUp.z))
            let actual = delta * SIMD4(cameraUp.x, cameraUp.y, cameraUp.z, 0)
            XCTAssertLessThan(simd_distance(SIMD3(actual.x, actual.y, actual.z), expected), 0.0001,
                              "Incorrect view-relative pitch at yaw quadrant \(quadrant)")
            let settled = coordinator.debugFinishReplayDrag()
            XCTAssertLessThan(simd_distance(settled.columns.2, baseline.columns.2), 0.0001)
            XCTAssertEqual(coordinator.debugPresentation.canonical, state)
        }
    }

    func testFMCAndOrdinaryReplayApplyTheSameVerticalSceneTransform() throws {
        let frames = try XCTUnwrap(FewestMovesValidation.replay(scramble: "R U", solution: ["F"]))
        let ordinary = SmartCube3DView.Coordinator()
        let fmc = SmartCube3DView.Coordinator()
        let ordinaryView = ordinary.makeView(owner: "replay")
        let fmcView = fmc.makeView(owner: "fmc-replay")
        defer { ordinary.stop(); fmc.stop(); ordinaryView.scene = nil; fmcView.scene = nil }
        for (coordinator, request) in [(ordinary, nil), (fmc, FMCReplayRenderRequest(transition: nil))] {
            coordinator.update(facelets: frames[0], stateRevision: 0, fixedView: .urf, size: 3,
                events: nil, attemptID: nil, trusted: true, tps: 5, temporaryVerticalPeek: true,
                appearance: .classic, plastic: .black, reflections: false, customColor: .purple,
                fmcReplay: request)
        }

        let axis = SIMD4<Float>(0, 1, 0, 0)
        let neutral = ordinary.debugApplyReplayDrag(.zero) * axis
        for dy in [CGFloat(48), -96] {
            let translation = CGPoint(x: 0, y: dy)
            let reference = ordinary.debugApplyReplayDrag(translation) * axis
            let candidate = fmc.debugApplyReplayDrag(translation) * axis
            XCTAssertGreaterThan(abs(reference.z - neutral.z), 0.2)
            XCTAssertEqual(reference.x, candidate.x, accuracy: 0.0001)
            XCTAssertEqual(reference.y, candidate.y, accuracy: 0.0001)
            XCTAssertEqual(reference.z, candidate.z, accuracy: 0.0001)
        }
    }

    func testFMCReplayAnimatesRecordedFaceWideAndRotationTurnsAndReplacesRapidSeek() throws {
        let owner = SmartCube3DView.Coordinator()
        let view = owner.makeView(owner: "fmc-animation")
        defer { owner.stop(); view.scene = nil }
        let tokens = ["F", "Uw'", "x2"]
        let frames = try XCTUnwrap(FewestMovesValidation.replay(scramble: "R U", solution: tokens))
        func update(step: Int, from: Int?) {
            let move = from.flatMap { FMCReplayTransition.make(frames: frames, tokens: tokens, from: $0, to: step) }
            owner.update(facelets: frames[step], stateRevision: step, fixedView: .urf, size: 3,
                         events: nil, attemptID: nil, trusted: true, tps: 5,
                         appearance: .classic, plastic: .black, reflections: false, customColor: .purple,
                         fmcReplay: .init(transition: move))
        }
        update(step: 0, from: nil)
        for step in 1...3 {
            update(step: step, from: step - 1)
            let turn = try XCTUnwrap(owner.debugPresentation.current)
            XCTAssertEqual(turn.move.layerCount, step)
            XCTAssertEqual(owner.debugPresentation.settled, frames[step - 1])
            owner.debugRender(at: turn.startedAt + turn.duration / 2)
            XCTAssertGreaterThan(abs(try XCTUnwrap(owner.debugPivotAngle)), 0.1)
            XCTAssertEqual(owner.debugPresentation.canonical, frames[step])
            owner.debugRender(at: turn.startedAt + turn.duration + 0.01)
            XCTAssertEqual(owner.debugPresentation.settled, frames[step])
        }
        // Rapid jump back then forward replaces the pending animation and uses
        // the correct inverse/forward terminal move for each selected step.
        update(step: 0, from: 3)
        XCTAssertEqual(owner.debugPresentation.current?.move.turn.notation, "F'")
        update(step: 2, from: 0)
        let latest = try XCTUnwrap(owner.debugPresentation.current)
        XCTAssertEqual(latest.move.layerCount, 2)
        XCTAssertEqual(owner.debugPresentation.settled, frames[1])
        owner.debugRender(at: latest.startedAt + latest.duration + 0.01)
        XCTAssertEqual(owner.debugPresentation.settled, frames[2])
        update(step: 0, from: nil)
        XCTAssertNil(owner.debugPresentation.current, "Reduce Motion supplies a snapshot with no turn")
        XCTAssertEqual(owner.debugPresentation.settled, frames[0])
    }

    func testCaptureDistinguishesContinuousMovesFromHiddenAndEventlessResyncs() async throws {
        let diagnostics = SmartCubeDiagnostics.shared
        diagnostics.setEnabled(true); diagnostics.clearGuidance()
        defer { diagnostics.setEnabled(false); diagnostics.clearGuidance() }
        let owner = SmartCube3DView.Coordinator(), feed = SmartCubeCanonicalFeed()
        let view = owner.makeView(owner: "animation-capture"), attempt = UUID()
        defer { owner.stop(); view.scene = nil }
        func update(_ state: String, sequence: UInt64) {
            owner.update(facelets: state, stateRevision: 1, fixedView: .urf, size: 3,
                events: feed.events, attemptID: attempt, trusted: true, tps: 10, appearance: .classic,
                plastic: .black, reflections: false, customColor: .purple, canonicalSequence: sequence)
        }
        var state = CubeSurface.solved(size: 3)
        update(state, sequence: 0)
        for move in ["R", "U", "F2"] {
            state = try XCTUnwrap(CubeLayerTurn(move)?.applying(to: state, size: 3))
            feed.send(move: .init(move: move, serial: nil, face: nil, direction: nil,
                localTimestamp: .now, cubeTimestampMilliseconds: nil), facelets: state)
        }
        while let animation = owner.debugPresentation.current {
            owner.debugRender(at: animation.startedAt + animation.duration + 0.001)
        }
        XCTAssertEqual(owner.debugPresentation.settled, state)
        owner.setRenderingEnabled(false)
        state = try XCTUnwrap(CubeLayerTurn("B")?.applying(to: state, size: 3))
        feed.send(move: .init(move: "B", serial: nil, face: nil, direction: nil,
            localTimestamp: .now, cubeTimestampMilliseconds: nil), facelets: state)
        update(CubeSurface.solved(size: 3), sequence: feed.sequence + 1)
        for _ in 0..<50 where owner.debugPresentation.settled != CubeSurface.solved(size: 3) {
            try await Task.sleep(nanoseconds: 1_000_000)
        }
        for _ in 0..<4096 { diagnostics.mark("ble.rx") }
        let export = diagnostics.guidanceExport()
        for stage in ["binding-resync", "move-enqueued", "render-transition", "move-resync", "eventless-snapshot-resync"] {
            XCTAssertTrue(export.contains("animation." + stage), stage)
        }
        XCTAssertTrue(export.contains("enabled=false"))
        XCTAssertTrue(export.contains("pending=2"))
        XCTAssertFalse(export.contains(state))
        XCTAssertFalse(export.contains(attempt.uuidString))
        XCTAssertLessThanOrEqual(export.split(separator: "\n").count, 2048)
    }

    func testEventlessAuthoritativeSnapshotReconcilesAfterDeliveryTurnAndCannotCrossRebinding() async throws {
        let owner = SmartCube3DView.Coordinator(), feed = SmartCubeCanonicalFeed()
        let view = owner.makeView(owner: "snapshot-fallback"), attempt = UUID()
        defer { owner.stop(); view.scene = nil }
        let solved = CubeSurface.solved(size: 3)
        func update(_ state: String, sequence: UInt64, attempt: UUID) {
            owner.update(facelets: state, stateRevision: 1, fixedView: .urf, size: 3,
                events: feed.events, attemptID: attempt, trusted: true, tps: 4, appearance: .classic,
                plastic: .black, reflections: false, customColor: .purple, canonicalSequence: sequence)
        }
        update(solved, sequence: 0, attempt: attempt)
        let correction = try XCTUnwrap(CubeLayerTurn("F2")?.applying(to: solved, size: 3))
        update(correction, sequence: 1, attempt: attempt)
        for _ in 0..<50 where owner.debugPresentation.canonical != correction { try await Task.sleep(nanoseconds: 1_000_000) }
        XCTAssertEqual(owner.debugPresentation.settled, correction)
        XCTAssertNil(owner.debugPresentation.current, "A genuine eventless correction still snaps, not an invented turn")
        update(solved, sequence: 2, attempt: attempt)
        update(correction, sequence: 0, attempt: UUID())
        try await Task.sleep(nanoseconds: 10_000_000)
        XCTAssertEqual(owner.debugPresentation.settled, correction, "The old pending snapshot must not cross binding ownership")
    }
    func testNewSwiftUISnapshotCannotPreemptItsCanonicalMoveDelivery() throws {
        let owner = SmartCube3DView.Coordinator(), feed = SmartCubeCanonicalFeed(), attempt = UUID()
        let view = owner.makeView(owner: "snapshot-before-event")
        defer { owner.stop(); view.scene = nil }
        func update(_ state: String, sequence: UInt64) {
            owner.update(facelets: state, stateRevision: 1, fixedView: .urf, size: 3,
                events: feed.events, attemptID: attempt, trusted: true, tps: 4, appearance: .classic,
                plastic: .black, reflections: false, customColor: .purple, canonicalSequence: sequence)
        }
        // Timer's model subscriber can publish SwiftUI state synchronously
        // before the renderer's later subscriber receives the same event.
        let model = feed.events.sink { event in
            if case .move(let move) = event { update(move.facelets, sequence: move.sequence) }
        }
        defer { model.cancel() }
        var state = CubeSurface.solved(size: 3)
        update(state, sequence: 0)
        for move in ["U", "U", "U2", "R", "F'"] {
            state = try XCTUnwrap(CubeLayerTurn(move)?.applying(to: state, size: 3))
            feed.send(move: .init(move: move, serial: nil, face: nil, direction: nil,
                localTimestamp: .now, cubeTimestampMilliseconds: nil), facelets: state)
            let animation = try XCTUnwrap(owner.debugPresentation.current,
                "A current/future body snapshot must not consume the event sequence before its executable move")
            owner.debugRender(at: animation.startedAt + animation.duration / 2)
            XCTAssertGreaterThan(abs(owner.debugPivotAngle ?? 0), 0.1)
            owner.debugRender(at: animation.startedAt + animation.duration + 0.001)
        }
        XCTAssertEqual(owner.debugPresentation.settled, state)
    }
    func testMountedRenderersSuspendIndependentlyAndResumeAtAuthoritativeState() async throws {
        let timer = SmartCube3DView.Coordinator(), card = SmartCube3DView.Coordinator()
        let feed = SmartCubeCanonicalFeed(), attempt = UUID()
        let timerView = timer.makeView(owner: "timer-lifecycle"), cardView = card.makeView(owner: "management-lifecycle")
        defer { timer.stop(); card.stop() }
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        window.frame = CGRect(x: 0, y: 0, width: 393, height: 852)
        window.rootViewController = UIViewController()
        let root = try XCTUnwrap(window.rootViewController?.view)
        timerView.frame = CGRect(x: 0, y: 0, width: 190, height: 190)
        cardView.frame = CGRect(x: 0, y: 200, width: 190, height: 190)
        XCTAssertFalse(timer.debugClockIsActive); XCTAssertFalse(card.debugClockIsActive)
        var state = CubeSurface.solved(size: 3)
        func update(_ coordinator: SmartCube3DView.Coordinator) {
            coordinator.update(facelets: state, stateRevision: Int(feed.sequence), fixedView: .urf, size: 3,
                events: feed.events, attemptID: attempt, trusted: true, tps: 10, appearance: .classic,
                plastic: .black, reflections: false, customColor: .purple, canonicalSequence: feed.sequence)
        }
        update(timer); update(card)
        root.addSubview(timerView); root.addSubview(cardView); window.makeKeyAndVisible()
        defer { window.isHidden = true; window.rootViewController = nil }
        XCTAssertTrue(timer.debugClockIsActive); XCTAssertTrue(card.debugClockIsActive)
        func turn(_ move: String) throws {
            state = try XCTUnwrap(CubeLayerTurn(move)?.applying(to: state, size: 3))
            feed.send(move: .init(move: move, serial: nil, face: nil, direction: nil,
                localTimestamp: .now, cubeTimestampMilliseconds: nil), facelets: state)
        }
        try turn("U")
        XCTAssertNotNil(timer.debugPresentation.current); XCTAssertNotNil(card.debugPresentation.current)
        // A management card covers Timer without detaching Timer's UIKit view.
        timer.setRenderingEnabled(false)
        XCTAssertFalse(timer.debugClockIsActive); XCTAssertTrue(card.debugClockIsActive)
        for move in ["R", "U", "F'", "L2", "D"] { try turn(move); update(timer); update(card) }
        XCTAssertEqual(timer.debugPresentation.canonical, state)
        XCTAssertNil(timer.debugPresentation.current)
        XCTAssertEqual(card.debugPresentation.pending.count, 5, "The visible card preserves every live turn")
        cardView.removeFromSuperview()
        XCTAssertFalse(card.debugClockIsActive)
        try turn("B")
        XCTAssertEqual(card.debugPresentation.settled, state)
        root.addSubview(cardView)
        XCTAssertTrue(card.debugClockIsActive)
        XCTAssertEqual(card.debugPresentation.settled, state)
        XCTAssertNil(card.debugPresentation.current, "An invisible backlog is not replayed on remount")
        timer.setRenderingEnabled(true)
        XCTAssertTrue(timer.debugClockIsActive)
        XCTAssertEqual(timer.debugPresentation.settled, state)
        try turn("R2")
        for coordinator in [timer, card] {
            let animation = try XCTUnwrap(coordinator.debugPresentation.current)
            coordinator.debugRender(at: animation.startedAt + animation.duration / 2)
            XCTAssertGreaterThan(abs(coordinator.debugPivotAngle ?? 0), 0.1)
            coordinator.debugRender(at: animation.startedAt + animation.duration + 0.001)
            XCTAssertEqual(coordinator.debugPresentation.settled, state)
        }
        // Tab removal stops the clock; a dismantled owner cannot restart it.
        timerView.removeFromSuperview()
        XCTAssertFalse(timer.debugClockIsActive)
        timer.stop(); root.addSubview(timerView)
        XCTAssertFalse(timer.debugClockIsActive)
    }

    func testHighFrequencyBurstDoesNotSkipAnyIntermediateLiveTurn() throws {
        let coordinator = SmartCube3DView.Coordinator(), feed = SmartCubeCanonicalFeed(), attempt = UUID()
        let view = coordinator.makeView(owner: "saturation-regression")
        defer { coordinator.stop(); view.scene = nil }
        let solved = CubeSurface.solved(size: 3)
        coordinator.update(facelets: solved, stateRevision: 1, fixedView: .urf, size: 3,
            events: feed.events, attemptID: attempt, trusted: true, tps: 10,
            appearance: .classic, plastic: .black, reflections: false, customColor: .purple,
            canonicalSequence: 0)
        var state = solved, targets: [String] = []
        for move in Array(repeating: ["R", "U", "F'", "L2", "D", "B'"], count: 4).flatMap({ $0 }) {
            state = try XCTUnwrap(CubeLayerTurn(move)?.applying(to: state, size: 3))
            targets.append(state)
            feed.send(move: .init(move: move, serial: nil, face: nil, direction: nil,
                localTimestamp: .now, cubeTimestampMilliseconds: nil), facelets: state)
        }
        XCTAssertEqual(coordinator.debugPresentation.settled, solved,
            "Enqueueing cannot silently commit unrendered turns")
        var rendered: [String] = []
        while let animation = coordinator.debugPresentation.current {
            rendered.append(animation.move.target)
            coordinator.debugRender(at: animation.startedAt + animation.duration / 2)
            XCTAssertGreaterThan(abs(coordinator.debugPivotAngle ?? 0), 0.1)
            coordinator.debugRender(at: animation.startedAt + animation.duration + 0.001)
        }
        XCTAssertEqual(rendered, targets)
        XCTAssertEqual(coordinator.debugPresentation.settled, state)
    }
    func testRapidMixedMovesAndNativeHalfTurnAllRenderBeforeQueueDrains() throws {
        for moves in [["U2"], ["R", "U", "F'", "L2", "D"]] {
            let coordinator = SmartCube3DView.Coordinator(), feed = SmartCubeCanonicalFeed(), attempt = UUID()
            let view = coordinator.makeView(owner: "rapid-animation-regression")
            defer { coordinator.stop(); view.scene = nil }
            func update(_ state: String, sequence: UInt64) {
                coordinator.update(facelets: state, stateRevision: 1, fixedView: .urf, size: 3,
                    events: feed.events, attemptID: attempt, trusted: true, tps: 10,
                    appearance: .classic, plastic: .black, reflections: false, customColor: .purple,
                    canonicalSequence: sequence)
            }
            var state = CubeSurface.solved(size: 3)
            update(state, sequence: 0)
            var targets: [String] = []
            for move in moves {
                let previous = state, sequence = feed.sequence
                state = try XCTUnwrap(CubeLayerTurn(move)?.applying(to: state, size: 3))
                targets.append(state)
                feed.send(move: .init(move: move, serial: nil, face: nil, direction: nil,
                    localTimestamp: .now, cubeTimestampMilliseconds: nil), facelets: state)
                update(previous, sequence: sequence)
                XCTAssertEqual(coordinator.debugPresentation.canonical, state)
            }
            update(state, sequence: feed.sequence)
            var rendered: [String] = []
            while let animation = coordinator.debugPresentation.current {
                rendered.append(animation.move.target)
                coordinator.debugRender(at: animation.startedAt + animation.duration / 2)
                XCTAssertGreaterThan(abs(coordinator.debugPivotAngle ?? 0), 0.1)
                coordinator.debugRender(at: animation.startedAt + animation.duration + 0.001)
            }
            XCTAssertEqual(rendered, targets, "Ordinary rapid live moves must not be snapped away by lagging snapshots")
            XCTAssertEqual(coordinator.debugPresentation.settled, state)
            XCTAssertTrue(coordinator.debugPresentation.pending.isEmpty)
        }
    }

    func testAuthoritativeBoundaryAndRebindingStillDiscardObsoleteAnimations() throws {
        let coordinator = SmartCube3DView.Coordinator(), feed = SmartCubeCanonicalFeed(), attempt = UUID()
        let view = coordinator.makeView(owner: "boundary-animation-regression")
        defer { coordinator.stop(); view.scene = nil }
        let solved = CubeSurface.solved(size: 3)
        func update(_ state: String, sequence: UInt64, owner: UUID) {
            coordinator.update(facelets: state, stateRevision: 1, fixedView: .urf, size: 3,
                events: feed.events, attemptID: owner, trusted: true, tps: 10,
                appearance: .classic, plastic: .black, reflections: false, customColor: .purple,
                canonicalSequence: sequence)
        }
        update(solved, sequence: 0, owner: attempt)
        let turned = try XCTUnwrap(CubeLayerTurn("U")?.applying(to: solved, size: 3))
        feed.send(move: .init(move: "U", serial: nil, face: nil, direction: nil, localTimestamp: .now,
                             cubeTimestampMilliseconds: nil), facelets: turned)
        XCTAssertNotNil(coordinator.debugPresentation.current)
        feed.breakContinuity(.resync, facelets: solved)
        update(turned, sequence: 1, owner: attempt)
        XCTAssertEqual(coordinator.debugPresentation.canonical, solved)
        XCTAssertNil(coordinator.debugPresentation.current)
        update(turned, sequence: 0, owner: UUID())
        XCTAssertEqual(coordinator.debugPresentation.settled, turned, "A genuine new owner still establishes its authoritative starting snapshot")
    }
    func testTwoPhysicalUEventsSurviveLaggingSwiftUIStateUpdate() throws {
        let coordinator = SmartCube3DView.Coordinator(), feed = SmartCubeCanonicalFeed(), attempt = UUID()
        let view = coordinator.makeView(owner: "animation-regression")
        defer { coordinator.stop(); view.scene = nil }
        func update(_ state: String, sequence: UInt64) {
            coordinator.update(facelets: state, stateRevision: 0, fixedView: .urf, size: 3,
                events: feed.events, attemptID: attempt, trusted: true, tps: 10,
                appearance: .classic, plastic: .black, reflections: false, customColor: .purple,
                canonicalSequence: sequence)
        }
        let s0 = CubeSurface.solved(size: 3)
        update(s0, sequence: 0)
        let s1 = try XCTUnwrap(CubeLayerTurn("U")?.applying(to: s0, size: 3))
        feed.send(move: .init(move: "U", serial: 1, face: nil, direction: nil, localTimestamp: .now,
                             cubeTimestampMilliseconds: nil), facelets: s1)
        update(s1, sequence: 1)
        let first = try XCTUnwrap(coordinator.debugPresentation.current)
        let s2 = try XCTUnwrap(CubeLayerTurn("U")?.applying(to: s1, size: 3))
        feed.send(move: .init(move: "U", serial: 2, face: nil, direction: nil, localTimestamp: .now,
                             cubeTimestampMilliseconds: nil), facelets: s2)
        update(s1, sequence: 1) // A body snapshot captured before the second event.
        XCTAssertEqual(coordinator.debugPresentation.canonical, s2)
        XCTAssertEqual(coordinator.debugPresentation.current?.id, first.id)
        XCTAssertEqual(coordinator.debugPresentation.pending.map(\.turn.notation), ["U"])
        update(s2, sequence: 2)
        let active = try XCTUnwrap(coordinator.debugPresentation.current)
        coordinator.debugRender(at: active.startedAt + active.duration + 0.001)
        let second = try XCTUnwrap(coordinator.debugPresentation.current)
        XCTAssertEqual(second.move.target, s2)
        coordinator.debugRender(at: second.startedAt + second.duration / 2)
        XCTAssertGreaterThan(abs(coordinator.debugPivotAngle ?? 0), 0.1)
        coordinator.debugRender(at: second.startedAt + second.duration + 0.001)
        XCTAssertEqual(coordinator.debugPresentation.settled, s2)
        XCTAssertNil(coordinator.debugPresentation.current)
    }
}
#endif
