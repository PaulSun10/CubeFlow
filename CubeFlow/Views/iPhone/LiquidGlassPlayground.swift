#if DEBUG && os(iOS)
import SwiftUI
import UIKit

@available(iOS 26.0, *)
struct LiquidGlassPlayground: View {
    private enum Appearance: String, CaseIterable {
        case system = "System", light = "Light", dark = "Dark"

        var scheme: ColorScheme? {
            switch self {
            case .system: nil
            case .light: .light
            case .dark: .dark
            }
        }
    }

    private enum Preset: String, CaseIterable {
        case red = "Red", blue = "Blue", yellow = "Yellow", orange = "Orange"

        var color: UIColor {
            switch self {
            case .red: .systemRed
            case .blue: .systemBlue
            case .yellow: .systemYellow
            case .orange: .systemOrange
            }
        }
    }

    @Environment(\.colorScheme) private var systemScheme
    @State private var appearance: Appearance = .system
    @State private var preset: Preset? = .yellow
    @State private var customColor: Color = Color(uiColor: .systemYellow)
    @State private var copied = false

    private static let width: CGFloat = 144
    private static let height: CGFloat = 44
    private static let icon = "note.text"

    private var title: String { currentAppLocalizedString("event_attempt.notes") }

    private var tint: (color: UIColor, rgb: String, hex: String) {
        let scheme = appearance.scheme ?? systemScheme
        let traits = UITraitCollection(userInterfaceStyle: scheme == .dark ? .dark : .light)
        let resolved = (preset?.color ?? UIColor(customColor)).resolvedColor(with: traits)
        let space = CGColorSpace(name: CGColorSpace.sRGB)!
        let components = resolved.cgColor.converted(to: space, intent: .relativeColorimetric, options: nil)?.components
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0
        if let components, components.count >= 3 {
            (r, g, b) = (components[0], components[1], components[2])
        } else {
            resolved.getRed(&r, green: &g, blue: &b, alpha: nil)
        }
        let values = [r, g, b].map { min(1, max(0, $0)) }
        let bytes = values.map { Int(($0 * 255).rounded()) }
        return (
            UIColor(red: values[0], green: values[1], blue: values[2], alpha: 1),
            "RGB(\(bytes[0]), \(bytes[1]), \(bytes[2]))",
            String(format: "#%02X%02X%02X", bytes[0], bytes[1], bytes[2])
        )
    }

    private var pickerColor: Binding<Color> {
        Binding {
            Color(uiColor: tint.color)
        } set: {
            preset = nil
            customColor = $0
        }
    }

