#if os(iOS)
import SwiftUI
import UIKit

struct AttemptPrimaryButton: View {
    static let modernMinimumHeight: CGFloat = 58
    let title: String
    let identifier: String
    var scrollEdge: FMCFooterScrollEdge?
    let action: () -> Void

    var body: some View {
        if #available(iOS 26.0, *) {
            TimerNativeProminentAction(title: title, label: title, tint: UIColor(Color.accentColor),
                action: action, identifier: identifier, fillsWidth: true,
                minimumHeight: Self.modernMinimumHeight, scrollEdge: scrollEdge)
                .frame(maxWidth: .infinity, minHeight: Self.modernMinimumHeight)
        } else {
            Button(action: action) {
                Text(title).frame(maxWidth: .infinity, minHeight: 52)
            }
            .buttonStyle(.borderedProminent)
            .accessibilityIdentifier(identifier)
        }
    }
}

struct AttemptNotesContainer<Content: View>: View {
    @ViewBuilder let content: () -> Content
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        if #available(iOS 26.0, *), !reduceMotion {
            GlassEffectContainer(spacing: 0, content: content)
        } else {
            content()
        }
    }
}

private struct AttemptNotesShape: Shape {
    var cardFraction: CGFloat

    var animatableData: CGFloat {
        get { cardFraction }
        set { cardFraction = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let halfHeight = rect.height / 2
        let corner = halfHeight + (min(28, halfHeight) - halfHeight) * cardFraction
        return RoundedRectangle(cornerRadius: corner, style: .continuous).path(in: rect)
    }
}

private struct AttemptNotesChrome: ViewModifier {
    let namespace: Namespace.ID
    let editor: Bool
    var workspaceNotes = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private var shape: AttemptNotesShape { .init(cardFraction: editor ? 1 : 0) }
    private var tint: Color {
        if workspaceNotes && !editor { return Color(uiColor: .systemYellow) }
        return editor ? .yellow : Color(red: 0.66, green: 0.44, blue: 0.04)
    }

    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            let glass = Glass.regular.tint(editor ? tint.opacity(0.22) : tint).interactive()
            if workspaceNotes && editor {
                let outline = RoundedRectangle(cornerRadius: 28)
                matchedGlass(content.contentShape(.interaction, outline).glassEffect(glass, in: outline))
            } else if workspaceNotes {
                matchedGlass(content.glassEffect(glass, in: .capsule))
            } else {
                matchedGlass(content.glassEffect(glass, in: shape))
            }
        } else if reduceMotion {
            legacy(content)
        } else {
            legacy(content).matchedGeometryEffect(id: "fmc-notes", in: namespace)
        }
    }

    @available(iOS 26.0, *)
    @ViewBuilder private func matchedGlass<Surface: View>(_ surface: Surface) -> some View {
        if reduceMotion {
            surface
        } else {
            surface.glassEffectID("fmc-notes", in: namespace)
                .glassEffectTransition(.matchedGeometry)
        }
    }

    private func legacy(_ content: Content) -> some View {
        content.background {
            shape.fill(editor ? .thickMaterial : .regularMaterial)
                .overlay { shape.fill(tint.opacity(editor ? 0.07 : 0.25)) }
        }
    }
}

struct AttemptNotesButtonBounds: PreferenceKey {
    static var defaultValue: Anchor<CGRect>? { nil }

    static func reduce(value: inout Anchor<CGRect>?, nextValue: () -> Anchor<CGRect>?) {
        if let next = nextValue() { value = next }
    }
}

struct FMCNotesTrigger: View {
    let presented: Bool
    let namespace: Namespace.ID
    let hasText: Bool
    var workspaceNotes = false
    let action: () -> Void

    private var title: String { currentAppLocalizedString("event_attempt.notes") }
    private var icon: String { hasText ? "note.text.badge.plus" : "note.text" }
    var body: some View {
        if workspaceNotes {
            trigger.anchorPreference(key: AttemptNotesButtonBounds.self, value: .bounds) { $0 }
        } else {
            trigger
        }
    }

    @ViewBuilder private var trigger: some View {
        if #available(iOS 26.0, *), workspaceNotes {
            // The visible button and card live together above the scroll compositor.
            label.hidden().accessibilityHidden(true)
        } else if presented {
            label.hidden().accessibilityHidden(true)
        } else {
            Button(action: action) {
                if workspaceNotes {
                    label.modifier(AttemptNotesChrome(namespace: namespace, editor: false, workspaceNotes: true))
                } else {
                    label.foregroundStyle(.white)
                        .modifier(AttemptNotesChrome(namespace: namespace, editor: false))
                }
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("event-attempt-notes")
        }
    }

