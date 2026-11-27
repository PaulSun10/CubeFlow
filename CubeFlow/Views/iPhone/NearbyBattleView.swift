import SwiftUI
import MultipeerConnectivity

#if os(iOS)
struct NearbyBattleView: View {
    @ObservedObject var manager: NearbyBattleManager

    let selectedEvent: PuzzleEvent
    let timerTextStyle: AnyShapeStyle
    let scrambleTextStyle: AnyShapeStyle
    let formatDisplayedTime: (Double) -> String
    let onExit: () -> Void

    @State private var localElapsed: Double = 0
    @State private var localStartDate: Double?
    @State private var isLocalRunning = false
    @State private var isLocalPressing = false
    @State private var localFinishedTime: Double?
    @State private var displayTimer: Timer?
    @State private var isTouchActive = false
    @State private var nextRound = NearbyRoundPreparation()
    @State private var nextRoundPermit: TimerScrambleWorkPermit?
    @State private var waitingForHostScramble = false
    @State private var scrambleGenerationFailed = false
    @State private var activeConnectionID: UUID?

    private var isHost: Bool {
        manager.role == .host
    }

    private var roundID: String? { manager.room?.round?.id }

    private var canPlay: Bool {
        guard let room = manager.room, room.round?.locked == false,
              let player = room.players.first(where: { $0.id == manager.localID }) else { return false }
        return player.connected && (player.status == .waiting || player.status == .ready)
    }

