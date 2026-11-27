#if os(iOS)
import Darwin
import Foundation

nonisolated struct EventAttemptCheckpoint: Codable, Equatable, Sendable {
    enum Phase: String, Codable { case setup, generating, scrambling, active, expired, entry, result }

    struct Anchor: Codable, Equatable, Sendable {
        let wall: Date
        let continuous: Double
        let boot: String?
        var process: UUID? = nil
        private static let currentProcess = UUID()

        static let currentBoot: String? = {
            var length = 0
            guard sysctlbyname("kern.bootsessionuuid", nil, &length, nil, 0) == 0,
                  (2...128).contains(length) else { return nil }
            var bytes = [CChar](repeating: 0, count: length)
            guard sysctlbyname("kern.bootsessionuuid", &bytes, &length, nil, 0) == 0 else { return nil }
            return String(validatingUTF8: bytes)
        }()

        static func now() -> Self {
            .init(wall: .now, continuous: EventAttemptClock.now(), boot: currentBoot, process: currentProcess)
        }

        func pauseDuration(since start: Self) -> Double {
            if (process != nil && process == start.process) || (boot != nil && boot == start.boot) {
                return max(0, continuous - start.continuous)
            }
            return max(0, wall.timeIntervalSince(start.wall))
        }

        func elapsed(since start: Self, limit: Double) -> Double {
            let wallElapsed = wall.timeIntervalSince(start.wall)
            let monotonicElapsed = continuous - start.continuous
            if let process, process == start.process {
                return monotonicElapsed >= 0 ? min(limit, monotonicElapsed) : limit
            }
            if let boot, let previous = start.boot {
                if boot == previous { return monotonicElapsed >= 0 ? min(limit, monotonicElapsed) : limit }
                return wallElapsed >= 0 ? min(limit, wallElapsed) : limit
            }
            // Without a boot identifier, use the more conservative elapsed
            // reading. A backward wall adjustment must not extend the deadline.
            guard wallElapsed >= 0 else { return limit }
            return min(limit, max(wallElapsed, monotonicElapsed))
        }
    }

    var version = 1
    var revision: UInt64 = 0
    let id: UUID
    let sessionID: UUID
    let event: String
    var count: Int
    var phase: Phase = .setup
    var batchCount = 0
    var start: Anchor?
    var lastTimingSample: Anchor?
    var elapsedFloor: Double = 0
    var elapsed: Double?
    var memo: Double?
    var solution: [String] = []
    var cursor = 0
    var keyboard = "face"
    var scratchpad = ""
    var notesOpen = false
    var solved = 0
    var penalties = 0
    var warningIssued = false
    var pausedAt: Anchor?
    var accumulatedPausedTime: Double?

    var isFMC: Bool { event == "3x3 fm" }
    var limit: Double { isFMC ? 3600 : EventAttemptClock.multiBlindLimit(count: count) }
    var exposesPreparationList: Bool { !isFMC && phase == .scrambling && start == nil }
    var isPaused: Bool { pausedAt != nil }
    var wasPaused: Bool { pausedAt != nil || accumulatedPausedTime != nil }

    func elapsed(at now: Anchor) -> Double {
        guard let start else { return 0 }
        if isPaused { return elapsedFloor }
        let live = now.elapsed(since: start, limit: limit)
        let sinceLast = lastTimingSample.map { now.elapsed(since: $0, limit: limit) } ?? 0
        return min(limit, wasPaused ? elapsedFloor + sinceLast : max(live, elapsedFloor + sinceLast))
    }

    mutating func recordTiming(at now: Anchor) {
        guard phase == .active, !isPaused else { return }
        elapsedFloor = elapsed(at: now)
        lastTimingSample = now
    }

    mutating func reconcile(at now: Anchor) {
        guard phase == .active, !isPaused, elapsed(at: now) >= limit else { return }
        elapsed = limit
        phase = isFMC ? .expired : .entry
        notesOpen = false
    }

    mutating func togglePause(at now: Anchor) {
        guard isFMC, phase == .active else { return }
        if let pausedAt {
            accumulatedPausedTime = (accumulatedPausedTime ?? 0) + now.pauseDuration(since: pausedAt)
            self.pausedAt = nil
            lastTimingSample = now
        } else {
            reconcile(at: now)
            guard phase == .active else { return }
            recordTiming(at: now)
            self.pausedAt = now
            notesOpen = false
        }
    }

    mutating func consumeFMCWarning(at now: Anchor) -> Bool {
        guard isFMC, phase == .active, !isPaused, !warningIssued,
              (3300..<limit).contains(elapsed(at: now)) else { return false }
        warningIssued = true
        return true
    }

    enum Submission: Equatable { case discardEmpty, confirmDiscardNotes, record }

    var submission: Submission {
        guard isFMC, solution.isEmpty else { return .record }
        return scratchpad.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? .discardEmpty : .confirmDiscardNotes
    }

    mutating func finish(at now: Anchor) {
        guard phase == .active || phase == .expired, submission == .record else { return }
        elapsed = elapsed ?? elapsed(at: now)
        if let pausedAt {
            accumulatedPausedTime = (accumulatedPausedTime ?? 0) + now.pauseDuration(since: pausedAt)
            self.pausedAt = nil
        }
        phase = isFMC ? .result : .entry
        notesOpen = false
    }
}

