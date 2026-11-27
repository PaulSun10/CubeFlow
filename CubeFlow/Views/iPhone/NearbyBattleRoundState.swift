#if os(iOS)
import Foundation

nonisolated struct NearbyBattleRoundState: Codable, Equatable {
    static let capacity = 10
    enum Status: String, Codable { case waiting, ready, running, finished, watching, left }
    struct Player: Codable, Equatable, Identifiable {
        let id: UUID
        let name: String
        var connected = true
        var status: Status = .waiting
        var seconds: Double?
        var wins = 0
    }
    struct Round: Codable, Equatable {
        let id: String
        let event: String
        let scramble: String
        var locked = false
    }
    enum Action: String, Codable { case ready, unready, start, finish }

    let room: UUID
    let host: UUID
    private(set) var revision: UInt64 = 0
    private(set) var players: [Player]
    private(set) var round: Round?

    init(room: UUID = UUID(), host: UUID, name: String) {
        self.room = room
        self.host = host
        players = [Player(id: host, name: name)]
    }

    var hasRunning: Bool { players.contains { $0.connected && $0.status == .running } }
    var connectedCount: Int { players.filter(\.connected).count }
    var canAdvance: Bool { connectedCount >= 2 && !hasRunning }

    @discardableResult mutating func join(id: UUID, name: String) -> Bool {
        guard id != host, connectedCount < Self.capacity else { return false }
        if let index = players.firstIndex(where: { $0.id == id }) {
            guard !players[index].connected else { return false }
            players[index].connected = true
            if players[index].status == .left { players[index].status = round == nil ? .waiting : .watching }
        } else {
            // Keep the relay snapshot bounded even when different guests come and go.
            if players.count == Self.capacity, let index = players.firstIndex(where: { !$0.connected }) {
                players.remove(at: index)
            }
            players.append(Player(id: id, name: name, status: round == nil ? .waiting : .watching))
        }
        revision += 1
        return true
    }

    @discardableResult mutating func leave(_ id: UUID) -> Bool {
        guard id != host, let index = players.firstIndex(where: { $0.id == id && $0.connected }) else { return false }
        players[index].connected = false
        if players[index].status != .finished { players[index].status = .left }
        revision += 1
        return true
    }

    @discardableResult mutating func begin(id: String, event: String, scramble: String) -> Bool {
        guard canAdvance, !scramble.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              round == nil || round?.locked == true else { return false }
        round = Round(id: id, event: event, scramble: scramble)
        for index in players.indices {
            players[index].status = players[index].connected ? .waiting : .left
            players[index].seconds = nil
        }
        revision += 1
        return true
    }

    @discardableResult mutating func apply(_ action: Action, player id: UUID, round roundID: String,
                                           seconds: Double? = nil) -> Bool {
        guard let round, round.id == roundID, !round.locked,
              let index = players.firstIndex(where: { $0.id == id && $0.connected }) else { return false }
        switch (players[index].status, action) {
        case (.waiting, .ready): players[index].status = .ready
        case (.ready, .unready): players[index].status = .waiting
        case (.waiting, .start), (.ready, .start): players[index].status = .running
        case (.running, .finish):
            guard let seconds, seconds.isFinite, (0...86400).contains(seconds) else { return false }
            players[index].status = .finished
            players[index].seconds = seconds
        default: return false
        }
        revision += 1
        return true
    }

    @discardableResult mutating func lock() -> Bool {
        guard canAdvance, round?.locked == false else { return false }
        round?.locked = true
        // Everyone tied for the best official time earns one win. A skipped or
        // unfinished attempt earns none, and a locked round cannot score twice.
        let best = players.compactMap(\.seconds).map(Self.centiseconds).min()
        if let best {
            for index in players.indices where players[index].seconds.map(Self.centiseconds) == best {
                players[index].wins += 1
            }
        }
        revision += 1
        return true
    }

    static func centiseconds(_ seconds: Double) -> Int {
        seconds >= 600 ? Int(seconds.rounded(.down)) * 100 : Int((seconds * 100).rounded(.down))
    }
}

nonisolated struct NearbyBattlePacket: Codable {
    var snapshot: NearbyBattleRoundState?
    var assignedID: UUID?
    var roundID: String?
    var action: NearbyBattleRoundState.Action?
    var seconds: Double?
}
#endif
