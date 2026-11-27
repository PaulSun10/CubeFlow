#if os(iOS)
import SwiftUI
import UIKit

@MainActor final class FMCFooterScrollEdge {
    private weak var source: UIView?
    private weak var scrollView: UIScrollView?
    private weak var footer: UIView?

    @available(iOS 26.0, *)
    func attachFooter(to view: UIView) {
        let interaction = UIScrollEdgeElementContainerInteraction()
        interaction.edge = .bottom
        view.addInteraction(interaction)
        footer = view
        synchronizeFooter()
    }

    @available(iOS 26.0, *)
    func updateSource(_ view: UIView) {
        if view.window == nil, source !== view { return }
        var ancestor = view.superview
        while ancestor != nil, !(ancestor is UIScrollView) { ancestor = ancestor?.superview }
        let next = view.window != nil ? ancestor as? UIScrollView : nil
        source = next != nil ? view : nil
        if scrollView === next { return }
        scrollView = next
        next?.bottomEdgeEffect.style = .soft
        synchronizeFooter()
    }

    @available(iOS 26.0, *)
    private func synchronizeFooter() {
        guard let footer,
              let interaction = footer.interactions.first(where: { $0 is UIScrollEdgeElementContainerInteraction })
                as? UIScrollEdgeElementContainerInteraction else { return }
        interaction.scrollView = scrollView
        #if DEBUG && targetEnvironment(simulator)
        if ProcessInfo.processInfo.environment["CUBEFLOW_FMC_VISUAL_FIXTURE"] == "1" {
            (footer.subviews.first as? UIButton)?.accessibilityValue =
                interaction.scrollView == nil ? nil : "Native bottom edge"
        }
        #endif
    }
}

@available(iOS 26.0, *)
private struct FMCScrollSource: UIViewRepresentable {
    let edge: FMCFooterScrollEdge

    func makeUIView(context: Context) -> Marker {
        let marker = Marker()
        marker.edge = edge
        marker.isUserInteractionEnabled = false
        return marker
    }

    func updateUIView(_ marker: Marker, context: Context) { edge.updateSource(marker) }

    final class Marker: UIView {
        weak var edge: FMCFooterScrollEdge?

        override func didMoveToWindow() {
            super.didMoveToWindow()
            edge?.updateSource(self)
        }
    }
}

private enum FMCMoveKeyMetrics {
    static let spacing: CGFloat = 4
    static let height: CGFloat = 44

    static func width(in availableWidth: CGFloat, columns: Int) -> CGFloat {
        max(0, availableWidth - CGFloat(columns - 1) * spacing) / CGFloat(columns)
    }
}

private struct FMCMoveKey<Content: View>: View {
    var foreground: HierarchicalShapeStyle = .primary
    @ViewBuilder let content: () -> Content

    var body: some View {
        content()
            .font(.subheadline.monospaced())
            .foregroundStyle(foreground)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .frame(maxWidth: .infinity, minHeight: FMCMoveKeyMetrics.height)
            .contentShape(Rectangle())
            .compatibleGlass(in: Capsule())
    }
}

private struct LegacyFMCBackspace: UIViewRepresentable {
    let enabled: Bool
    let delete: () -> Bool

    func makeUIView(context: Context) -> Control {
        let control = Control()
        control.isAccessibilityElement = true
        control.accessibilityIdentifier = "event-attempt-backspace"
        return control
    }

    func updateUIView(_ control: Control, context: Context) {
        control.delete = delete
        control.isEnabled = enabled
        control.accessibilityTraits = enabled ? .button : [.button, .notEnabled]
        control.accessibilityLabel = currentAppLocalizedString("common.delete")
        if !enabled { control.stopRepeating() }
    }

    static func dismantleUIView(_ control: Control, coordinator: ()) {
        control.stopRepeating()
        control.delete = nil
    }

    final class Control: UIControl {
        var delete: (() -> Bool)?
        private var repeatTask: Task<Void, Never>?
        private var didRepeat = false

        override func beginTracking(_ touch: UITouch, with event: UIEvent?) -> Bool {
            guard isEnabled else { return false }
            stopRepeating()
            didRepeat = false
            repeatTask = Task { [weak self] in
                do {
                    try await Task.sleep(nanoseconds: 450_000_000)
                    while !Task.isCancelled {
                        guard self?.repeatOnce() == true else { return }
                        try await Task.sleep(nanoseconds: 90_000_000)
                    }
                } catch {}
            }
            return true
        }

        private func repeatOnce() -> Bool {
            guard isEnabled, isTracking, window != nil else { return false }
            didRepeat = true
            return delete?() == true
        }

        override func continueTracking(_ touch: UITouch, with event: UIEvent?) -> Bool {
            guard bounds.contains(touch.location(in: self)) else {
                stopRepeating()
                return false
            }
            return isEnabled
        }

        override func endTracking(_ touch: UITouch?, with event: UIEvent?) {
            stopRepeating()
            if isEnabled, !didRepeat, let touch, bounds.contains(touch.location(in: self)) { _ = delete?() }
        }