    var body: some View {
        let selected = tint
        let color = Color(uiColor: selected.color)
        List {
            Section {
                NavigationLink("Notes Morph A/B") { NotesComparison(appearance: $appearance) }
            }

            Section("Tint") {
                ColorPicker("Tint color", selection: pickerColor, supportsOpacity: false)
                HStack {
                    ForEach(Preset.allCases, id: \.self) { option in
                        Button(option.rawValue) { preset = option }
                            .buttonStyle(.bordered)
                            .accessibilityAddTraits(preset == option ? .isSelected : [])
                    }
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text(selected.rgb)
                    Text(selected.hex)
                }
                .font(.body.monospaced())
                Button(copied ? "Copied" : "Copy RGB & HEX") {
                    UIPasteboard.general.string = "\(selected.rgb)\n\(selected.hex)"
                    copied = true
                }
            }

            Section("Appearance") {
                Picker("Appearance", selection: $appearance) {
                    ForEach(Appearance.allCases, id: \.self) { mode in
                        Text(mode.rawValue).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
            }

            Section {
                sample("UIKit prominent Glass") {
                    UIKitSample(title: title, icon: Self.icon, tint: selected.color, prominent: true)
                }
                sample("UIKit regular Glass") {
                    UIKitSample(title: title, icon: Self.icon, tint: selected.color, prominent: false)
                }
                sample("SwiftUI glassProminent") {
                    Button(action: {}) { sampleLabel }
                        .buttonStyle(.glassProminent)
                        .buttonBorderShape(.roundedRectangle(radius: 28))
                        .tint(color)
                }
                sample("SwiftUI custom Glass (Notes)") {
                    GlassEffectContainer {
                        Button(action: {}) { sampleLabel }
                            .buttonStyle(.glass(.regular.tint(color).interactive()))
                            .buttonBorderShape(.roundedRectangle(radius: 28))
                    }
                }
            } header: {
                Text("Comparison")
            } footer: {
                Text("All samples use the same sRGB tint and a 144 x 44 pt capsule. Press a sample to compare its native feedback.")
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("Liquid Glass Playground")
        .navigationBarTitleDisplayMode(.inline)
        .preferredColorScheme(appearance.scheme)
        .onChange(of: selected.hex) { _, _ in copied = false }
    }

    private var sampleLabel: some View {
        Label(title, systemImage: Self.icon)
            .font(.body.weight(.medium))
            .lineLimit(1)
            .minimumScaleFactor(0.75)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func sample<Sample: View>(_ name: String, @ViewBuilder content: () -> Sample) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(name).font(.subheadline)
            content().frame(width: Self.width, height: Self.height)
        }
        .padding(.vertical, 4)
    }

    private struct UIKitSample: UIViewRepresentable {
        let title: String
        let icon: String
        let tint: UIColor
        let prominent: Bool

        func makeUIView(context: Context) -> UIButton {
            let button = UIButton(type: .system)
            button.configuration = NotesNativeGlassStyle.configuration(
                title: title, icon: icon, tint: prominent ? tint : nil
            )
            button.tintColor = tint
            return button
        }

        func updateUIView(_ button: UIButton, context: Context) {
            if button.tintColor != tint { button.tintColor = tint }
        }

        func sizeThatFits(_ proposal: ProposedViewSize, uiView: UIButton, context: Context) -> CGSize? {
            CGSize(width: width, height: height)
        }
    }

    private struct NotesComparison: View {
        private enum Variant: String, CaseIterable {
            case production = "A: Production"
            case custom = "B: Custom UIKit"
        }

        @Binding var appearance: Appearance
        @State private var variant = Variant.production
        @State private var foreground = NotesForegroundCandidate.baseline
        @State private var presented = false
        @State private var text = ""
        @FocusState private var editorFocused: Bool
        @Namespace private var notesGeometry
        @Environment(\.accessibilityReduceMotion) private var reduceMotion

        var body: some View {
            VStack(spacing: 12) {
                Picker("Notes variant", selection: $variant) {
                    ForEach(Variant.allCases, id: \.self) { option in
                        Text(option.rawValue).tag(option)
                    }
                }
                .pickerStyle(.segmented)
                .disabled(presented)

                Picker("Appearance", selection: $appearance) {
                    ForEach(Appearance.allCases, id: \.self) { mode in
                        Text(mode.rawValue).tag(mode)
                    }
                }
                .pickerStyle(.segmented)

                Text("Hold and drag on the blank header. Tap it to dismiss the keyboard. Both variants use the production tint in each state.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)

                stage
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .navigationTitle("Notes Morph A/B")
            .navigationBarTitleDisplayMode(.inline)
            .preferredColorScheme(appearance.scheme)
            .toolbar {
                if variant == .custom {
                    ToolbarItem(placement: .topBarTrailing) {
                        Menu {
                            Picker("Collapsed Notes foreground", selection: $foreground) {
                                ForEach(NotesForegroundCandidate.allCases, id: \.self) { candidate in
                                    Text(candidate.name).tag(candidate)
                                }
                            }
                        } label: {
                            Text("\(foreground.rawValue) Foreground")
                        }
                        .accessibilityValue(foreground.name)
                        .disabled(presented)
                    }
                }
            }
        }

        private var stage: some View {
            RoundedRectangle(cornerRadius: 20)
                .fill(Color(uiColor: .secondarySystemGroupedBackground))
                .overlay(alignment: .top) {
                    Text("R' U' F U2 L2 D R2 U' B2")
                        .font(.body.monospaced())
                        .padding(20)
                        .accessibilityHidden(true)
                }
                .overlay(alignment: .bottomLeading) {
                    FMCNotesTrigger(presented: presented, namespace: notesGeometry, hasText: !text.isEmpty,
                                    workspaceNotes: true, action: open)
                        .padding(16)
                }
                .overlay {
                    if presented {
                        RoundedRectangle(cornerRadius: 20)
                            .fill(.black.opacity(0.34))
                            .onTapGesture(perform: close)
                            .accessibilityHidden(true)
                            .transition(.opacity)
                    }
                }
                .ignoresSafeArea(.keyboard, edges: .bottom)
                .overlayPreferenceValue(AttemptNotesButtonBounds.self) { origin in
                    if variant == .production {
                        AttemptNotesCard(namespace: notesGeometry, close: close, workspaceNotes: true,
                                         presented: presented, origin: origin, showsBackdrop: false,
                                         trigger: .init(hasText: !text.isEmpty, enabled: true, revealed: true, open: open),
                                         dismissKeyboard: editorFocused ? { editorFocused = false } : nil) {
                            AttemptNotesEditor(text: $text)
                                .focused($editorFocused)
                                .accessibilityLabel(currentAppLocalizedString("event_attempt.scratchpad"))
                        }
                    } else {
                        GeometryReader { proxy in
                            let capsule = presented ? .zero : (origin.map { proxy[$0] } ?? .zero)
                            let size = CGSize(width: min(620, max(0, proxy.size.width - 24)),
                                              height: min(540, max(0, proxy.size.height - 24)))
                            let card = CGRect(x: (proxy.size.width - size.width) / 2,
                                              y: (proxy.size.height - size.height) / 2,
                                              width: size.width, height: size.height)
                            FMCInteractiveNotesGlass(rect: presented ? card : capsule, presented: presented,
                                                     candidate: foreground,
                                                     capsuleIdentifier: "glass-ab-custom-notes",
                                                     text: $text, open: open, close: close)
                                .frame(width: proxy.size.width, height: proxy.size.height)
                        }
                    }
                }
        }

        private func open() {
            withAnimation(reduceMotion ? nil : FMCNotesMotion.spring) { presented = true }
        }

        private func close() {
            editorFocused = false
            withAnimation(reduceMotion ? nil : FMCNotesMotion.spring) { presented = false }
        }
    }
}

#endif