    private var displayedScramble: String {
        if let round = manager.room?.round { return round.scramble }
        return currentAppLocalizedString(scrambleGenerationFailed
            ? "timer.scramble_unavailable" : "event_attempt.generating_single")
    }

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity)

            exitButton
        }
        .onDisappear {
            invalidateTimer()
            invalidateNextRound()
        }
        .onChange(of: manager.phase) { phase in
            if phase != .connected {
                activeConnectionID = nil
                resetRoundState()
            }
        }
        .onChange(of: manager.connectionID) { _ in
            synchronizeConnection()
            if manager.phase == .connected, isHost { startNewHostRound() }
        }
        .onChange(of: manager.role) { _ in
            if !isHost { invalidateNextRound() }
        }
        .onChange(of: selectedEvent) { _ in
            invalidateNextRound()
            if roundID == nil { startNewHostRound() }
            else { prepareNextHostRound() }
        }
        .onChange(of: roundID) { _ in resetRoundTimes() }
        .onChange(of: manager.room?.round?.locked) { locked in
            if locked == true { invalidateTimer() }
        }
        .onChange(of: manager.room?.connectedCount) { count in
            guard isHost, let count else { return }
            if count < 2 { invalidateNextRound() }
            else if roundID == nil { startNewHostRound() }
            else { prepareNextHostRound() }
        }
        .onChange(of: manager.phase) { phase in
            if phase == .connected, isHost, roundID == nil { startNewHostRound() }
        }
    }

    @ViewBuilder
    private var content: some View {
        switch manager.phase {
        case .idle:
            connectionSetup
        case .hosting, .browsing, .connecting:
            connectionProgress
        case .connected:
            battleContent
                .onAppear {
                    synchronizeConnection()
                    if isHost, roundID == nil {
                        startNewHostRound()
                    }
                }
        case .failed(let message):
            connectionError(message)
        }
    }

    private var connectionSetup: some View {
        VStack(spacing: 18) {
            Image(systemName: "person.2.wave.2.fill")
                .font(.system(size: 42, weight: .semibold))
                .foregroundStyle(.secondary)

            Text("timer.battle.nearby.title")
                .font(.system(size: 28, weight: .bold, design: .rounded))

            Text("timer.battle.nearby.subtitle")
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            VStack(spacing: 12) {
                Button {
                    resetRoundState()
                    manager.startHosting()
                } label: {
                    Label("timer.battle.nearby.host", systemImage: "antenna.radiowaves.left.and.right")
                        .frame(maxWidth: .infinity)
                }
                .compatibleProminentButtonFromIOS16(tint: .blue)

                Button {
                    resetRoundState()
                    manager.startBrowsing()
                } label: {
                    Label("timer.battle.nearby.join", systemImage: "magnifyingglass")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
            }
            .frame(maxWidth: 320)
        }
        .padding(28)
    }

    private var connectionProgress: some View {
        VStack(spacing: 18) {
            ProgressView()
                .controlSize(.large)

            Text(connectionStatusTitle)
                .font(.system(size: 24, weight: .bold, design: .rounded))

            if manager.phase == .browsing {
                peerList
            } else {
                Text(connectionStatusSubtitle)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }

            Button("common.cancel") {
                manager.stop()
            }
            .buttonStyle(.bordered)
        }
        .padding(28)
    }

    private var peerList: some View {
        VStack(spacing: 10) {
            if manager.availablePeers.isEmpty {
                Text("timer.battle.nearby.searching")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 16)
            } else {
                ForEach(manager.availablePeers) { peer in
                    Button {
                        manager.invite(peer)
                    } label: {
                        HStack {
                            Image(systemName: "iphone")
                            Text(peer.displayName)
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(.tertiary)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 12)
                        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .frame(maxWidth: 340)
    }

    private func connectionError(_ message: String) -> some View {
        VStack(spacing: 16) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 38, weight: .semibold))
                .foregroundStyle(.orange)

            Text("timer.battle.nearby.failed")
                .font(.system(size: 24, weight: .bold, design: .rounded))

            Text(message)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            HStack(spacing: 12) {
                Button("timer.battle.nearby.host") {
                    resetRoundState()
                    manager.startHosting()
                }
                .buttonStyle(.bordered)

                Button("timer.battle.nearby.join") {
                    resetRoundState()
                    manager.startBrowsing()
                }
                .compatibleProminentButtonFromIOS16(tint: .blue)
            }
        }
        .padding(28)
    }

    private var battleContent: some View {
        GeometryReader { proxy in
            VStack(spacing: 18) {
                header

                Text(displayedScramble)
                    .font(.system(size: 18, weight: .medium, design: .monospaced))
                    .foregroundStyle(scrambleTextStyle)
                    .multilineTextAlignment(.center)
                    .lineLimit(5)
                    .minimumScaleFactor(0.55)
                    .frame(maxWidth: .infinity)

                Spacer(minLength: 0)

                Text(formatDisplayedTime(localElapsed))
                    .font(.system(size: 64, weight: isLocalRunning ? .bold : .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle((isLocalRunning || isLocalPressing) ? AnyShapeStyle(Color.green) : timerTextStyle)
                    .minimumScaleFactor(0.45)
                    .lineLimit(1)

                if let localFinishedTime {
                    Text(String(format: "timer.battle.nearby.your_time_format".localized, formatDisplayedTime(localFinishedTime)))
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.secondary)
                }

                if isHost, waitingForHostScramble {
                    ProgressView(currentAppLocalizedString("event_attempt.generating_single"))
                } else if isHost, roundID != nil || scrambleGenerationFailed {
                    Button(action: startNewHostRound) {
                        Label("timer.battle.nearby.next_round", systemImage: "arrow.clockwise")
                    }
                    .compatibleProminentButtonFromIOS16(tint: .blue)
                    .disabled(manager.room?.canAdvance != true || isLocalRunning)
                    if manager.room?.hasRunning == true || isLocalRunning {
                        Text(currentAppLocalizedString("timer.battle.nearby.solves_in_progress"))
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                } else if manager.room?.players.contains(where: { $0.id == manager.localID && $0.status == .watching }) == true {
                    Text("timer.battle.nearby.waiting_next")
                        .font(.footnote).foregroundStyle(.secondary)
                }

                Spacer(minLength: 0)
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 24)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        let isInExitZone = value.location.x <= 92 && value.location.y >= proxy.size.height - 92
                        guard !isInExitZone else { return }
                        guard !isTouchActive else { return }
                        isTouchActive = true
                        pressLocalTimer()
                    }
                    .onEnded { value in
                        let isInExitZone = value.location.x <= 92 && value.location.y >= proxy.size.height - 92
                        isTouchActive = false
                        guard !isInExitZone else { return }
                        releaseLocalTimer()
                    }
            )
        }
    }

    private var header: some View {
        let players = manager.room?.players.sorted {
            if $0.wins != $1.wins { return $0.wins > $1.wins }
            return $0.id.uuidString < $1.id.uuidString
        } ?? []
        return ScrollView {
            LazyVStack(spacing: 8) {
                ForEach(players) { player in
                    HStack {
                        Text(player.name).lineLimit(1)
                        if player.id == manager.localID {
                            Text("timer.battle.nearby.you").font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 8)
                        if let time = player.seconds {
                        Text(SolveMetrics.formatOfficialSingle(time, decimals: 2, numeralScope: .timer))
                            .monospacedDigit()
                        } else {
                            Text(currentAppLocalizedString("timer.battle.nearby.status." + player.status.rawValue))
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        Label("\(player.wins)", systemImage: "trophy")
                            .font(.caption.monospacedDigit())
                    }
                }
            }
            .padding(.trailing, 2)
        }
        .frame(maxHeight: min(208, CGFloat(players.count) * 30))
    }

    private var exitButton: some View {
        Button {
            manager.stop()
            onExit()
        } label: {
            Image(systemName: "xmark")
                .font(.system(size: CircularDismissalMetrics.regular.glyph, weight: .medium))
                .foregroundStyle(.primary)
                .frame(width: CircularDismissalMetrics.regular.diameter, height: CircularDismissalMetrics.regular.diameter)
                .contentShape(Circle())
                .compatibleGlassFromIOS16(in: Circle())
        }
        .buttonStyle(.plain)
        .frame(width: 92, height: 92, alignment: .center)
        .contentShape(Rectangle())
        .zIndex(20)
    }

    private var connectionStatusTitle: LocalizedStringKey {
        switch manager.phase {
        case .hosting:
            return "timer.battle.nearby.hosting"
        case .browsing:
            return "timer.battle.nearby.devices"
        case .connecting:
            return "timer.battle.nearby.connecting"
        default:
            return "timer.battle.nearby.title"
        }
    }

    private var connectionStatusSubtitle: LocalizedStringKey {
        switch manager.phase {
        case .hosting:
            return "timer.battle.nearby.hosting_subtitle"
        case .connecting:
            return "timer.battle.nearby.connecting_subtitle"
        default:
            return "timer.battle.nearby.subtitle"
        }
    }

    private func pressLocalTimer() {
        guard canPlay, !isLocalRunning, localFinishedTime == nil, !isLocalPressing else { return }
        isLocalPressing = true
        manager.act(.ready)
    }

    private func releaseLocalTimer() {
        if isLocalRunning { stopLocalTimer(); return }
        guard isLocalPressing, localFinishedTime == nil else { return }
        isLocalPressing = false
        guard canPlay, !waitingForHostScramble else { manager.act(.unready); return }
        localElapsed = 0
        localStartDate = EventAttemptClock.now()
        isLocalRunning = true
        manager.act(.start)
        startDisplayTimerIfNeeded()
    }

    private func stopLocalTimer() {
        guard isLocalRunning else { return }
        if let start = localStartDate { localElapsed = EventAttemptClock.now() - start }
        localFinishedTime = localElapsed
        invalidateTimer()
        manager.act(.finish, seconds: localElapsed)
    }

    private func startDisplayTimerIfNeeded() {
        guard displayTimer == nil else { return }
        let timer = Timer.scheduledTimer(withTimeInterval: 0.01, repeats: true) { _ in
            if let localStartDate, isLocalRunning {
                localElapsed = EventAttemptClock.now() - localStartDate
            }
            if !isLocalRunning {
                displayTimer?.invalidate()
                displayTimer = nil
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        displayTimer = timer
    }

    private func invalidateTimer() {
        displayTimer?.invalidate()
        displayTimer = nil
        localStartDate = nil
        isLocalRunning = false
        isLocalPressing = false
        isTouchActive = false
    }

    private func startNewHostRound() {
        guard let key = nextRoundKey, !waitingForHostScramble, !isLocalRunning,
              manager.room?.canAdvance == true else { return }
        if manager.room?.round?.locked == false, !manager.lockRound() { return }
        scrambleGenerationFailed = false
        if let prepared = nextRound.consume(key: key) {
            publishHostRound(scramble: prepared, key: key)
        } else {
            waitingForHostScramble = true
            prepareNextHostRound()
        }
    }

    private var nextRoundKey: NearbyRoundPreparation.Key? {
        NearbyRoundPreparation.Key.forHost(isHost && manager.phase == .connected,
            connection: manager.connectionID, priorRound: roundID, event: selectedEvent)
    }

    private func prepareNextHostRound() {
        guard let key = nextRoundKey, let request = nextRound.begin(key: key) else { return }
        nextRoundPermit?.cancel()
        let work = TimerScrambleWorkPermit()
        nextRoundPermit = work
        let context = TimerScrambleGenerationContext(sessionID: key.connection, event: key.event,
            multiBlindCount: 1, unavailableMessage: "")
        TimerScrambleGenerator.generate(for: context, reason: "nearby-next-round", permit: work) { payload in
            guard nextRoundPermit === work, nextRoundKey == key else { return }
            nextRoundPermit = nil
            guard nextRound.finish(request, scramble: payload.primaryScramble) else { return }
            if payload.primaryScramble.isEmpty {
                if waitingForHostScramble { scrambleGenerationFailed = true }
                waitingForHostScramble = false
            } else if waitingForHostScramble, let prepared = nextRound.consume(key: key) {
                publishHostRound(scramble: prepared, key: key)
            }
        }
    }

    private func publishHostRound(scramble prepared: String, key: NearbyRoundPreparation.Key) {
        guard nextRoundKey == key else { return }
        guard manager.startRound(id: UUID().uuidString, event: key.event.rawValue, scramble: prepared) else { return }
        invalidateNextRound()
        resetRoundTimes()
        prepareNextHostRound()
    }

    private func invalidateNextRound() {
        nextRoundPermit?.cancel()
        nextRoundPermit = nil
        nextRound = NearbyRoundPreparation()
        waitingForHostScramble = false
        scrambleGenerationFailed = false
    }

    private func resetRoundState() {
        invalidateNextRound()
        resetRoundTimes()
    }

    private func synchronizeConnection() {
        guard manager.connectionID != activeConnectionID else { return }
        activeConnectionID = manager.connectionID
        resetRoundState()
    }

    private func resetRoundTimes() {
        invalidateTimer()
        localElapsed = 0
        localFinishedTime = nil
    }
}

private extension String {
    var localized: String {
        NSLocalizedString(self, comment: "")
    }
}
#endif