        override func cancelTracking(with event: UIEvent?) { stopRepeating() }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            if window == nil { stopRepeating() }
        }

        override func accessibilityActivate() -> Bool { isEnabled && delete?() == true }

        func stopRepeating() {
            repeatTask?.cancel()
            repeatTask = nil
        }
    }
}

struct EventAttemptView: View {
    let seed: [String]
    let onResultPresentationChange: (Bool) -> Void
    let onSave: (EventAttempt) -> Bool
    let onClose: () -> Void

    private enum Keyboard: String, CaseIterable {
        case face, wide, rotation
        var bases: [String] {
            switch self {
            case .face: ["U", "R", "F", "D", "L", "B"]
            case .wide: ["Uw", "Rw", "Fw", "Dw", "Lw", "Bw"]
            case .rotation: ["x", "y", "z"]
            }
        }
    }

    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var draft: EventAttemptCheckpoint
    @State private var batch: [String]
    @State private var permit: TimerScrambleWorkPermit?
    @State private var showError = false
    @State private var confirmExit = false
    @State private var showWarning = false
    @State private var notes = false
    @State private var fmcStartVisualsRevealed: Bool
    @FocusState private var notesEditorFocused: Bool
    @State private var moveFeedback: UIImpactFeedbackGenerator?
    @State private var fmcScrollEdge = FMCFooterScrollEdge()
    @State private var fmcFooterHeight: CGFloat = AttemptPrimaryButton.modernMinimumHeight
    @Namespace private var notesGeometry
    private let store = EventAttemptCheckpointStore.shared

    init(initial: EventAttemptCheckpointStore.Restored, seed: [String],
         animateFMCStart: Bool = false, onResultPresentationChange: @escaping (Bool) -> Void,
         onSave: @escaping (EventAttempt) -> Bool, onClose: @escaping () -> Void) {
        self.seed = seed
        self.onResultPresentationChange = onResultPresentationChange
        self.onSave = onSave
        self.onClose = onClose
        _draft = State(initialValue: initial.draft)
        _batch = State(initialValue: initial.scrambles)
        _fmcStartVisualsRevealed = State(initialValue: !animateFMCStart)
    }

    private var solution: [String] { draft.solution }
    private var cursor: Int { draft.cursor }
    private var keyboard: Keyboard { Keyboard(rawValue: draft.keyboard) ?? .face }
    private var isFMC: Bool { draft.isFMC }

    var body: some View {
        eventAttemptChrome
        .alert(currentAppLocalizedString("event_attempt.discard"), isPresented: $confirmExit) {
            Button(currentAppLocalizedString("event_attempt.discard"), role: .destructive, action: discard)
            Button(currentAppLocalizedString("event_attempt.continue"), role: .cancel) {}
        }
        .alert(currentAppLocalizedString("event_attempt.unavailable"), isPresented: $showError) {
            Button(currentAppLocalizedString("common.done"), role: .cancel) {}
        }
        .interactiveDismissDisabled()
        .task {
            tick()
            if draft.phase == .generating { requestBatch() }
            if isFMC && draft.phase == .active && !draft.isPaused && draft.notesOpen { notes = true }
        }
        .task {
            guard !fmcStartVisualsRevealed else { return }
            await Task.yield()
            guard !Task.isCancelled else { return }
            fmcStartVisualsRevealed = true
        }
        .task(id: draft.phase == .active && !draft.isPaused ? draft.id : nil) {
            while !Task.isCancelled && draft.phase == .active && !draft.isPaused {
                let elapsed = draft.elapsed(at: .now())
                let next = isFMC && !draft.warningIssued ? 3300.0 : draft.limit
                let remaining = max(0, next - elapsed)
                do { try await Task.sleep(nanoseconds: UInt64(remaining * 1_000_000_000)) }
                catch { return }
                guard !Task.isCancelled else { return }
                if !tick() { return }
            }
        }
        .onChange(of: scenePhase) { phase in
            if phase == .active { tick() }
            else if draft.phase == .active { _ = edit { $0.recordTiming(at: .now()) } }
        }
        .onDisappear {
            permit?.cancel()
            permit = nil
        }
    }

