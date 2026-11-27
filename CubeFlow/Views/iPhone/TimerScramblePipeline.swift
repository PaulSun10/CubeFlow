#if os(iOS)
import Foundation

nonisolated struct TimerScrambleGenerationContext: Equatable, Sendable {
    let sessionID: UUID?
    let event: PuzzleEvent
    let multiBlindCount: Int
    let unavailableMessage: String
    let deviceID: UUID?
    let connectionAttemptID: UUID?

    init(
        sessionID: UUID?,
        event: PuzzleEvent,
        multiBlindCount: Int,
        unavailableMessage: String,
        deviceID: UUID? = nil,
        connectionAttemptID: UUID? = nil
    ) {
        self.sessionID = sessionID
        self.event = event
        let range = EventAttemptClock.multiBlindCounts
        self.multiBlindCount = event == .threeByThreeMBLD ? min(range.upperBound, max(range.lowerBound, multiBlindCount)) : 1
        self.unavailableMessage = unavailableMessage
        self.deviceID = deviceID
        self.connectionAttemptID = connectionAttemptID
    }
}

nonisolated struct TimerSolveAssignment: Equatable {
    let scramble: String
    let event: PuzzleEvent
    let sessionID: UUID
    let requestID: UUID
    let inputSource: SolveInputSource
}

nonisolated struct TimerScrambleGenerationPayload: Equatable, Sendable {
    let context: TimerScrambleGenerationContext
    let scrambles: [String]
    var diagram: ScrambleDiagramSnapshot? = nil
    #if DEBUG
    var traceID: UUID? = nil
    #endif

    var primaryScramble: String { scrambles.first ?? "" }
}

nonisolated struct TimerScramblePrefetchSlot: Equatable, Sendable {
    struct Request: Equatable, Sendable {
        let id: UUID
        let context: TimerScrambleGenerationContext
    }

    private(set) var request: Request?
    private(set) var payload: TimerScrambleGenerationPayload?

    mutating func begin(for context: TimerScrambleGenerationContext) -> Request {
        let request = Request(id: UUID(), context: context)
        self.request = request
        payload = nil
        return request
    }

    @discardableResult
    mutating func complete(
        _ generated: TimerScrambleGenerationPayload,
        for completedRequest: Request
    ) -> Bool {
        guard request == completedRequest,
              generated.context == completedRequest.context else { return false }
        request = nil
        payload = generated
        return true
    }

    mutating func consume(for context: TimerScrambleGenerationContext) -> TimerScrambleGenerationPayload? {
        guard payload?.context == context else { return nil }
        let result = payload
        payload = nil
        return result
    }

    mutating func invalidate() {
        request = nil
        payload = nil
    }

    func hasPendingRequest(for context: TimerScrambleGenerationContext) -> Bool {
        request?.context == context
    }
}

/// Admission control only. It never interrupts a running solver or changes its search budget.
nonisolated final class TimerScrambleWorkPermit: @unchecked Sendable {
    private let lock = NSLock()
    private var cancelled = false

    func cancel() {
        lock.lock()
        cancelled = true
        lock.unlock()
    }

    var allowsStarting: Bool {
        lock.lock()
        defer { lock.unlock() }
        return !cancelled
    }
}