    private var label: some View {
        Label(title, systemImage: icon)
            .font(.body.weight(.medium))
            .lineLimit(1)
            .minimumScaleFactor(0.75)
            .padding(.horizontal, 14)
            .frame(minHeight: 44)
            .contentShape(Capsule())
    }
}

struct AttemptNotesEditor: View {
    @Binding var text: String
    @ScaledMetric(relativeTo: .body) private var ruleSpacing: CGFloat = 22

    @ViewBuilder
    var body: some View {
        if #available(iOS 16.0, *) {
            TextEditor(text: $text)
                .scrollContentBackground(.hidden)
                .background { writingRules }
        } else {
            TextEditor(text: $text).overlay { writingRules }
        }
    }

    private var writingRules: some View {
        Canvas { context, size in
            var rules = Path()
            for y in stride(from: ruleSpacing + 5, to: size.height, by: ruleSpacing) {
                rules.move(to: CGPoint(x: 5, y: y))
                rules.addLine(to: CGPoint(x: size.width - 5, y: y))
            }
            context.stroke(rules, with: .color(.primary.opacity(0.16)), lineWidth: 0.5)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

#if DEBUG
struct AttemptNotesMorphTrigger {
    let hasText: Bool
    let enabled: Bool
    let revealed: Bool
    let open: () -> Void
}
#endif

enum FMCWorkspaceMotion {
    static let fade = Animation.easeInOut(duration: 0.22)
}

enum FMCNotesMotion {
    static let spring = Animation.spring(response: 0.39, dampingFraction: 0.78)
}

#if DEBUG
private struct FMCNotesHeaderFade<Content: View>: View {
    let presented: Bool
    let reduceMotion: Bool
    @ViewBuilder let content: () -> Content
    @State private var revealed = false

    var body: some View {
        let visible = reduceMotion ? presented : revealed
        content()
            .opacity(visible ? 1 : 0)
            .allowsHitTesting(presented && visible)
            .accessibilityHidden(!presented || !visible)
            .task(id: presented) {
                // Give the header its own transaction, independent of the Glass spring.
                if presented && !reduceMotion {
                    do { try await Task.sleep(nanoseconds: 300_000_000) }
                    catch { return }
                }
                guard !Task.isCancelled else { return }
                withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.22)) {
                    revealed = presented
                }
            }
    }
}
#endif

@available(iOS 26.0, *)
enum NotesNativeGlassStyle {
    static func configuration(title: String?, icon: String?, tint: UIColor?)
        -> UIButton.Configuration {
        var configuration = SessionNativeActionStyle.configuration(tint: tint)
        configuration.title = title
        configuration.image = icon.flatMap { UIImage(systemName: $0) }
        configuration.imagePadding = 6
        configuration.buttonSize = .large
        configuration.cornerStyle = .capsule
        configuration.contentInsets = .init(top: 5, leading: 10, bottom: 5, trailing: 10)
        configuration.titleLineBreakMode = .byWordWrapping
        return configuration
    }
}

#if DEBUG
@available(iOS 26.0, *)
private struct FMCNotesNativeSurface: UIViewRepresentable {
    let rect: CGRect
    let title: String
    let icon: String
    let presented: Bool
    let visible: Bool
    let enabled: Bool
    let action: () -> Void

    private static let capsuleTint = UIColor(red: 184.0 / 255, green: 134.0 / 255, blue: 11.0 / 255, alpha: 1)

    struct Appearance: Equatable {
        let title: String?
        let icon: String?
        let expanded: Bool
        let radius: CGFloat
    }

    func makeUIView(context: Context) -> Host {
        let host = Host()
        host.addSubview(host.button)
        host.button.addAction(UIAction { [weak host] _ in host?.action?() }, for: .touchUpInside)
        host.button.accessibilityIdentifier = "event-attempt-notes"
        return host
    }