    private var attemptSurface: some View {
        VStack(spacing: 8) {
            if !isFMC {
                HStack {
                    Spacer()
                    Button { confirmExit = true } label: {
                        SolveDetailCloseSymbol()
                            .frame(width: 44, height: 44)
                            .contentShape(Circle()).compatibleGlass(in: Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(currentAppLocalizedString("event_attempt.discard"))
                    .accessibilityIdentifier("event-attempt-discard")
                }
                .padding(.horizontal, 16)
            }
            if isFMC { fmcScrollWorkspace } else { attemptScroll }
        }
        .allowsHitTesting(!notes)
        .accessibilityHidden(notes)
        .background(isFMC ? Color.clear : Color(uiColor: .systemBackground))
    }

    private var attemptScroll: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if isFMC {
                    Group {
                        if draft.phase == .result { content.transition(.opacity) }
                        else { content.transition(.opacity) }
                    }
                    .animation(fmcFade, value: draft.phase == .result)
                    .opacity(fmcStartVisualsRevealed || reduceMotion ? 1 : 0)
                    .animation(fmcFade, value: fmcStartVisualsRevealed)
                } else {
                    content
                }
            }
                .frame(maxWidth: 660)
                .padding(.horizontal, 16)
                .padding(.bottom, 16 + footerScrollClearance)
                .frame(maxWidth: .infinity)
                .background {
                    if #available(iOS 26.0, *), isFMC, draft.phase == .result {
                        FMCScrollSource(edge: fmcScrollEdge).accessibilityHidden(true)
                    }
                }
        }
        .accessibilityIdentifier(isFMC ? "fmc-editor-scroll" : "event-attempt-scroll")
    }

    private var footerScrollClearance: CGFloat {
        if #available(iOS 26.0, *), isFMC, draft.phase != .active { return fmcFooterHeight }
        return 0
    }

    private var fmcFade: Animation? { reduceMotion ? nil : FMCWorkspaceMotion.fade }
    private let fmcKeyboardRowSpacing: CGFloat = 12

    private var fmcFixedKeyboard: some View {
        VStack(spacing: fmcKeyboardRowSpacing) {
            moveKeyboard
            fmcActionRow
        }
        .frame(maxWidth: 660)
        .padding(.horizontal, 16)
        .frame(maxWidth: .infinity)
        .disabled(draft.isPaused)
        .opacity(draft.isPaused ? 0.38 : 1)
        .animation(fmcFade, value: draft.isPaused)
        .opacity(fmcStartVisualsRevealed || reduceMotion ? 1 : 0)
        .animation(fmcFade, value: fmcStartVisualsRevealed)
    }

    @ViewBuilder private var fmcScrollWorkspace: some View {
        if #available(iOS 26.0, *) {
            attemptScroll
                .scrollEdgeEffectStyle(.soft, for: .top)
                .scrollEdgeEffectStyle(.soft, for: .bottom)
                .scrollEdgeEffectHidden(false, for: .bottom)
                .safeAreaBar(edge: .top, spacing: 0) {
                    if draft.phase != .result { fmcFixedHeader }
                }
                .safeAreaBar(edge: .bottom, spacing: 0) {
                    if draft.phase == .active {
                        fmcFixedKeyboard.padding(.bottom, fmcFooterHeight + fmcKeyboardRowSpacing)
                    }
                }
        } else {
            VStack(spacing: 0) {
                if draft.phase != .result {
                    fmcFixedHeader.background(.regularMaterial)
                }
                attemptScroll
                if draft.phase == .active {
                    fmcFixedKeyboard.padding(.bottom, fmcKeyboardRowSpacing).background(.regularMaterial)
                }
                fmcPrimaryAction
            }
        }
    }

    private var fmcFixedHeader: some View {
        FMCWorkspaceTop {
            HStack(spacing: 8) {
                Spacer()
                if draft.phase == .active {
                    fmcHeaderButton(draft.isPaused ? "play.fill" : "pause.fill",
                                    label: draft.isPaused ? "event_attempt.resume" : "event_attempt.pause",
                                    identifier: "event-attempt-pause-resume") {
                        _ = edit { $0.togglePause(at: .now()) }
                    }
                }
                fmcHeaderButton("xmark", label: "event_attempt.discard", identifier: "event-attempt-discard") {
                    confirmExit = true
                }
            }
            .padding(.horizontal, TimerArrangementLayout.timerContentHorizontalInset)
            .padding(.top, TimerArrangementLayout.topControlsTopInset)
        } header: {
            TimelineView(.periodic(from: .now, by: 1)) { _ in
                FMCAttemptHeader(scramble: batch.first,
                    countdown: draft.phase == .expired ? 0 : draft.limit - draft.elapsed(at: .now()),
                    concealed: false, revealProgress: fmcStartVisualsRevealed || reduceMotion ? 1 : 0)
                    .animation(fmcFade, value: fmcStartVisualsRevealed)
            }
            .accessibilityHidden(notes)
            .allowsHitTesting(!notes)
        }
    }

    private func fmcHeaderButton(_ image: String, label: String, identifier: String,
                                 action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: image)
                .font(.body.weight(.medium))
                .frame(width: 44, height: 44)
                .contentShape(Circle())
                .compatibleGlass(in: Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(currentAppLocalizedString(label))
        .accessibilityIdentifier(identifier)
    }

    @ViewBuilder private var eventAttemptChrome: some View {
        if !isFMC {
            attemptSurface
        } else if #available(iOS 26.0, *) {
            layeredFMCWorkspace.toolbar {
                if draft.phase == .result { modernFMCToolbar }
            }
        } else if draft.phase == .result {
            attemptSurface.overlay { if notes { notesOverlay } }
                .toolbar { legacyFMCToolbar }
        } else {
            attemptSurface.overlay { if notes { notesOverlay } }
        }
    }

    @available(iOS 26.0, *)
    private var layeredFMCWorkspace: some View {
        ZStack(alignment: .bottom) {
            attemptSurface
            // Keep the spring on the Notes surface and dimmer, not the obscured workspace.
            .transaction(value: notes) { $0.animation = nil }
            .overlay {
                ZStack {
                    if notes {
                        Color.black.opacity(0.34)
                            .ignoresSafeArea()
                            .onTapGesture(perform: closeNotes)
                            .accessibilityHidden(true)
                            .transition(.opacity)
                    }
                }
                .allowsHitTesting(notes)
            }
            .ignoresSafeArea(.keyboard, edges: .bottom)
            .overlayPreferenceValue(AttemptNotesButtonBounds.self) { origin in
                interactiveNotesCard(origin: origin)
            }
            .zIndex(1)
            // Keep the native footer beside the scroll workspace, outside
            // the Notes preference overlay and its Glass compositor.
            fmcPrimaryAction
                .onGeometryChange(for: CGFloat.self, of: { $0.size.height }) {
                    if $0 > 0 { fmcFooterHeight = $0 }
                }
                .frame(maxHeight: .infinity, alignment: .bottom)
                .ignoresSafeArea(.keyboard, edges: .bottom)
                .zIndex(notes ? 0 : 2)
        }
    }

    @available(iOS 26.0, *)
    @ToolbarContentBuilder private var modernFMCToolbar: some ToolbarContent {
        closeToolbarItem
        if !notes, let result = attemptResult {
            FMCResultToolbarActions(attempt: result, hidden: false).separated
        }
    }

    @ToolbarContentBuilder private var legacyFMCToolbar: some ToolbarContent {
        closeToolbarItem
        ToolbarItem(placement: .topBarLeading) {
            if !notes, let result = attemptResult {
                StatisticsTextCopyButton(makeReport: { result.shareText() })
            }
        }
        ToolbarItem(placement: .topBarLeading) {
            if !notes, let result = attemptResult {
                StatisticsImageShareButton(card: StatisticsShareCard(attempt: result))
            }
        }
    }

    private var closeToolbarItem: some ToolbarContent {
        ToolbarItem(placement: .topBarTrailing) {
            if !notes {
                Button { confirmExit = true } label: { SolveDetailCloseSymbol() }
                    .accessibilityLabel(currentAppLocalizedString("event_attempt.discard"))
                    .accessibilityIdentifier("event-attempt-discard")
            }
        }
    }

    private var countdown: some View {
        TimelineView(.periodic(from: .now, by: 1)) { _ in
            let remaining = draft.phase == .active ? draft.limit - draft.elapsed(at: .now()) : 0
                Text(EventAttemptClock.countdownText(remaining))
                .font(.system(size: 42, weight: .semibold, design: .monospaced))
                .frame(maxWidth: .infinity)
                .accessibilityLabel(currentAppLocalizedString("event_attempt.time_remaining"))
                .accessibilityValue(EventAttemptClock.countdownText(remaining))
        }
    }

    @available(iOS 26.0, *)
    private func interactiveNotesCard(origin: Anchor<CGRect>?) -> some View {
        GeometryReader { proxy in
            let capsule = notes ? .zero : (origin.map { proxy[$0] } ?? .zero)
            let size = CGSize(width: min(620, max(0, proxy.size.width - 24)),
                              height: min(540, max(0, proxy.size.height - 24)))
            let card = CGRect(x: (proxy.size.width - size.width) / 2,
                              y: (proxy.size.height - size.height) / 2,
                              width: size.width, height: size.height)
            let visible = notes || (!capsule.isEmpty && capsule.maxY > 0 && capsule.minY < proxy.size.height)
            let readOnly = draft.phase == .result
            let enabled = readOnly || !draft.isPaused
            FMCInteractiveNotesGlass(rect: notes ? card : capsule, presented: notes, visible: visible,
                                     enabled: enabled, readOnly: readOnly, showsWarning: showWarning,
                                     text: notesDraftText, open: openNotes, close: closeNotes)
                .frame(width: proxy.size.width, height: proxy.size.height)
                .opacity(visible ? (notes || enabled ? 1 : 0.38) : 0)
                .opacity(notes || fmcStartVisualsRevealed || reduceMotion ? 1 : 0)
                .animation(fmcFade, value: fmcStartVisualsRevealed)
                .animation(reduceMotion ? nil : FMCNotesMotion.spring, value: notes)
        }
    }

    private var notesDraftText: Binding<String> {
        Binding(get: { draft.scratchpad }, set: { text in
            if editable() { _ = edit { $0.scratchpad = text } }
        })
    }

    private var notesOverlay: some View {
        AttemptNotesCard(namespace: notesGeometry, close: closeNotes, workspaceNotes: true,
                         dismissKeyboard: notesEditorFocused ? { notesEditorFocused = false } : nil) {
            if draft.phase == .result {
                AttemptReadOnlyNotes(text: draft.scratchpad)
            } else {
                VStack(alignment: .leading, spacing: 10) {
                    if showWarning {
                        Label(currentAppLocalizedString("event_attempt.five_minutes"), systemImage: "clock")
                            .foregroundStyle(.orange)
                    }
                    AttemptNotesEditor(text: notesDraftText)
                    .focused($notesEditorFocused)
                    .accessibilityLabel(currentAppLocalizedString("event_attempt.scratchpad"))
                    .accessibilityIdentifier("event-attempt-notes-editor")
                }
            }
        }
    }

    private func closeNotes() {
        if draft.phase == .result || edit({ $0.notesOpen = false }) {
            notesEditorFocused = false
            withAnimation(reduceMotion ? nil : FMCNotesMotion.spring) { notes = false }
        }
    }

    private func openNotes() {
        if draft.phase == .result || (editable() && edit({ $0.notesOpen = true })) {
            withAnimation(reduceMotion ? nil : FMCNotesMotion.spring) { notes = true }
        }
    }

    @ViewBuilder private var content: some View {
        switch draft.phase {
        case .setup:
            Stepper(value: Binding(get: { draft.count }, set: { count in _ = edit { $0.count = count } }),
                    in: EventAttemptClock.multiBlindCounts) {
                LabeledAttemptValue(label: "event_attempt.cubes", value: NumeralPresentation.formatInteger(draft.count))
            }
            LabeledAttemptValue(label: "event_attempt.time_limit", value: timeText(draft.limit))
            Button(currentAppLocalizedString("event_attempt.start_scrambling"), action: requestBatch)
                .buttonStyle(.borderedProminent)
        case .generating:
            ProgressView(currentAppLocalizedString("event_attempt.generating"))
        case .scrambling:
            Button(currentAppLocalizedString("event_attempt.start_memo")) {
                _ = edit { $0.start = .now(); $0.phase = .active }
            }
            .buttonStyle(.borderedProminent)
            if draft.exposesPreparationList { AttemptScrambleList(scrambles: batch) }
        case .active:
            if isFMC {
                if showWarning {
                    Label(currentAppLocalizedString("event_attempt.five_minutes"), systemImage: "clock")
                        .foregroundStyle(.orange)
                }
                solutionSheet
                .disabled(draft.isPaused)
                .opacity(draft.isPaused ? 0.38 : 1)
                .animation(fmcFade, value: draft.isPaused)
            } else {
                countdown
                Text(currentAppLocalizedString(draft.memo == nil ? "event_attempt.memorizing" : "event_attempt.executing"))
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                Button(currentAppLocalizedString("event_attempt.finish"), action: submit)
                    .buttonStyle(.borderedProminent)
                if draft.memo == nil {
                    Button(currentAppLocalizedString("event_attempt.mark_execution")) {
                        if editable() { _ = edit { $0.memo = $0.elapsed(at: .now()) } }
                    }
                    .buttonStyle(.bordered)
                }
            }
        case .expired:
            Text(currentAppLocalizedString("event_attempt.time_limit_reached"))
            solutionSheet.disabled(true)
        case .entry:
            if let result = attemptResult { AttemptResultSummary(attempt: result, showScrambles: false) }
            Slider(value: Binding(get: { Double(draft.solved) }, set: { value in
                _ = edit { $0.solved = Int(value); $0.penalties = min($0.penalties, $0.solved) }
            }), in: 0...Double(batch.count), step: 1) {
                Text(currentAppLocalizedString("event_attempt.solved_cubes"))
            }
            .accessibilityValue(NumeralPresentation.formatInteger(draft.solved))
            Stepper(value: Binding(get: { draft.penalties }, set: { value in _ = edit { $0.penalties = value } }),
                    in: 0...draft.solved) {
                LabeledAttemptValue(label: "event_attempt.time_penalties", value: NumeralPresentation.formatInteger(draft.penalties))
            }
            .disabled(draft.solved == 0)
            Button(currentAppLocalizedString("common.done")) { _ = edit { $0.phase = .result } }
                .buttonStyle(.borderedProminent)
        case .result:
            if let result = attemptResult {
                if isFMC {
                    FMCAttemptResultContent(attempt: result, notesOpen: notes, notesGeometry: notesGeometry,
                                            workspaceNotes: true, openNotes: openNotes)
                } else {
                    HStack(spacing: 12) {
                        StatisticsTextCopyButton(makeReport: { result.shareText() })
                        StatisticsImageShareButton(card: StatisticsShareCard(attempt: result))
                    }
                    AttemptResultSummary(attempt: result, showScrambles: false)
                    Button(currentAppLocalizedString("event_attempt.save")) { save(result) }
                        .compatibleProminentButtonFromIOS16(tint: .accentColor)
                }
            }
        }
    }

    private func save(_ result: EventAttempt) {
        if (try? store.canSave(draft)) == true, onSave(result) { onClose() }
        else { showError = true }
    }

    @ViewBuilder private var fmcPrimaryAction: some View {
        if draft.phase == .active || draft.phase == .expired || draft.phase == .result {
            let isSave = draft.phase == .result
            AttemptPrimaryButton(title: currentAppLocalizedString(isSave ? "event_attempt.save" : "event_attempt.submit"),
                                 identifier: isSave ? "event-attempt-save" : "event-attempt-submit",
                                 scrollEdge: isSave ? fmcScrollEdge : nil) {
                guard !notes else { return }
                if isSave, let result = attemptResult { save(result) }
                else { submit() }
            }
            .id(isSave)
            .transition(.opacity)
            .animation(fmcFade, value: isSave)
            .opacity(fmcStartVisualsRevealed || reduceMotion ? 1 : 0)
            .animation(fmcFade, value: fmcStartVisualsRevealed)
            .allowsHitTesting(!notes)
            .accessibilityHidden(notes)
            .padding(.horizontal, 16)
        }
    }

    private var solutionSheet: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(minimum: 12), spacing: 2), count: 10), spacing: 4) {
            ForEach(0..<FewestMovesValidation.maximumEntries, id: \.self) { index in
                let move = solution.indices.contains(index) ? solution[index] : ""
                Button {
                    guard editable() else { return }
                    edit { $0.cursor = min(index, solution.count) }
                } label: {
                    Text(move.isEmpty ? " " : move)
                        .font(.caption2.monospaced())
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .frame(maxWidth: .infinity, minHeight: 35)
                        .background(index == cursor ? Color.accentColor.opacity(0.24) : Color.secondary.opacity(0.10),
                                    in: RoundedRectangle(cornerRadius: 4))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(verbatim: "\(index + 1). \(move)"))
                .accessibilityAddTraits(index == cursor ? .isSelected : [])
            }
        }
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityLabel(currentAppLocalizedString("event_attempt.solution"))
    }

    @ViewBuilder private var moveKeyboard: some View {
        if #available(iOS 26.0, *) {
            GlassEffectContainer(spacing: 0) { moveKeyboardContent }
        } else {
            moveKeyboardContent
        }
    }

    private var moveKeyboardContent: some View {
        VStack(spacing: 8) {
            Picker(currentAppLocalizedString("event_attempt.move_type"), selection: Binding(get: { keyboard }, set: { value in
                if value != keyboard, editable(), edit({ $0.keyboard = value.rawValue }) { tapFeedback() }
            })) {
                ForEach(Keyboard.allCases, id: \.self) { category in
                    Text(currentAppLocalizedString("event_attempt.keyboard.\(category.rawValue)")).tag(category)
                }
            }
            .pickerStyle(.segmented)
            ForEach(["", "'", "2"], id: \.self) { suffix in
                HStack(spacing: FMCMoveKeyMetrics.spacing) {
                    ForEach(keyboard.bases, id: \.self) { base in
                        let move = base + suffix
                        Button { insert(move) } label: {
                            FMCMoveKey { Text(verbatim: move) }
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("event-attempt-key-" + move)
                        .disabled(solution.count == FewestMovesValidation.maximumEntries)
                    }
                }
                .environment(\.layoutDirection, .leftToRight)
                .controlSize(.small)
            }
        }
    }

    private var fmcActionRow: some View {
        GeometryReader { proxy in
            HStack(spacing: FMCMoveKeyMetrics.spacing) {
                FMCNotesTrigger(presented: notes, namespace: notesGeometry, hasText: !draft.scratchpad.isEmpty,
                                workspaceNotes: true, action: openNotes)
                Spacer(minLength: 0)
                Text("\(solution.count)/\(FewestMovesValidation.maximumEntries)")
                    .font(.footnote.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .accessibilityIdentifier("fmc-entry-count")
                backspaceLayer.frame(width: FMCMoveKeyMetrics.width(in: proxy.size.width, columns: keyboard.bases.count))
            }
        }
        .frame(height: FMCMoveKeyMetrics.height)
    }

    private var canDeleteMove: Bool {
        scenePhase == .active && draft.phase == .active && !draft.isPaused && cursor > 0
    }

    @ViewBuilder private var backspaceLayer: some View {
        // The Backspace surface must not be promoted into the Notes morph layer.
        if #available(iOS 26.0, *) {
            GlassEffectContainer(spacing: 0) { backspace }
        } else {
            backspace
        }
    }

    @ViewBuilder private var backspace: some View {
        if #available(iOS 17.0, *) {
            Button { _ = deletePreviousMove() } label: {
                backspaceLabel
            }
            .buttonStyle(.plain)
            .buttonRepeatBehavior(.enabled)
            .accessibilityLabel(currentAppLocalizedString("common.delete"))
            .accessibilityIdentifier("event-attempt-backspace")
            .disabled(!canDeleteMove)
        } else {
            backspaceLabel
                .accessibilityHidden(true)
                .overlay { LegacyFMCBackspace(enabled: canDeleteMove, delete: deletePreviousMove) }
        }
    }

    private var backspaceLabel: some View {
        FMCMoveKey(foreground: cursor > 0 ? .primary : .secondary) {
            Image(systemName: "delete.left").offset(x: -1)
        }
    }

    private func deletePreviousMove() -> Bool {
        guard !notes, canDeleteMove, editable() else { return false }
        guard edit({ $0.solution.remove(at: $0.cursor - 1); $0.cursor -= 1 }) else { return false }
        tapFeedback()
        return true
    }

    private var attemptResult: EventAttempt? {
        guard let start = draft.start, let elapsed = draft.elapsed else { return nil }
        let outcome = isFMC
            ? FewestMovesValidation.evaluate(scramble: batch.first ?? "", solution: solution)
            : .multiBlind(solved: draft.solved, memo: draft.memo)
        return .init(id: draft.id, scrambles: batch, startedAt: start.wall, elapsed: elapsed,
            reachedLimit: elapsed >= draft.limit, outcome: outcome,
            timePenalties: isFMC ? nil : draft.penalties, scratchpad: isFMC ? draft.scratchpad : nil,
            pausedDuration: draft.accumulatedPausedTime)
    }

    @discardableResult
    private func edit(attaching scrambles: [String]? = nil, _ change: (inout EventAttemptCheckpoint) -> Void) -> Bool {
        var next = draft
        change(&next)
        guard next != draft || scrambles != nil else { return true }
        next.recordTiming(at: .now())
        do {
            let saved = try store.update(next, attaching: scrambles)
            let resultPresentationChanged = (draft.phase == .result) != (saved.phase == .result)
            if let scrambles { batch = scrambles }
            if reduceMotion { draft = saved }
            else if !isFMC && draft.phase != saved.phase { withAnimation(.easeInOut(duration: 0.18)) { draft = saved } }
            else { draft = saved }
            if isFMC, resultPresentationChanged { onResultPresentationChange(saved.phase == .result) }
            return true
        } catch { showError = true; return false }
    }

    @discardableResult
    private func tick() -> Bool {
        guard draft.phase == .active else { return false }
        let now = EventAttemptCheckpoint.Anchor.now()
        var next = draft
        next.reconcile(at: now)
        let warn = next.consumeFMCWarning(at: now)
        if next != draft {
            guard edit({ $0 = next }) else { return false }
            if warn {
                showWarning = true
                UIAccessibility.post(notification: .announcement, argument: currentAppLocalizedString("event_attempt.five_minutes"))
            }
            if draft.phase != .active { notes = false }
        }
        return true
    }

    private func editable() -> Bool {
        tick() && draft.phase == .active && !draft.isPaused
    }

    private func submit() {
        if draft.phase == .active { tick() }
        guard draft.phase == .active || draft.phase == .expired else { return }
        switch draft.submission {
        case .discardEmpty: discard()
        case .confirmDiscardNotes: confirmExit = true
        case .record: _ = edit { $0.finish(at: .now()) }
        }
    }

    private func tapFeedback() {
        let generator = moveFeedback ?? UIImpactFeedbackGenerator(style: .medium)
        if moveFeedback == nil { moveFeedback = generator }
        generator.impactOccurred()
        generator.prepare()
    }

    private func insert(_ move: String) {
        guard editable(), solution.count < FewestMovesValidation.maximumEntries else { return }
        if edit({ $0.solution.insert(move, at: $0.cursor); $0.cursor += 1 }) { tapFeedback() }
    }

    private func requestBatch() {
        guard permit == nil, draft.phase == .setup || draft.phase == .generating else { return }
        if seed.count == draft.count, seed.allSatisfy({ !$0.isEmpty }) {
            _ = edit(attaching: seed) { $0.phase = .scrambling }
            return
        }
        guard edit({ $0.phase = .generating }) else { return }
        let work = TimerScrambleWorkPermit()
        permit = work
        let ctx = TimerScrambleGenerationContext(sessionID: draft.sessionID, event: .threeByThreeMBLD,
            multiBlindCount: draft.count, unavailableMessage: "")
        TimerScrambleGenerator.generate(for: ctx, reason: "multiblind-attempt", permit: work) { payload in
            guard permit === work, draft.phase == .generating else { return }
            permit = nil
            guard payload.scrambles.count == draft.count, payload.scrambles.allSatisfy({ !$0.isEmpty }) else {
                _ = edit { $0.phase = .setup }
                showError = true
                return
            }
            _ = edit(attaching: payload.scrambles) { $0.phase = .scrambling }
        }
    }

    private func discard() {
        do {
            try store.discard(id: draft.id)
            permit?.cancel()
            onClose()
        } catch { showError = true }
    }
}

