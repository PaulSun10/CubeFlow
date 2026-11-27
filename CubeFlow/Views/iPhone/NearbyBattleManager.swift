#if os(iOS)
import Combine
import Foundation
@preconcurrency import MultipeerConnectivity
import UIKit

enum NearbyBattleRole { case host, guest }
enum NearbyBattleConnectionPhase: Equatable {
    case idle, hosting, browsing, connecting, connected, failed(String)
}
struct NearbyBattlePeer: Identifiable, Equatable {
    let id: UUID
    let displayName: String
}

@MainActor final class NearbyBattleManager: NSObject, ObservableObject {
    // Discovery and invitation versioning keeps older clients out of this protocol.
    private static let serviceType = "cubeflow"
    private static let protocolVersion = Data([2])
    @Published private(set) var role: NearbyBattleRole?
    @Published private(set) var phase: NearbyBattleConnectionPhase = .idle
    @Published private(set) var availablePeers: [NearbyBattlePeer] = []
    @Published private(set) var room: NearbyBattleRoundState?
    @Published private(set) var localID: UUID?

    private lazy var identity: MCPeerID = {
        var name = UIDevice.current.name
        while name.utf8.count > 63 { name.removeLast() }
        return MCPeerID(displayName: name.isEmpty ? "CubeFlow" : name)
    }()
    private var advertiser: MCNearbyServiceAdvertiser?
    private var browser: MCNearbyServiceBrowser?
    private var discovery: [UUID: MCPeerID] = [:]
    private var assigned: [MCPeerID: UUID] = [:]
    private var hostPeer: MCPeerID?
    private var guest: MCSession?
    private struct Link {
        let session: MCSession
        let peer: MCPeerID
        let id: UUID
    }
    // MCSession supports eight peers. Each guest has an isolated two-peer link
    // to the host, which alone relays authoritative public state across links.
    private var links: [ObjectIdentifier: Link] = [:]
    var connectionID: UUID? { room?.room }

    func startHosting() {
        stop()
        role = .host
        phase = .hosting
        let id = UUID()
        localID = id
        room = .init(host: id, name: identity.displayName)
        let advertiser = MCNearbyServiceAdvertiser(peer: identity, discoveryInfo: ["v": "2"], serviceType: Self.serviceType)
        self.advertiser = advertiser
        advertiser.delegate = self
        advertiser.startAdvertisingPeer()
    }

    func startBrowsing() {
        stop()
        role = .guest
        phase = .browsing
        let browser = MCNearbyServiceBrowser(peer: identity, serviceType: Self.serviceType)
        self.browser = browser
        browser.delegate = self
        browser.startBrowsingForPeers()
    }

    func invite(_ peer: NearbyBattlePeer) {
        guard role == .guest, phase == .browsing, let browser, let target = discovery[peer.id] else { return }
        let session = makeSession()
        guest = session
        hostPeer = target
        phase = .connecting
        browser.invitePeer(target, to: session, withContext: Self.protocolVersion, timeout: 15)
    }

    func stop() {
        advertiser?.stopAdvertisingPeer()
        advertiser = nil
        browser?.stopBrowsingForPeers()
        browser = nil
        let previous = links.values.map(\.session) + [guest].compactMap { $0 }
        links.removeAll()
        guest = nil
        hostPeer = nil
        discovery.removeAll()
        assigned.removeAll()
        room = nil
        localID = nil
        role = nil
        phase = .idle
        availablePeers = []
        for session in previous { session.disconnect() }
    }

    func act(_ action: NearbyBattleRoundState.Action, seconds: Double? = nil) {
        guard let round = room?.round, let localID else { return }
        if role == .host {
            change { $0.apply(action, player: localID, round: round.id, seconds: seconds) }
        } else if let guest, let hostPeer {
            send(.init(roundID: round.id, action: action, seconds: seconds), on: guest, to: hostPeer)
        }
    }

    func lockRound() -> Bool { role == .host && change { $0.lock() } }

    func startRound(id: String, event: String, scramble: String) -> Bool {
        role == .host && change { $0.begin(id: id, event: event, scramble: scramble) }
    }

    @discardableResult private func change(_ mutation: (inout NearbyBattleRoundState) -> Bool) -> Bool {
        guard var next = room, mutation(&next) else { return false }
        room = next
        for link in links.values where link.session.connectedPeers.contains(link.peer) {
            send(.init(snapshot: next, assignedID: link.id), on: link.session, to: link.peer)
        }
        return true
    }

    private func makeSession() -> MCSession {
        let session = MCSession(peer: identity, securityIdentity: nil, encryptionPreference: .required)
        session.delegate = self
        return session
    }

    private func send(_ packet: NearbyBattlePacket, on session: MCSession, to peer: MCPeerID) {
        guard session.connectedPeers.contains(peer), let data = try? JSONEncoder().encode(packet) else { return }
        // A link can disappear between the membership check and send; its
        // session delegate owns that removal, not the rest of the room.
        try? session.send(data, toPeers: [peer], with: .reliable)
    }
}

