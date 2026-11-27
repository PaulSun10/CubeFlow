#if os(iOS)
import Observation
import SwiftUI
import UIKit

enum NotesForegroundCandidate: String, CaseIterable {
    #if DEBUG
    case baseline = "B0", persistent = "B1", nativeViews = "B2"
    #endif
    case splitConfigurations = "B3"
    #if DEBUG
    case fresh = "B4"

    var name: String {
        switch self {
        case .baseline: "B0 - Current baseline"
        case .persistent: "B1 - Persistent UIKit button"
        case .nativeViews: "B2 - UILabel and UIImageView"
        case .splitConfigurations: "B3 - Separate button configurations"
        case .fresh: "B4 - Fresh collapsed button"
        }
    }

    var usesSeparateViews: Bool { self == .nativeViews || self == .splitConfigurations }
    #endif
}

@available(iOS 26.0, *)
struct FMCInteractiveNotesGlass: UIViewControllerRepresentable {
    let rect: CGRect
    let presented: Bool
    var candidate: NotesForegroundCandidate = .splitConfigurations
    var visible = true
    var enabled = true
    var readOnly = false
    var showsWarning = false
    var capsuleIdentifier = "event-attempt-notes"
    @Binding var text: String
    let open: () -> Void
    let close: () -> Void

    func makeUIViewController(context: Context) -> Host {
        Host(candidate: candidate, capsuleIdentifier: capsuleIdentifier)
    }

    func updateUIViewController(_ host: Host, context: Context) {
        host.open = open
        if host.model.text != text { host.model.text = text }
        host.model.textChanged = { proposed in
            text = proposed
            return text
        }
        if host.model.readOnly != readOnly { host.model.readOnly = readOnly }
        if host.model.showsWarning != showsWarning { host.model.showsWarning = showsWarning }
        host.model.close = close
        #if DEBUG
        host.selectCandidate(candidate)
        #endif
        host.updateAvailability(visible: visible, enabled: enabled)
        let hasText = !text.isEmpty

        let presentationChanged = host.model.presented != presented
        guard presentationChanged || host.target != rect else {
            host.updateCapsule(hasText: hasText, presented: presented)
            return
        }
        host.target = rect
        if presentationChanged {
            host.setPresented(presented)
        }
        // Animate the effect value, not the view that holds its content.
        context.animate {
            host.glass.frame = rect
            host.glass.cornerConfiguration = .corners(radius: .fixed(presented ? 28 : min(rect.width, rect.height) / 2))
            if presentationChanged { host.updateTint(presented: presented) }
            host.layoutContent(hasText: hasText, presentationChanged: presentationChanged)
        }
    }

    @MainActor @Observable
    final class CardModel {
        var presented = false
        var text = ""
        var readOnly = false
        var showsWarning = false
        @ObservationIgnored var textChanged: ((String) -> String)?
        @ObservationIgnored var close: (() -> Void)?
    }

    final class Host: UIViewController {
        private static let capsuleTint = UIColor(red: 184.0 / 255, green: 134.0 / 255, blue: 11.0 / 255, alpha: 1)

        let glass = UIVisualEffectView()
        let model = CardModel()
        private var visible = true
        private var enabled = true
        var target = CGRect.null {
            didSet { (view as? HitRegion)?.target = visible ? target : .null }
        }
        var open: (() -> Void)?

        private var candidate: NotesForegroundCandidate
        private let capsuleIdentifier: String
        private var capsule = UIButton(type: .system)
        #if DEBUG
        private var persistentSymbol: String?
        #endif
        private var separatedForeground: SeparatedForeground?
        private lazy var editorHost = UIHostingController(rootView: HostedCard(model: model))

