import Foundation
import Darwin

nonisolated struct EventAttempt: Codable, Equatable, Sendable {
    static let storageSource = "eventAttemptV1"

    enum Outcome: Codable, Equatable, Sendable {
        case fewestMoves(solution: [String], moves: Int, valid: Bool)
        case multiBlind(solved: Int, memo: Double?)
    }

    let id: UUID
    let scrambles: [String]
    let startedAt: Date
    let elapsed: Double
    let reachedLimit: Bool
    let outcome: Outcome
    let timePenalties: Int?
    let scratchpad: String?
    let pausedDuration: Double?

    init(id: UUID, scrambles: [String], startedAt: Date, elapsed: Double, reachedLimit: Bool,
         outcome: Outcome, timePenalties: Int? = nil, scratchpad: String? = nil,
         pausedDuration: Double? = nil) {
        self.id = id
        self.scrambles = scrambles
        self.startedAt = startedAt
        self.elapsed = elapsed
        self.reachedLimit = reachedLimit
        self.outcome = outcome
        self.timePenalties = timePenalties
        self.scratchpad = scratchpad
        self.pausedDuration = pausedDuration
    }

    var officialMultiBlindTime: Double {
        elapsed.rounded(.down) + Double(timePenalties ?? 0) * 2
    }

    var isDNF: Bool {
        switch outcome {
        case .fewestMoves(_, _, let valid): !valid
        case .multiBlind(let solved, _): solved < 2 || solved < scrambles.count - solved
        }
    }

    var points: Int? {
        guard case .multiBlind(let solved, _) = outcome else { return nil }
        return solved - (scrambles.count - solved)
    }

    var titleKey: String {
        switch outcome {
        case .fewestMoves: "event_attempt.fmc"
        case .multiBlind: "event_attempt.multi_blind"
        }
    }

    func summary() -> String {
        switch outcome {
        case .fewestMoves(_, let moves, _):
            if isDNF { return currentAppLocalizedString("common.dnf") }
            return String(format: currentAppLocalizedString("event_attempt.moves_format"), NumeralPresentation.formatInteger(moves))
        case .multiBlind(let solved, _):
            let ratio = NumeralPresentation.formatInteger(solved) + "/" + NumeralPresentation.formatInteger(scrambles.count)
            return isDNF ? currentAppLocalizedString("common.dnf") + "  " + ratio : ratio
        }
    }

    func ranksAhead(of other: Self) -> Bool {
        guard !isDNF, let points, let otherPoints = other.points,
              case .multiBlind(let solved, _) = outcome,
              case .multiBlind(let otherSolved, _) = other.outcome else { return false }
        if other.isDNF { return true }
        if points != otherPoints { return points > otherPoints }
        if officialMultiBlindTime != other.officialMultiBlindTime {
            return officialMultiBlindTime < other.officialMultiBlindTime
        }
        return scrambles.count - solved < other.scrambles.count - otherSolved
    }

    func shareText() -> String {
        var lines = [currentAppLocalizedString(titleKey), summary()]
        if pausedDuration != nil { lines.append(currentAppLocalizedString("event_attempt.paused_practice")) }
        let official = points == nil ? elapsed : officialMultiBlindTime
        lines.append(currentAppLocalizedString("event_attempt.total_time") + ": " +
            SolveMetrics.formatTime(official, decimals: 0))
        switch outcome {
        case .fewestMoves(let solution, _, _):
            lines.append(currentAppLocalizedString("event_attempt.solution") + ": " + solution.joined(separator: " "))
        case .multiBlind:
            lines.append(currentAppLocalizedString("event_attempt.points") + ": " + NumeralPresentation.formatInteger(points ?? 0))
        }
        if case .fewestMoves = outcome, let scramble = scrambles.first {
            lines.append(currentAppLocalizedString("common.scramble") + ": " + scramble)
        }
        // Scratchpad may contain private notes; only explicit local detail shows it.
        return lines.joined(separator: "\n")
    }

    static func decode(_ bytes: Data?) -> Self? {
        guard let bytes, let value = try? JSONDecoder().decode(Self.self, from: bytes),
              value.elapsed.isFinite, (0...3600).contains(value.elapsed),
              value.pausedDuration.map({ $0.isFinite && $0 >= 0 }) ?? true,
              value.scrambles.allSatisfy({ !$0.isEmpty }) else { return nil }
        switch value.outcome {
        case .fewestMoves(let solution, let moves, _):
            guard value.scrambles.count == 1, solution.count <= FewestMovesValidation.maximumEntries,
                  (0...solution.count).contains(moves), value.timePenalties == nil else { return nil }
        case .multiBlind(let solved, let memo):
            guard value.pausedDuration == nil else { return nil }
            guard (2...100).contains(value.scrambles.count), (0...value.scrambles.count).contains(solved),
                  (0...solved).contains(value.timePenalties ?? 0),
                  value.elapsed <= EventAttemptClock.multiBlindLimit(count: value.scrambles.count),
                  memo.map({ (0...value.elapsed).contains($0) }) ?? true else { return nil }
        }
        return value
    }
}