    func updateUIView(_ host: Host, context: Context) {
        let button = host.button
        let appearance = Appearance(
            title: presented ? nil : title,
            icon: presented ? nil : icon,
            expanded: presented,
            radius: presented ? 28 : min(rect.width, rect.height) / 2
        )
        host.action = action
        host.hitTarget = visible ? rect : .null
        let isEnabled = presented || enabled
        let isAccessibilityElement = visible && !presented
        if button.isEnabled != isEnabled { button.isEnabled = isEnabled }
        if button.isAccessibilityElement != isAccessibilityElement {
            button.isAccessibilityElement = isAccessibilityElement
        }
        if button.accessibilityLabel != title { button.accessibilityLabel = title }
        let direction: UISemanticContentAttribute =
            context.environment.layoutDirection == .rightToLeft ? .forceRightToLeft : .forceLeftToRight
        if button.semanticContentAttribute != direction { button.semanticContentAttribute = direction }

        let appearanceChanged = host.appearance != appearance
        let currentFrame = button.frame
        let frameChanged = currentFrame != rect
        guard frameChanged || appearanceChanged else { return }
        context.animate {
            if frameChanged { button.frame = rect }
            if appearanceChanged {
                let tint = appearance.expanded ? UIColor(Color.yellow.opacity(0.22)) : Self.capsuleTint
                var configuration = NotesNativeGlassStyle.configuration(
                    title: appearance.title, icon: appearance.icon, tint: tint
                )
                // Morph the radius without switching UIKit's corner mode mid-flight.
                configuration.cornerStyle = .fixed
                configuration.background.cornerRadius = appearance.radius
                if button.tintColor != tint { button.tintColor = tint }
                button.configuration = configuration
                host.appearance = appearance
            }
            if appearanceChanged || currentFrame.size != rect.size {
                button.layoutIfNeeded()
            }
        }
    }

    final class Host: UIView {
        let button = UIButton(type: .system)
        var appearance: Appearance?
        var action: (() -> Void)?
        var hitTarget = CGRect.null

        override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
            // The overlay must not consume workspace or backdrop taps outside Notes.
            hitTarget.contains(point)
        }
    }
}
#endif