struct FMCWorkspaceTop<Controls: View, Header: View>: View {
    @ViewBuilder let controls: () -> Controls
    @ViewBuilder let header: () -> Header

    var body: some View {
        VStack(spacing: 0) {
            controls()
                .frame(maxWidth: .infinity, minHeight: TimerArrangementLayout.topControlsMinimumHeight + 14,
                       alignment: .top)
            header().padding(.bottom, 8)
        }
    }
}

struct FMCAttemptHeader: View {
    let scramble: String?
    let countdown: Double
    let concealed: Bool
    var revealProgress: CGFloat = 1

    var body: some View {
        VStack(spacing: 8) {
            Text(EventAttemptClock.countdownText(countdown))
                .font(.system(size: 42, weight: .semibold, design: .monospaced))
                .accessibilityLabel(currentAppLocalizedString("event_attempt.time_remaining"))
                .accessibilityValue(EventAttemptClock.countdownText(countdown))
                .accessibilityIdentifier("fmc-countdown")
            if let scramble {
                Text(scramble)
                    .font(.body.monospaced())
                    .multilineTextAlignment(.center)
                    .blur(radius: concealed ? 9 : 9 * (1 - revealProgress))
                    .accessibilityIdentifier("fmc-scramble")
                    .textSelection(.enabled)
                    .allowsHitTesting(!concealed)
                    .accessibilityHidden(concealed)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 20)
    }
}

struct AttemptResultSummary: View {
    let attempt: EventAttempt
    let showScrambles: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(attempt.summary())
                .font(.largeTitle.bold().monospacedDigit())
            Text(currentAppLocalizedString(attempt.isDNF ? "common.dnf" : "common.solved"))
                .font(.subheadline)
                .foregroundStyle(.secondary)
            LabeledAttemptValue(label: "event_attempt.total_time", value: timeText(attempt.elapsed))
            if attempt.reachedLimit {
                Text("event_attempt.time_limit_reached").foregroundStyle(.secondary)
            }
            switch attempt.outcome {
            case .fewestMoves(let solution, _, _):
                LabeledAttemptValue(label: "event_attempt.etm", value: NumeralPresentation.formatInteger(solution.count))
                LabeledAttemptValue(label: "event_attempt.rotations", value: NumeralPresentation.formatInteger(
                    solution.filter { $0.first.map { "xyz".contains($0) } == true }.count))
                Text("event_attempt.solution").font(.headline)
                Text(solution.joined(separator: " "))
                    .font(.body.monospaced())
                    .textSelection(.enabled)
                if let notes = attempt.scratchpad, !notes.isEmpty {
                    Text(currentAppLocalizedString("event_attempt.scratchpad")).font(.headline)
                    Text(notes).textSelection(.enabled)
                }
            case .multiBlind(let solved, let memo):
                let success = Double(solved) / Double(max(attempt.scrambles.count, 1))
                LabeledAttemptValue(label: "event_attempt.success", value: success.formatted(.percent.precision(.fractionLength(0))))
                LabeledAttemptValue(label: "event_attempt.unsolved", value: NumeralPresentation.formatInteger(attempt.scrambles.count - solved))
                LabeledAttemptValue(label: "event_attempt.points", value: NumeralPresentation.formatInteger(attempt.points ?? 0))
                if let penalties = attempt.timePenalties, penalties > 0 {
                    LabeledAttemptValue(label: "event_attempt.time_penalties", value: NumeralPresentation.formatInteger(penalties))
                }
                LabeledAttemptValue(label: "event_attempt.scored_time", value: timeText(attempt.officialMultiBlindTime))
                if let memo {
                    LabeledAttemptValue(label: "event_attempt.memo", value: timeText(memo))
                    LabeledAttemptValue(label: "event_attempt.execution", value: timeText(attempt.elapsed - memo))
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(tint, in: RoundedRectangle(cornerRadius: 16))
        if showScrambles {
            AttemptScrambleList(scrambles: attempt.scrambles)
        }
    }

    private var tint: Color {
        guard case .multiBlind(let solved, _) = attempt.outcome else { return Color.secondary.opacity(0.1) }
        let ratio = Double(solved) / Double(max(1, attempt.scrambles.count))
        return Color(hue: 0.45 * ratio, saturation: 0.76, brightness: 0.92).opacity(0.15)
    }
}

struct AttemptScrambleList: View {
    let scrambles: [String]
    var showsHeading = true

    var body: some View {
        LazyVStack(alignment: .leading, spacing: 10) {
            if showsHeading {
                Text(currentAppLocalizedString(scrambles.count == 1 ? "common.scramble" : "timer.mblind.sheet_title")).font(.headline)
            }
            ForEach(scrambles.indices, id: \.self) { index in
                Text(verbatim: "\(NumeralPresentation.formatInteger(index + 1)). \(scrambles[index])")
                    .font(.body.monospaced())
                    .textSelection(.enabled)
                    .accessibilityIdentifier("attempt-scramble-\(index + 1)")
            }
        }
    }
}

struct LabeledAttemptValue: View {
    let label: String
    let value: String

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(currentAppLocalizedString(label)).foregroundStyle(.secondary)
            Spacer(minLength: 8)
            Text(value).monospacedDigit()
        }
        .accessibilityElement(children: .combine)
    }
}

private func timeText(_ seconds: Double) -> String {
    SolveMetrics.formatTime(seconds, decimals: 0, numeralScope: .timer)
}
#endif