nonisolated struct EventAttemptClock: Equatable, Sendable {
    static let multiBlindCounts = 2...100
    private static let timebase: Double = {
        var timebase = mach_timebase_info_data_t()
        mach_timebase_info(&timebase)
        return Double(timebase.numer) / Double(timebase.denom) / 1_000_000_000
    }()

    static func now() -> Double { Double(mach_continuous_time()) * timebase }
    static func multiBlindLimit(count: Int) -> Double { Double(min(max(multiBlindCounts.lowerBound, count), 6) * 600) }
    static func countdownText(_ remaining: Double) -> String {
        let seconds = Int(ceil(max(0, min(3600, remaining))))
        return NumeralPresentation.presentNumericText(String(format: "%d:%02d", seconds / 60, seconds % 60), scope: .timer)
    }

    let start: Double
    let limit: Double
    let date: Date

    func elapsed(at now: Double) -> Double { min(limit, max(0, now - start)) }
    func expired(at now: Double) -> Bool { now - start >= limit }
}

nonisolated enum FewestMovesValidation {
    static let maximumEntries = 80

    struct Move {
        let turn: CubeLayerTurn
        let layers: Int

        init?(_ token: String) {
            var body = token
            var suffix = ""
            if let last = body.last, last == "'" || last == "2" { suffix = String(body.removeLast()) }
            if body == "x" || body == "y" || body == "z" {
                guard let turn = CubeLayerTurn((["x": "R", "y": "U", "z": "F"][body] ?? "") + suffix) else { return nil }
                self.turn = turn
                layers = 3
                return
            }
            if body.hasSuffix("w") {
                body.removeLast()
                if body.first == "2" { body.removeFirst() }
                layers = 2
            } else {
                layers = 1
            }
            guard body.count == 1, let turn = CubeLayerTurn(body + suffix) else { return nil }
            self.turn = turn
        }

        func apply(to facelets: String) -> String? {
            layers == 1 ? turn.applying(to: facelets, size: 3)
                : turn.applyingGeometrically(to: facelets, size: 3, layerCount: layers)
        }
    }

    static func evaluate(scramble: String, solution: [String]) -> EventAttempt.Outcome {
        let input = scramble.split(whereSeparator: \.isWhitespace).map(String.init)
        let moves = solution.compactMap(Move.init)
        let score = moves.filter { $0.layers < 3 }.count
        func result(_ valid: Bool) -> EventAttempt.Outcome {
            .fewestMoves(solution: solution, moves: score, valid: valid)
        }
        guard !input.isEmpty, moves.count == solution.count, moves.count <= maximumEntries,
              let facelets = replay(scramble: scramble, solution: solution)?.last else { return result(false) }
        let stickers = Array(facelets)
        return result(stride(from: 0, to: 54, by: 9).allSatisfy { i in
            stickers[i..<(i + 9)].allSatisfy { $0 == stickers[i] }
        })
    }

    static func replay(scramble: String, solution: [String]) -> [String]? {
        let input = scramble.split(whereSeparator: \.isWhitespace).map(String.init)
        guard !input.isEmpty, solution.count <= maximumEntries else { return nil }
        var facelets = CubeSurface.solved(size: 3)
        for token in input {
            guard let next = Move(token)?.apply(to: facelets) else { return nil }
            facelets = next
        }
        var frames = [facelets]
        for token in solution {
            guard let next = Move(token)?.apply(to: facelets) else { return nil }
            facelets = next
            frames.append(next)
        }
        return frames
    }
}

nonisolated struct FMCReplayTransition: Equatable {
    let source: String
    let target: String
    let turn: CubeLayerTurn
    let layers: Int

    static func make(frames: [String], tokens: [String], from: Int, to: Int) -> Self? {
        guard from != to, frames.indices.contains(from), frames.indices.contains(to) else { return nil }
        let forward = to > from
        // A long seek jumps to the adjacent known state, then animates the
        // terminal move in the requested direction rather than queueing stale seeks.
        let source = forward ? to - 1 : to + 1
        let tokenIndex = min(source, to)
        guard frames.indices.contains(source), tokens.indices.contains(tokenIndex),
              let move = FewestMovesValidation.Move(tokens[tokenIndex]) else { return nil }
        let notation = move.turn.notation
        let facing = String(notation.prefix(1))
        let inverse = move.turn.quarterTurns == 2 ? notation : facing + (move.turn.quarterTurns == 1 ? "'" : "")
        guard let turn = forward ? move.turn : CubeLayerTurn(inverse) else { return nil }
        return .init(source: frames[source], target: frames[to], turn: turn, layers: move.layers)
    }
}

nonisolated struct FMCReplayRenderRequest: Equatable {
    var id = UUID()
    var transition: FMCReplayTransition?
}