        init(candidate: NotesForegroundCandidate, capsuleIdentifier: String) {
            self.candidate = candidate
            self.capsuleIdentifier = capsuleIdentifier
            super.init(nibName: nil, bundle: nil)
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

        override func loadView() { view = HitRegion() }

        override func viewDidLoad() {
            super.viewDidLoad()
            updateTint(presented: false)
            view.addSubview(glass)
            glass.contentView.clipsToBounds = true
            installForeground()

            addChild(editorHost)
            editorHost.safeAreaRegions = []
            editorHost.view.backgroundColor = .clear
            editorHost.view.isUserInteractionEnabled = false
            editorHost.view.accessibilityElementsHidden = true
            glass.contentView.addSubview(editorHost.view)
            editorHost.didMove(toParent: self)
        }

        #if DEBUG
        func selectCandidate(_ candidate: NotesForegroundCandidate) {
            guard self.candidate != candidate else { return }
            self.candidate = candidate
            separatedForeground?.removeFromSuperview()
            separatedForeground = nil
            persistentSymbol = nil
            replaceCapsule()
        }

        private func replaceCapsule() {
            let frame = capsule.frame
            capsule.removeFromSuperview()
            capsule = UIButton(type: .system)
            capsule.frame = frame
            installForeground()
        }
        #endif

        private func installForeground() {
            // The inner control has no Glass. Give it the same control tint as A,
            // independently of the effect tint that changes with presentation.
            capsule.tintColor = Self.capsuleTint
            capsule.accessibilityIdentifier = capsuleIdentifier
            capsule.addAction(UIAction { [weak self] _ in self?.open?() }, for: .touchUpInside)
            capsule.isUserInteractionEnabled = !model.presented
            capsule.isAccessibilityElement = visible && !model.presented
            capsule.isEnabled = enabled
            glass.contentView.insertSubview(capsule, at: 0)
            #if DEBUG
            guard candidate.usesSeparateViews else { return }
            let foreground = SeparatedForeground(splitConfigurations: candidate == .splitConfigurations)
            #else
            let foreground = SeparatedForeground(splitConfigurations: true)
            #endif
            foreground.tintColor = Self.capsuleTint
            glass.contentView.insertSubview(foreground, aboveSubview: capsule)
            separatedForeground = foreground
        }

        func updateAvailability(visible: Bool, enabled: Bool) {
            if self.visible != visible {
                self.visible = visible
                (view as? HitRegion)?.target = visible ? target : .null
                capsule.isAccessibilityElement = visible && !model.presented
            }
            if self.enabled != enabled {
                self.enabled = enabled
                capsule.isEnabled = enabled
            }
        }

        func updateTint(presented: Bool) {
            let effect = UIGlassEffect()
            effect.tintColor = presented ? UIColor(Color.yellow.opacity(0.22)) : Self.capsuleTint
            effect.isInteractive = true
            glass.effect = effect
        }

        func updateCapsule(hasText: Bool, presented: Bool) {
            let collapsedSymbol = hasText ? "note.text.badge.plus" : "note.text"
            let collapsedTitle = currentAppLocalizedString("event_attempt.notes")
            if let separatedForeground {
                capsule.accessibilityLabel = collapsedTitle
                separatedForeground.update(title: collapsedTitle, symbol: collapsedSymbol,
                                            in: capsule.bounds.size, presented: presented)
                return
            }
            #if DEBUG
            if candidate == .persistent {
                if capsule.configuration?.title != collapsedTitle || persistentSymbol != collapsedSymbol {
                    capsule.configuration = Self.capsuleConfiguration(title: collapsedTitle, symbol: collapsedSymbol)
                    persistentSymbol = collapsedSymbol
                }
                if capsule.isHidden != presented { capsule.isHidden = presented }
                return
            }

            let title = presented ? nil : currentAppLocalizedString("event_attempt.notes")
            let symbol = presented ? nil : collapsedSymbol
            let image = symbol.flatMap { UIImage(systemName: $0) }
            if let configuration = capsule.configuration, configuration.title == title, configuration.image == image {
                return
            }
            capsule.configuration = Self.capsuleConfiguration(title: title, symbol: symbol)
            #endif
        }

        private static func capsuleConfiguration(title: String?, symbol: String?) -> UIButton.Configuration {
            let reference = NotesNativeGlassStyle.configuration(title: title, icon: symbol, tint: Self.capsuleTint)
            var configuration = UIButton.Configuration.plain()
            configuration.title = reference.title
            configuration.image = reference.image
            configuration.imagePadding = reference.imagePadding
            configuration.buttonSize = reference.buttonSize
            configuration.contentInsets = reference.contentInsets
            configuration.titleLineBreakMode = reference.titleLineBreakMode
            return configuration
        }

        func layoutContent(hasText: Bool, presentationChanged: Bool) {
            #if DEBUG
            if presentationChanged && !model.presented && candidate == .fresh {
                replaceCapsule()
            }
            #endif
            let bounds = CGRect(origin: .zero, size: target.size)
            let capsuleSizeChanged = capsule.frame != bounds
            if capsuleSizeChanged { capsule.frame = bounds }
            // Match A: restore and lay out the pair together in the morph transaction.
            updateCapsule(hasText: hasText, presented: model.presented)
            if capsuleSizeChanged || presentationChanged { capsule.layoutIfNeeded() }
            if model.presented && editorHost.view.frame != bounds {
                editorHost.view.frame = bounds
                editorHost.view.layoutIfNeeded()
            }
        }

        func setPresented(_ presented: Bool) {
            if !presented { editorHost.view.endEditing(true) }
            model.presented = presented
            capsule.isUserInteractionEnabled = !presented
            capsule.isAccessibilityElement = visible && !presented
            editorHost.view.isUserInteractionEnabled = presented
            editorHost.view.accessibilityElementsHidden = !presented
        }

        private final class SeparatedForeground: UIView {
            private enum Renderers {
                #if DEBUG
                case labels(UILabel, UIImageView)
                #endif
                case buttons(UIButton, UIButton)
            }

            private struct MetricsKey: Equatable {
                var title: String
                var symbol: String
                var size: CGSize
                var direction: UIUserInterfaceLayoutDirection
                var textSize: UIContentSizeCategory
            }

            private let renderers: Renderers
            private var metricsKey: MetricsKey?
            private var configuredSymbol: String?

            init(splitConfigurations: Bool) {
                #if DEBUG
                if splitConfigurations {
                    renderers = .buttons(UIButton(type: .system), UIButton(type: .system))
                } else {
                    renderers = .labels(UILabel(), UIImageView())
                }
                #else
                renderers = .buttons(UIButton(type: .system), UIButton(type: .system))
                #endif
                super.init(frame: .zero)
                isUserInteractionEnabled = false
                accessibilityElementsHidden = true
                switch renderers {
                #if DEBUG
                case .labels(let title, let icon):
                    icon.contentMode = .scaleAspectFit
                    addSubview(title)
                    addSubview(icon)
                #endif
                case .buttons(let title, let icon):
                    addSubview(title)
                    addSubview(icon)
                }
            }

            @available(*, unavailable)
            required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

            func update(title: String, symbol: String, in glassSize: CGSize, presented: Bool) {
                let center = CGPoint(x: glassSize.width / 2, y: glassSize.height / 2)
                if self.center != center { self.center = center }
                if isHidden != presented { isHidden = presented }
                if presented {
                    if case .buttons(_, let icon) = renderers, configuredSymbol != nil {
                        // Keep the title renderer intact while the symbol follows B0's lifecycle.
                        icon.configuration = Self.partConfiguration(title: nil, symbol: nil)
                        configuredSymbol = nil
                    }
                    return
                }
                guard glassSize.width > 0, glassSize.height > 0 else { return }

                let key = MetricsKey(title: title, symbol: symbol, size: glassSize,
                                     direction: effectiveUserInterfaceLayoutDirection,
                                     textSize: traitCollection.preferredContentSizeCategory)
                if metricsKey != key {
                    bounds = CGRect(origin: .zero, size: glassSize)
                    applyMetrics(key)
                    metricsKey = key
                }

                if case .buttons(let titleButton, let icon) = renderers {
                    if titleButton.configuration?.title != title {
                        titleButton.configuration = Self.partConfiguration(title: title, symbol: nil)
                    }
                    if configuredSymbol != symbol {
                        icon.configuration = Self.partConfiguration(title: nil, symbol: symbol)
                        configuredSymbol = symbol
                    }
                    titleButton.layoutIfNeeded()
                    icon.layoutIfNeeded()
                }
            }

            private func applyMetrics(_ key: MetricsKey) {
                // Measure B0 with its public label/image views; the reference is never mounted.
                let reference = UIButton(type: .system)
                reference.frame = CGRect(origin: .zero, size: key.size)
                reference.semanticContentAttribute = key.direction == .rightToLeft ? .forceRightToLeft : .forceLeftToRight
                reference.traitOverrides.preferredContentSizeCategory = key.textSize
                reference.configuration = Host.capsuleConfiguration(title: key.title, symbol: key.symbol)
                reference.layoutIfNeeded()
                guard let label = reference.titleLabel, let imageView = reference.imageView else { return }
                let titleFrame = reference.convert(label.bounds, from: label)
                let imageFrame = reference.convert(imageView.bounds, from: imageView)
                switch renderers {
                #if DEBUG
                case .labels(let title, let icon):
                    title.text = key.title
                    title.font = label.font
                    title.textAlignment = label.textAlignment
                    title.numberOfLines = label.numberOfLines
                    title.lineBreakMode = label.lineBreakMode
                    title.frame = titleFrame
                    icon.image = (imageView.image ?? UIImage(systemName: key.symbol))?.withRenderingMode(.alwaysTemplate)
                    icon.frame = imageFrame
                #endif
                case .buttons(let title, let icon):
                    title.frame = titleFrame
                    icon.frame = imageFrame
                }
            }

            private static func partConfiguration(title: String?, symbol: String?) -> UIButton.Configuration {
                var configuration = Host.capsuleConfiguration(title: title, symbol: symbol)
                configuration.contentInsets = .zero
                return configuration
            }
        }

        private final class HitRegion: UIView {
            var target = CGRect.null

            override func point(inside point: CGPoint, with event: UIEvent?) -> Bool { target.contains(point) }
        }
    }