nonisolated enum TimerScrambleGenerator {
    private static let queue = DispatchQueue(
        label: "CubeFlow.timer-scramble-generation",
        qos: .userInitiated
    )

    static func prewarm() {
        let requestedAt = ProcessInfo.processInfo.systemUptime
        queue.async {
            let startedAt = ProcessInfo.processInfo.systemUptime
            ScrambleDiagramResources.prewarm()
            #if DEBUG
            let finishedAt = ProcessInfo.processInfo.systemUptime
            print(
                String(
                    format: "[ScramblePerf] diagram prewarm queue_ms=%.1f work_ms=%.1f total_ms=%.1f",
                    (startedAt - requestedAt) * 1_000,
                    (finishedAt - startedAt) * 1_000,
                    (finishedAt - requestedAt) * 1_000
                )
            )
            #endif
        }
    }

    private static let ftoQueue = DispatchQueue(label: "CubeFlow.fto-delivery", qos: .userInitiated)

    private static let secondaryPreparation: Void = { FTOScrambler.prewarm() }()

    /// Unrelated producers start only after the visible scramble is ready.
    /// Direct FTO demand still initializes its existing pool immediately.
    static func prepareSecondaryResources() { _ = secondaryPreparation }

    static func generate(
        for context: TimerScrambleGenerationContext,
        reason: String,
        permit: TimerScrambleWorkPermit? = nil,
        completion: @escaping @MainActor (TimerScrambleGenerationPayload) -> Void
    ) {
        #if DEBUG
        let requestedAt = ProcessInfo.processInfo.systemUptime
        let traceID = AppExperienceTrace.makeScrambleID()
        AppExperienceTrace.scramble("enqueued", id: traceID)
        #endif
        let deliveryQueue = context.event == .fto ? ftoQueue : queue
        deliveryQueue.async {
            guard permit?.allowsStarting != false else {
                #if DEBUG
                AppExperienceTrace.scramble("cancelled_before_generation", id: traceID)
                #endif
                return
            }
            #if DEBUG
            let startedAt = ProcessInfo.processInfo.systemUptime
            AppExperienceTrace.scramble("generation_start", id: traceID)
            var generated = generateSynchronously(for: context, permit: permit)
            let finishedAt = ProcessInfo.processInfo.systemUptime
            generated.traceID = traceID
            AppExperienceTrace.scramble("generation_end", id: traceID)
            print(
                String(
                    format: "[ScramblePerf] generation reason=%@ event=%@ count=%ld queue_ms=%.1f engine_ms=%.1f total_ms=%.1f",
                    reason,
                    context.event.rawValue,
                    generated.scrambles.count,
                    (startedAt - requestedAt) * 1_000,
                    (finishedAt - startedAt) * 1_000,
                    (finishedAt - requestedAt) * 1_000
                )
            )
            let payload = generated
            #else
            let payload = generateSynchronously(for: context, permit: permit)
            #endif
            DispatchQueue.main.async {
                guard permit?.allowsStarting != false else { return }
                #if DEBUG
                AppExperienceTrace.scramble("main_delivery", id: payload.traceID)
                #endif
                completion(payload)
            }
        }
    }

    static func generateSynchronously(
        for context: TimerScrambleGenerationContext,
        permit: TimerScrambleWorkPermit? = nil
    ) -> TimerScrambleGenerationPayload {
        let count = context.event == .threeByThreeMBLD ? context.multiBlindCount : 1
        var scrambles: [String] = []
        scrambles.reserveCapacity(count)
        for _ in 0..<count {
            guard permit?.allowsStarting != false else { break }
            scrambles.append(preferredScramble(
                for: context.event,
                unavailableMessage: context.unavailableMessage
            ))
        }
        return TimerScrambleGenerationPayload(context: context, scrambles: scrambles)
    }

    static func preferredScramble(
        for event: PuzzleEvent,
        unavailableMessage: String
    ) -> String {
        #if DEBUG && targetEnvironment(simulator)
        // Keep touch UI tests deterministic when they assert a specific assignment.
        if event == .threeByThree, ProcessInfo.processInfo.environment["CUBEFLOW_TIMER_TOUCH_UI_TEST"] == "1" {
            return "R U R' U' F2"
        }
        if event == .threeByThreeFM, ProcessInfo.processInfo.environment["CUBEFLOW_FMC_VISUAL_FIXTURE"] == "1" {
            // Six commutators return to solved, so the wrapped fixture still has a short known solution.
            return String(repeating: "R U R' U' ", count: 6) + "R U R' U' F2"
        }
        #endif
        if event == .fourByFourFast {
            return fastFourByFourScramble()
        }
        if event == .fto { return FTOScrambler.scramble() ?? unavailableMessage }

        guard let puzzle = rustPuzzle(for: event) else { return unavailableMessage }
        return RustScrambler.scramble(for: puzzle) ?? unavailableMessage
    }

    private static func fastFourByFourScramble() -> String {
        let moves: [(notation: String, axis: Int)] = [
            ("R", 0), ("L", 0), ("Rw", 0), ("Lw", 0),
            ("U", 1), ("D", 1), ("Uw", 1), ("Dw", 1),
            ("F", 2), ("B", 2), ("Fw", 2), ("Bw", 2)
        ]
        let suffixes = ["", "'", "2"]
        var generator = SystemRandomNumberGenerator()
        var scramble: [String] = []
        var previousAxis: Int?
        while scramble.count < 40 {
            guard let move = moves.randomElement(using: &generator) else { break }
            guard move.axis != previousAxis else { continue }
            scramble.append(move.notation + (suffixes.randomElement(using: &generator) ?? ""))
            previousAxis = move.axis
        }
        return scramble.joined(separator: " ")
    }

    static func rustPuzzle(for event: PuzzleEvent) -> RustScramblePuzzle? {
        switch event {
        case .twoByTwo: .two
        case .threeByThree, .threeByThreeOH: .three
        case .fourByFour: .four
        case .fourByFourFast: nil
        case .fiveByFive: .five
        case .sixBySix: .six
        case .sevenBySeven: .seven
        case .megaminx: .mega
        case .pyraminx: .pyra
        case .square1: .sq1
        case .clock: .clock
        case .skewb: .skewb
        case .threeByThreeFM: .threeFM
        case .threeByThreeBLD, .threeByThreeMBLD: .threeNI
        case .fourByFourBLD: .fourNI
        case .fiveByFiveBLD: .fiveNI
        case .fto: .fto
        }
    }
}

nonisolated struct NearbyRoundPreparation: Sendable {
    struct Key: Equatable, Sendable {
        let connection: UUID
        let priorRound: String?
        let event: PuzzleEvent

        static func forHost(_ isHost: Bool, connection: UUID?, priorRound: String?, event: PuzzleEvent) -> Self? {
            guard isHost, let connection else { return nil }
            return Self(connection: connection, priorRound: priorRound, event: event)
        }
    }

    struct Request: Equatable, Sendable {
        let key: Key
        let id = UUID()
    }

    private var pending: Request?
    private var prepared: (key: Key, scramble: String)?

    mutating func begin(key: Key) -> Request? {
        guard pending?.key != key, prepared?.key != key else { return nil }
        let request = Request(key: key)
        pending = request
        prepared = nil
        return request
    }

    mutating func finish(_ request: Request, scramble: String) -> Bool {
        guard request == pending else { return false }
        pending = nil
        prepared = scramble.isEmpty ? nil : (request.key, scramble)
        return true
    }

    mutating func consume(key: Key) -> String? {
        guard let prepared, prepared.key == key else { return nil }
        self.prepared = nil
        return prepared.scramble
    }
}
#endif