@MainActor final class EventAttemptCheckpointStore {
    enum Failure: Error { case conflict, invalid }
    struct Restored {
        let draft: EventAttemptCheckpoint
        let scrambles: [String]
    }

    static let shared: EventAttemptCheckpointStore = {
        let directory = URL.applicationSupportDirectoryCompat.appendingPathComponent("EventAttempts", isDirectory: true)
        #if DEBUG && targetEnvironment(simulator)
        if let rawID = ProcessInfo.processInfo.environment["CUBEFLOW_EVENT_ATTEMPT_UI_TEST_ID"],
           let id = UUID(uuidString: rawID) {
            return EventAttemptCheckpointStore(directory: directory.appendingPathComponent(id.uuidString, isDirectory: true))
        }
        #endif
        return EventAttemptCheckpointStore(directory: directory)
    }()
    private let directory: URL
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()
    private var loaded = false
    private var current: EventAttemptCheckpoint?

    init(directory: URL) { self.directory = directory }

    private var manifest: URL { directory.appendingPathComponent("current-v1.json") }
    private var batch: URL { directory.appendingPathComponent("ordered-batch-v1.json") }
    private struct Batch: Codable { let attemptID: UUID; let scrambles: [String] }

    func restore() throws -> Restored? {
        try load()
        guard let current else { return nil }
        var scrambles: [String] = []
        if current.batchCount > 0 {
            let stored = try decoder.decode(Batch.self, from: Data(contentsOf: batch))
            guard stored.attemptID == current.id, stored.scrambles.count == current.batchCount,
                  stored.scrambles.allSatisfy({ !$0.isEmpty }) else { throw Failure.invalid }
            scrambles = stored.scrambles
        }
        return Restored(draft: current, scrambles: scrambles)
    }

    func create(_ draft: EventAttemptCheckpoint, scrambles: [String] = []) throws -> EventAttemptCheckpoint {
        try load()
        guard current == nil else { throw Failure.conflict }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        var uncommitted = draft
        if !scrambles.isEmpty {
            guard scrambles.count == draft.count else { throw Failure.invalid }
            try writeBatch(scrambles, attemptID: draft.id)
            uncommitted.batchCount = scrambles.count
        }
        try write(uncommitted)
        return uncommitted
    }

    func update(_ draft: EventAttemptCheckpoint, attaching scrambles: [String]? = nil) throws -> EventAttemptCheckpoint {
        try load()
        guard let current, current.id == draft.id, current.revision == draft.revision,
              current.batchCount == draft.batchCount, draft.revision < UInt64.max else { throw Failure.conflict }
        var next = draft
        if let scrambles {
            guard current.batchCount == 0 else { throw Failure.conflict }
            guard scrambles.count == next.count else { throw Failure.invalid }
            try writeBatch(scrambles, attemptID: draft.id)
            next.batchCount = scrambles.count
        }
        next.revision += 1
        try write(next)
        return next
    }

    func discard(id: UUID) throws {
        try load()
        guard current?.id == id else { return }
        // Remove authority first; an orphaned immutable batch is never restored.
        try FileManager.default.removeItem(at: manifest)
        current = nil
        try? FileManager.default.removeItem(at: batch)
    }

    func canSave(_ draft: EventAttemptCheckpoint) throws -> Bool {
        try load()
        return draft.phase == .result && current?.id == draft.id && current?.revision == draft.revision
    }

    private func load() throws {
        guard !loaded else { return }
        if FileManager.default.fileExists(atPath: manifest.path) {
            let restored = try decoder.decode(EventAttemptCheckpoint.self, from: Data(contentsOf: manifest))
            guard restored.version == 1, restored.isFMC || restored.event == "3x3 mbld",
                  (restored.isFMC ? restored.count == 1
                    : EventAttemptClock.multiBlindCounts.contains(restored.count)),
                  restored.batchCount == 0 || restored.batchCount == restored.count,
                  restored.solution.count <= FewestMovesValidation.maximumEntries,
                  (0...restored.solution.count).contains(restored.cursor),
                  (0...restored.count).contains(restored.solved),
                  (0...restored.solved).contains(restored.penalties),
                  (0...restored.limit).contains(restored.elapsedFloor),
                  restored.elapsed.map({ (0...restored.limit).contains($0) }) ?? true,
                  restored.accumulatedPausedTime.map({ $0.isFinite && $0 >= 0 }) ?? true,
                  !restored.isPaused || (restored.isFMC && restored.phase == .active),
                  ([.active, .expired, .entry, .result].contains(restored.phase) == (restored.start != nil)),
                  ([.expired, .entry, .result].contains(restored.phase) == (restored.elapsed != nil)),
                  (restored.phase == .setup || restored.phase == .generating || restored.batchCount == restored.count) else {
                throw Failure.invalid
            }
            current = restored
        }
        loaded = true
    }

    private func writeBatch(_ scrambles: [String], attemptID: UUID) throws {
        guard (1...100).contains(scrambles.count), scrambles.allSatisfy({ !$0.isEmpty }) else { throw Failure.invalid }
        try encoder.encode(Batch(attemptID: attemptID, scrambles: scrambles)).write(to: batch, options: .atomic)
    }

    private func write(_ draft: EventAttemptCheckpoint) throws {
        try encoder.encode(draft).write(to: manifest, options: .atomic)
        current = draft
    }
}

private extension URL {
    static var applicationSupportDirectoryCompat: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
    }
}
#endif