    private struct HostedCard: View {
        let model: CardModel
        @FocusState private var editorFocused: Bool
        @State private var headerRevealed = false
        @Environment(\.accessibilityReduceMotion) private var reduceMotion

        var body: some View {
            let headerVisible = reduceMotion ? model.presented : headerRevealed
            // Mirror A's header layout, and use A's editor and writing rules directly.
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text(currentAppLocalizedString("event_attempt.scratchpad")).font(.headline)
                    if editorFocused {
                        Button { editorFocused = false } label: {
                            Color.clear.frame(maxWidth: .infinity).frame(height: 24)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(currentAppLocalizedString("common.done"))
                        .accessibilityIdentifier("fmc-notes-dismiss-keyboard")
                    } else {
                        Spacer()
                    }
                    Button(currentAppLocalizedString("common.done")) {
                        editorFocused = false
                        model.close?()
                    }
                }
                .opacity(headerVisible ? 1 : 0)
                .allowsHitTesting(model.presented && headerVisible)
                .accessibilityHidden(!model.presented || !headerVisible)
                .task(id: model.presented) {
                    let opening = model.presented
                    if opening && !reduceMotion {
                        do { try await Task.sleep(nanoseconds: 300_000_000) }
                        catch { return }
                    }
                    guard !Task.isCancelled else { return }
                    withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.22)) {
                        headerRevealed = opening
                    }
                }

                if model.presented {
                    editorContent
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                        .transition(.opacity)
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("fmc-notes-card")
            .accessibilityAddTraits(.isModal)
            .animation(reduceMotion ? nil : FMCNotesMotion.spring, value: model.presented)
        }

        @ViewBuilder private var editorContent: some View {
            if model.readOnly {
                AttemptReadOnlyNotes(text: model.text)
            } else if model.showsWarning {
                VStack(alignment: .leading, spacing: 10) {
                    Label(currentAppLocalizedString("event_attempt.five_minutes"), systemImage: "clock")
                        .foregroundStyle(.orange)
                    editor
                }
            } else {
                editor
            }
        }

        private var editor: some View {
            AttemptNotesEditor(text: Binding(get: { model.text }, set: { value in
                model.text = model.textChanged?(value) ?? value
            }))
            .focused($editorFocused)
            .accessibilityLabel(currentAppLocalizedString("event_attempt.scratchpad"))
            .accessibilityIdentifier("event-attempt-notes-editor")
        }
    }
}
#endif