struct AttemptNotesCard<Content: View>: View {
    let namespace: Namespace.ID
    let close: () -> Void
    var workspaceNotes = false
    var presented = true
    #if DEBUG
    var origin: Anchor<CGRect>?
    #endif
    var showsBackdrop = true
    #if DEBUG
    var trigger: AttemptNotesMorphTrigger?
    #endif
    var dismissKeyboard: (() -> Void)?
    @ViewBuilder let content: () -> Content
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { proxy in
            #if DEBUG
            if #available(iOS 26.0, *), trigger != nil {
                modernSurface(in: proxy)
            } else {
                surfaces(in: proxy)
            }
            #else
            surfaces(in: proxy)
            #endif
        }
        #if DEBUG
        .allowsHitTesting(presented || trigger != nil)
        #else
        .allowsHitTesting(presented)
        #endif
    }

    private func surfaces(in proxy: GeometryProxy) -> some View {
        let size = cardSize(in: proxy)
        return ZStack {
            if presented {
                if showsBackdrop {
                    Color.black.opacity(0.34)
                        .background {
                            if !workspaceNotes { Rectangle().fill(.thinMaterial) }
                        }
                        .ignoresSafeArea(.container)
                        .onTapGesture(perform: close)
                        .accessibilityHidden(true)
                        .transition(.opacity)
                }
                cardContent(size: size)
                    .modifier(AttemptNotesChrome(namespace: namespace, editor: true, workspaceNotes: workspaceNotes))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func cardSize(in proxy: GeometryProxy) -> CGSize {
        CGSize(width: min(620, max(0, proxy.size.width - 24)),
               height: min(540, max(0, proxy.size.height - 24)))
    }

    private var cardHeader: some View {
        HStack {
            Text(currentAppLocalizedString("event_attempt.scratchpad")).font(.headline)
            if let dismissKeyboard {
                Button(action: dismissKeyboard) {
                    Color.clear.frame(maxWidth: .infinity).frame(height: 24)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(currentAppLocalizedString("common.done"))
                .accessibilityIdentifier("fmc-notes-dismiss-keyboard")
            } else {
                Spacer()
            }
            Button(currentAppLocalizedString("common.done"), action: close)
        }
    }

    private var cardEditor: some View {
        content().frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func cardContent(size: CGSize, timedHeader: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            #if DEBUG
            if timedHeader {
                FMCNotesHeaderFade(presented: presented, reduceMotion: reduceMotion) { cardHeader }
                if presented { cardEditor.transition(.opacity) }
            } else {
                cardHeader
                cardEditor
            }
            #else
            cardHeader
            cardEditor
            #endif
        }
        .padding(16)
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("fmc-notes-card")
        .accessibilityAddTraits(.isModal)
    }

    #if DEBUG
    @available(iOS 26.0, *)
    @ViewBuilder private func modernSurface(in proxy: GeometryProxy) -> some View {
        if let trigger {
            let size = cardSize(in: proxy)
            // The scrolling trigger does not determine the expanded card's geometry.
            let button = presented ? .zero : (origin.map { proxy[$0] } ?? .zero)
            let rect = presented
                ? CGRect(x: (proxy.size.width - size.width) / 2, y: (proxy.size.height - size.height) / 2,
                         width: size.width, height: size.height)
                : button
            let visible = presented || (!button.isEmpty && button.maxY > 0 && button.minY < proxy.size.height)

            FMCNotesNativeSurface(rect: rect, title: currentAppLocalizedString("event_attempt.notes"),
                                  icon: trigger.hasText ? "note.text.badge.plus" : "note.text",
                                  presented: presented, visible: visible, enabled: trigger.enabled) {
                if presented { dismissKeyboard?() }
                else { trigger.open() }
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
            .opacity(visible ? (presented || trigger.enabled ? 1 : 0.38) : 0)
            .opacity(presented || trigger.revealed ? 1 : 0)
            .animation(reduceMotion ? nil : FMCWorkspaceMotion.fade, value: trigger.revealed)
            .overlay {
                cardContent(size: size, timedHeader: true)
                    .clipped()
                    .position(x: proxy.size.width / 2, y: proxy.size.height / 2)
                    .allowsHitTesting(presented)
                    .accessibilityHidden(!presented)
            }
            .animation(reduceMotion ? nil : FMCNotesMotion.spring, value: presented)
        }
    }
    #endif
}

struct FMCResultToolbarActions: ToolbarContent {
    let attempt: EventAttempt
    let hidden: Bool

    var body: some ToolbarContent {
        copyItem
        shareItem
    }

    @available(iOS 26.0, *)
    @ToolbarContentBuilder var separated: some ToolbarContent {
        copyItem.separated
        ToolbarSpacer(.fixed, placement: .topBarLeading)
        shareItem
    }

    private var copyItem: StatisticsTextCopyToolbarItem {
        StatisticsTextCopyToolbarItem(hidden: hidden) { attempt.shareText() }
    }

    private var shareItem: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            StatisticsImageShareButton(card: StatisticsShareCard(attempt: attempt))
                .disabled(hidden)
                .opacity(hidden ? 0 : 1)
                .accessibilityHidden(hidden)
        }
    }
}

struct FMCAttemptResultContent: View {
    let attempt: EventAttempt
    let notesOpen: Bool
    let notesGeometry: Namespace.ID
    var workspaceNotes = false
    let openNotes: () -> Void
    @ScaledMetric(relativeTo: .largeTitle) private var headlineSize: CGFloat = 50

    private static func elapsedDuration(_ elapsed: Double) -> String {
        let formatter = DateComponentsFormatter()
        var calendar = Calendar.current
        calendar.locale = appLocale(for: currentAppLanguageCode())
        formatter.calendar = calendar
        formatter.allowedUnits = [.hour, .minute, .second]
        formatter.unitsStyle = .abbreviated
        formatter.zeroFormattingBehavior = .dropAll
        let seconds = floor(max(0, elapsed))
        return formatter.string(from: seconds) ?? SolveMetrics.formatTime(seconds, decimals: 0)
    }

    var body: some View {
        if case .fewestMoves(let solution, _, _) = attempt.outcome {
            VStack(alignment: .leading, spacing: 22) {
                let duration = Self.elapsedDuration(attempt.elapsed)
                VStack(alignment: .leading, spacing: 4) {
                    Text(attempt.summary())
                        .font(.system(size: headlineSize, weight: .bold).monospacedDigit())
                        .accessibilityIdentifier("fmc-result-headline")
                    Text(duration)
                        .font(.headline.monospacedDigit())
                        .foregroundStyle(.secondary)
                        .accessibilityLabel(currentAppLocalizedString("event_attempt.total_time"))
                        .accessibilityValue(duration)
                        .accessibilityIdentifier("fmc-result-duration")
                }
                if let scramble = attempt.scrambles.first, !scramble.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(currentAppLocalizedString("common.scramble")).font(.headline)
                            .accessibilityAddTraits(.isHeader)
                        Text(scramble).font(.body.monospaced()).textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .accessibilityIdentifier("fmc-result-scramble")
                    }
                }
                if !solution.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(currentAppLocalizedString("event_attempt.solution")).font(.headline)
                            .accessibilityAddTraits(.isHeader)
                        FMCSolutionReplay(scramble: attempt.scrambles.first ?? "", solution: solution)
                    }
                }
                if let scratchpad = attempt.scratchpad, !scratchpad.isEmpty {
                    FMCNotesTrigger(presented: notesOpen, namespace: notesGeometry, hasText: true,
                                    workspaceNotes: workspaceNotes, action: openNotes)
                }
            }
        }
    }
}

struct AttemptReadOnlyNotes: View {
    let text: String