extension NearbyBattleManager: MCNearbyServiceAdvertiserDelegate {
    nonisolated func advertiser(_ advertiser: MCNearbyServiceAdvertiser, didReceiveInvitationFromPeer peer: MCPeerID,
                                withContext context: Data?, invitationHandler: @escaping (Bool, MCSession?) -> Void) {
        DispatchQueue.main.async {
            guard self.advertiser === advertiser, self.role == .host,
                  context == Self.protocolVersion,
                  self.links.count < NearbyBattleRoundState.capacity - 1,
                  !self.links.values.contains(where: { $0.peer == peer }) else {
                invitationHandler(false, nil)
                return
            }
            let id = self.assigned[peer] ?? UUID()
            if self.assigned.count < 64 { self.assigned[peer] = id }
            let session = self.makeSession()
            self.links[ObjectIdentifier(session)] = Link(session: session, peer: peer, id: id)
            invitationHandler(true, session)
        }
    }

    nonisolated func advertiser(_ advertiser: MCNearbyServiceAdvertiser, didNotStartAdvertisingPeer error: Error) {
        DispatchQueue.main.async {
            guard self.advertiser === advertiser, self.phase != .connected else { return }
            self.phase = .failed(appUserFacingErrorMessage(error, languageCode: currentAppLanguageCode()))
        }
    }
}

extension NearbyBattleManager: MCNearbyServiceBrowserDelegate {
    nonisolated func browser(_ browser: MCNearbyServiceBrowser, foundPeer peer: MCPeerID, withDiscoveryInfo info: [String: String]?) {
        DispatchQueue.main.async {
            guard self.browser === browser, info?["v"] == "2",
                  !self.discovery.values.contains(peer) else { return }
            let id = UUID()
            self.discovery[id] = peer
            self.availablePeers.append(.init(id: id, displayName: peer.displayName))
        }
    }

    nonisolated func browser(_ browser: MCNearbyServiceBrowser, lostPeer peer: MCPeerID) {
        DispatchQueue.main.async {
            guard self.browser === browser, let id = self.discovery.first(where: { $0.value == peer })?.key else { return }
            self.discovery[id] = nil
            self.availablePeers.removeAll { $0.id == id }
        }
    }

    nonisolated func browser(_ browser: MCNearbyServiceBrowser, didNotStartBrowsingForPeers error: Error) {
        DispatchQueue.main.async {
            guard self.browser === browser else { return }
            self.phase = .failed(appUserFacingErrorMessage(error, languageCode: currentAppLanguageCode()))
        }
    }
}

extension NearbyBattleManager: MCSessionDelegate {
    nonisolated func session(_ session: MCSession, peer peerID: MCPeerID, didChange state: MCSessionState) {
        DispatchQueue.main.async {
            if let link = self.links[ObjectIdentifier(session)], link.peer == peerID {
                if state == .connected {
                    if self.change({ $0.join(id: link.id, name: peerID.displayName) }) {
                        self.phase = .connected
                    }
                } else if state == .notConnected {
                    self.links.removeValue(forKey: ObjectIdentifier(session))
                    self.change { $0.leave(link.id) }
                }
            } else if self.guest === session, self.hostPeer == peerID, state == .notConnected {
                self.guest = nil
                self.room = nil
                self.localID = nil
                self.phase = .failed(currentAppLocalizedString("timer.battle.nearby.disconnected"))
            }
        }
    }

    nonisolated func session(_ session: MCSession, didReceive data: Data, fromPeer peerID: MCPeerID) {
        guard data.count <= 32 * 1024, let packet = try? JSONDecoder().decode(NearbyBattlePacket.self, from: data) else { return }
        DispatchQueue.main.async {
            if let link = self.links[ObjectIdentifier(session)], link.peer == peerID,
               packet.snapshot == nil, packet.assignedID == nil, let roundID = packet.roundID, let action = packet.action {
                self.change { $0.apply(action, player: link.id, round: roundID, seconds: packet.seconds) }
            } else if self.guest === session, self.hostPeer == peerID,
                      let state = packet.snapshot, let id = packet.assignedID,
                      state.players.count <= NearbyBattleRoundState.capacity,
                      state.players.contains(where: { $0.id == id && $0.connected }),
                      self.localID == nil || self.localID == id,
                      self.room.map({ $0.room == state.room && $0.revision < state.revision }) ?? true {
                self.localID = id
                self.room = state
                self.browser?.stopBrowsingForPeers()
                self.phase = .connected
            }
        }
    }

    nonisolated func session(_ session: MCSession, didReceive stream: InputStream, withName streamName: String, fromPeer peerID: MCPeerID) {}
    nonisolated func session(_ session: MCSession, didStartReceivingResourceWithName resourceName: String, fromPeer peerID: MCPeerID, with progress: Progress) {}
    nonisolated func session(_ session: MCSession, didFinishReceivingResourceWithName resourceName: String, fromPeer peerID: MCPeerID, at localURL: URL?, withError error: Error?) {}
}
#endif