    var body: some View {
        ScrollView {
            Text(text).textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

struct FMCSolutionReplay: View {
    let scramble: String
    let solution: [String]

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var frames: [String] = []
    @State private var failed = false
    @State private var step = 0
    @State private var playing = false
    @State private var renderRequest = FMCReplayRenderRequest(transition: nil)

    private struct ReplayKey: Hashable {
        let scramble: String
        let solution: [String]
    }

    var body: some View {
        VStack(spacing: 12) {
            if frames.indices.contains(step) {
                SmartCube3DView(facelets: frames[step], stateRevision: step, fixedView: .urf,
                                diagnosticOwner: "fmc-replay", animationTPSOverride: 5,
                                temporaryVerticalPeek: !reduceMotion, fmcReplay: currentRenderRequest)
                    .aspectRatio(1.65, contentMode: .fit)
                    .frame(maxWidth: 400)
                    .frame(maxWidth: .infinity)
                    .accessibilityHidden(true)
                if !solution.isEmpty { controls }
            } else if failed {
                Text(currentAppLocalizedString("event_attempt.unavailable"))
            } else {
                ProgressView().frame(maxWidth: .infinity, minHeight: 90)
            }
        }
        .task(id: ReplayKey(scramble: scramble, solution: solution)) {
            playing = false
            frames = []
            let result = await Task.detached(priority: .userInitiated) {
                FewestMovesValidation.replay(scramble: scramble, solution: solution)
            }.value
            guard !Task.isCancelled else { return }
            failed = result == nil
            frames = result ?? []
            step = 0
            renderRequest = .init(transition: nil)
        }
        .task(id: playing) {
            guard playing else { return }
            while !Task.isCancelled, step < frames.count - 1 {
                do { try await Task.sleep(nanoseconds: 650_000_000) } catch { return }
                guard !Task.isCancelled, playing else { return }
                seek(step + 1, stopPlayback: false)
            }
            if !Task.isCancelled { playing = false }
        }
        .onDisappear { playing = false }
    }

    private var controls: some View {
        VStack(spacing: 10) {
            HStack(spacing: 4) {
                replayButton("backward.end.fill", label: "event_attempt.replay_start", enabled: step > 0) { seek(0) }
                replayButton("backward.fill", label: "event_attempt.replay_previous", enabled: step > 0) { seek(step - 1) }
                replayButton(playing ? "pause.fill" : "play.fill", label: playing ? "event_attempt.pause" : "event_attempt.play") {
                    if !playing, step == solution.count { seek(0) }
                    playing.toggle()
                }
                replayButton("forward.fill", label: "event_attempt.replay_next", enabled: step < solution.count) { seek(step + 1) }
                replayButton("forward.end.fill", label: "event_attempt.replay_end", enabled: step < solution.count) { seek(solution.count) }
            }
            Slider(value: Binding(get: { Double(step) }, set: { seek(Int($0)) }),
                   in: 0...Double(solution.count), step: 1) {
                Text(currentAppLocalizedString("event_attempt.solution"))
            }
            .accessibilityValue("\(step)/\(solution.count)")
            Text(step == 0 ? currentAppLocalizedString("common.scramble") : solution[step - 1])
                .font(.body.monospaced()).accessibilityIdentifier("fmc-replay-current")
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 46), spacing: 5)], spacing: 5) {
                ForEach(solution.indices, id: \.self) { index in
                    Button { seek(index + 1) } label: {
                        Text(verbatim: solution[index])
                            .font(.caption.monospaced()).frame(maxWidth: .infinity, minHeight: 44)
                            .background(step == index + 1 ? Color.accentColor.opacity(0.25) : Color.secondary.opacity(0.08),
                                        in: RoundedRectangle(cornerRadius: 7))
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("fmc-replay-move-\(index + 1)")
                    .accessibilityAddTraits(step == index + 1 ? .isSelected : [])
                }
            }
            .environment(\.layoutDirection, .leftToRight)
        }
    }

    private func replayButton(_ symbol: String, label: String, enabled: Bool = true,
                              action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).frame(width: 44, height: 44)
        }
        .buttonStyle(.borderless)
        .disabled(!enabled)
        .accessibilityLabel(currentAppLocalizedString(label))
    }

    private func seek(_ target: Int, stopPlayback: Bool = true) {
        if stopPlayback { playing = false }
        let destination = min(max(0, target), max(0, frames.count - 1))
        guard destination != step else { return }
        renderRequest = .init(transition: FMCReplayTransition.make(frames: frames, tokens: solution,
                                                                  from: step, to: destination))
        step = destination
    }

    private var currentRenderRequest: FMCReplayRenderRequest {
        reduceMotion ? .init(id: renderRequest.id, transition: nil) : renderRequest
    }
}
#endif
