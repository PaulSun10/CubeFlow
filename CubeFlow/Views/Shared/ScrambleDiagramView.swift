#if os(iOS)
import SwiftUI

nonisolated struct ScrambleDiagramSnapshot: Equatable, Sendable {
    enum Content: Equatable, Sendable {
        case vector(NativeScrambleDiagram)
        case png(Data)
    }

    let puzzleKey: String
    let scramble: String
    let content: Content
    let colorScheme: String
    let strokeScale: Double
}

struct ScrambleDiagramView: View {
    private struct RenderKey: Hashable {
        let puzzle: String
        let scramble: String
        let palette: String
        let stroke: Double
        let scale: CGFloat
    }

    let puzzleKey: String
    let scramble: String
    let isInteractive: Bool
    let exportAppearance: ScrambleExportAppearance
    var preparedDiagram: ScrambleDiagramSnapshot? = nil
    @AppStorage("scrambleDiagramStrokeStyle") private var strokeRaw = DiagramStrokeStyle.thin.rawValue

    @AppStorage("scrambleDiagramColorSchemeData") private var colorSchemeData: Data?
    @Environment(\.displayScale) private var displayScale
    @State private var rendered: ScrambleDiagramSnapshot?

    init(
        puzzleKey: String,
        scramble: String,
        isInteractive: Bool = true,
        exportAppearance: ScrambleExportAppearance = .solveDetail(.light),
        preparedDiagram: ScrambleDiagramSnapshot? = nil
    ) {
        self.puzzleKey = puzzleKey
        self.scramble = scramble
        self.isInteractive = isInteractive
        self.exportAppearance = exportAppearance
        self.preparedDiagram = preparedDiagram
    }

    @ViewBuilder
    var body: some View {
        let colorScheme = ScrambleColorConfiguration.decode(from: colorSchemeData)
            .schemeString(for: puzzleKey)
        let key = RenderKey(puzzle: puzzleKey, scramble: scramble, palette: colorScheme,
            stroke: (DiagramStrokeStyle(rawValue: strokeRaw) ?? .thin).scale,
            scale: max(1, displayScale))
        let supplied = matching(preparedDiagram, key: key)
        let diagram = ZStack {
            Color.clear
            if let snapshot = supplied ?? matching(rendered, key: key) {
                switch snapshot.content {
                case .vector(let geometry):
                    NativeScrambleDiagramCanvas(diagram: geometry)
                case .png(let bytes):
                    if let preparedImage = UIImage(data: bytes) {
                        Image(uiImage: preparedImage).resizable().scaledToFit()
                    }
                }
            }
        }
        .task(id: supplied == nil ? key : nil) {
            guard supplied == nil, matching(rendered, key: key) == nil else { return }
            guard let diagram = await NativeScrambleDiagramRenderer.prepare(
                puzzleKey: key.puzzle, scramble: key.scramble, colorScheme: key.palette,
                strokeScale: key.stroke, scale: key.scale
            ), !Task.isCancelled else { return }
            rendered = .init(puzzleKey: key.puzzle, scramble: key.scramble, content: .vector(diagram),
                             colorScheme: key.palette, strokeScale: key.stroke)
        }
        .background(Color.clear)

        if isInteractive {
            ZStack {
                diagram
                    .allowsHitTesting(false)

                Color.clear
                    .contentShape(Rectangle())
            }
            .modifier(
                ScrambleDiagramActionsModifier(
                    puzzleKey: puzzleKey,
                    scramble: scramble,
                    colorScheme: colorScheme,
                    exportAppearance: exportAppearance
                )
            )
        } else {
            diagram
        }
    }

    private func matching(_ snapshot: ScrambleDiagramSnapshot?, key: RenderKey) -> ScrambleDiagramSnapshot? {
        guard let snapshot, snapshot.puzzleKey == key.puzzle, snapshot.scramble == key.scramble,
              snapshot.colorScheme == key.palette, snapshot.strokeScale == key.stroke else { return nil }
        return snapshot
    }

    static func diagramAspectRatio(for puzzleKey: String) -> CGFloat {
        switch puzzleKey {
        case "clk":
            return 375 / 180
        case "megaminx":
            return 392 / 196
        case "pyraminx":
            return 315 / 253.31243060694828
        case "skewb":
            return 326.26914536239786 / 283.280
        case "squareone":
            return 495 / 283.5
        case "fto":
            return 308 / 152
        default:
            if let key = Int(puzzleKey), key % 111 == 0 {
                let size = CGFloat(key / 111)
                return (130 * size + 5) / (290 * size / 3 + 5)
            }
            return 395 / 295
        }
    }
}

struct ScrambleDiagramSheet: View {
    let title: LocalizedStringKey
    let puzzleKey: String
    let scramble: String
    let exportAppearance: ScrambleExportAppearance

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        navigationContent
    }

    @ViewBuilder
    private var navigationContent: some View {
        if #available(iOS 16.0, *) {
            NavigationStack {
                content.compatibleSoftScrollEdgeEffect()
            }
        } else {
            NavigationView {
                content
            }
            .navigationViewStyle(.stack)
        }
    }

    private var content: some View {
        ScrambleDiagramViewer(
            puzzleKey: puzzleKey,
            scramble: scramble,
            exportAppearance: exportAppearance
        )
    }

}

enum ScrambleExportKind: Equatable {
    case diagramOnly
    case withScramble
}

struct TimerScrambleExportConfiguration {
    let backgroundAppearance: AppearanceConfiguration
    let backgroundImage: UIImage?
    let textAppearance: AppearanceConfiguration
    let fontDesign: TimerFontDesignOption
    let fontStyle: TimerFontStyleOption
    let fontSize: Double
    let colorScheme: ColorScheme
}

@MainActor
enum TimerScrambleExportLayout {
    static let minimumNotationFontSize: CGFloat = 22
    static let maximumNotationFontSize: CGFloat = 52
    static let maximumNotationLines = 3

    static func notationFontSize(
        for scramble: String,
        configuration: TimerScrambleExportConfiguration,
        availableWidth: CGFloat = 640
    ) -> CGFloat {
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .center
        paragraph.lineSpacing = 4
        paragraph.lineBreakMode = .byWordWrapping

        for candidate in stride(
            from: maximumNotationFontSize,
            through: minimumNotationFontSize,
            by: -1
        ) {
            let font = configuration.fontDesign.uiFont(
                size: candidate,
                style: configuration.fontStyle
            )
            let text = NSAttributedString(string: scramble, attributes: [
                .font: font,
                .paragraphStyle: paragraph
            ])
            let measured = text.boundingRect(
                with: CGSize(width: availableWidth, height: .greatestFiniteMagnitude),
                options: [.usesLineFragmentOrigin, .usesFontLeading],
                context: nil
            )
            let maximumHeight = ceil(font.lineHeight * CGFloat(maximumNotationLines) + 8)
            if ceil(measured.height) <= maximumHeight {
                return candidate
            }
        }
        return minimumNotationFontSize
    }
}

enum ScrambleExportAppearance {
    case timer(TimerScrambleExportConfiguration)
    case solveDetail(SolveShareBackground)
}

enum SolveShareContentKind: String, CaseIterable, Identifiable {
    case solveCard
    case diagramOnly
    case diagramAndScramble

    var id: String { rawValue }

    var title: String {
        switch self {
        case .solveCard: return "Solve Card"
        case .diagramOnly: return "Diagram Only"
        case .diagramAndScramble: return "Diagram + Scramble"
        }
    }
}

enum SolveShareBackground: String, CaseIterable, Identifiable {
    case light
    case dark

    var id: String { rawValue }
    var title: String { rawValue.capitalized }

    var color: Color {
        switch self {
        case .light: return Color(red: 0.965, green: 0.965, blue: 0.975)
        case .dark: return Color(red: 0.075, green: 0.08, blue: 0.095)
        }
    }

    var primaryTextColor: Color { self == .dark ? .white : .black }
    var isOpaque: Bool { true }
}

private struct ScrambleDiagramActionsModifier: ViewModifier {
    let puzzleKey: String
    let scramble: String
    let colorScheme: String
    let exportAppearance: ScrambleExportAppearance
    var opensDetail = true

    @State private var showingDetail = false
    @State private var showingShareChoice = false
    @State private var sharedImage: ScrambleSharedImage?
    @State private var errorMessage: String?

    func body(content: Content) -> some View {
        content
            .onTapGesture { if opensDetail { showingDetail = true } }
            .zoomViewerPresentation(isPresented: $showingDetail) {
                ScrambleDiagramSheet(title: "timer.scramble_diagram", puzzleKey: puzzleKey,
                    scramble: scramble, exportAppearance: exportAppearance)
            }
            .contextMenu {
                Button {
                    perform(.diagramOnly) { ContentImageActions.copy($0) }
                } label: {
                    Label("Copy Image", systemImage: "doc.on.doc")
                }

                Button {
                    save(.diagramOnly)
                } label: {
                    Label("Save Image", systemImage: "square.and.arrow.down")
                }

                Button {
                    perform(.withScramble) { ContentImageActions.copy($0) }
                } label: {
                    Label("Copy with Scramble", systemImage: "doc.on.doc.fill")
                }

                Button {
                    save(.withScramble)
                } label: {
                    Label("Save with Scramble", systemImage: "square.and.arrow.down.fill")
                }

                Button {
                    showingShareChoice = true
                } label: {
                    Label("Share…", systemImage: "square.and.arrow.up")
                }
            }
            .confirmationDialog("common.share", isPresented: $showingShareChoice) {
                Button("share.diagram_only") { share(.diagramOnly) }
                Button("share.diagram_and_scramble") { share(.withScramble) }
                Button("common.cancel", role: .cancel) { }
            }
            .sheet(item: $sharedImage) { item in
                SystemShareSheet(items: [item.image])
            }
            .alert(
                "Unable to Export Diagram",
                isPresented: Binding(
                    get: { errorMessage != nil },
                    set: { if !$0 { errorMessage = nil } }
                )
            ) {
                Button("OK", role: .cancel) { errorMessage = nil }
            } message: {
                Text(errorMessage ?? "")
            }
    }

    private func save(_ kind: ScrambleExportKind) {
        perform(kind) { image in
            do {
                try await ContentImageActions.save(image)
                ScreenTransientFeedback.showSuccess("Saved to Photos")
            } catch {
                errorMessage = readableMessage(for: error)
            }
        }
    }

    private func share(_ kind: ScrambleExportKind) {
        perform(kind) { image in
            sharedImage = ScrambleSharedImage(image: image)
        }
    }

    private func perform(
        _ kind: ScrambleExportKind,
        operation: @escaping @MainActor (UIImage) async -> Void
    ) {
        Task {
            do {
                let image = try await ScrambleExportRenderer.render(
                    puzzleKey: puzzleKey,
                    scramble: scramble,
                    colorScheme: colorScheme,
                    kind: kind,
                    appearance: exportAppearance
                )
                await operation(image)
            } catch {
                errorMessage = readableMessage(for: error)
            }
        }
    }

    private func readableMessage(for error: Error) -> String {
        if let localized = (error as? LocalizedError)?.errorDescription,
           !localized.isEmpty {
            return localized
        }
        return error.localizedDescription.isEmpty
            ? "The scramble diagram could not be exported."
            : error.localizedDescription
    }
}

struct ScrambleDetailSeparator: ViewModifier {
    static let contentSpacing: CGFloat = 24

    func body(content: Content) -> some View {
        content.overlay(alignment: .bottom) {
            // Draw in the existing gap without changing either content frame.
            Divider()
                .offset(y: Self.contentSpacing / 2)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }
}

private struct ScrambleDiagramViewer: View {
    let puzzleKey: String
    let scramble: String
    let exportAppearance: ScrambleExportAppearance

    @Environment(\.dismiss) private var dismiss
    @AppStorage("scrambleDiagramColorSchemeData") private var colorSchemeData: Data?
    @AppStorage("scrambleTextFontDesign") private var fontDesignRawValue = TimerFontDesignOption.default.rawValue
    @AppStorage("scrambleTextFontWeight") private var fontStyleRawValue = TimerFontWeightOption.medium.rawValue
    @AppStorage("scrambleTextFontSize") private var fontSize = 20.0

    @State private var image: UIImage?
    @State private var sharedImage: ScrambleSharedImage?
    @State private var showingShareChoice = false
    @State private var errorMessage: String?

    private var colorScheme: String {
        ScrambleColorConfiguration.decode(from: colorSchemeData).schemeString(for: puzzleKey)
    }

    private var fontDesign: TimerFontDesignOption {
        TimerFontDesignOption.resolvedAvailableOption(rawValue: fontDesignRawValue)
    }

    private var fontStyle: TimerFontStyleOption {
        fontDesign.resolvedStyle(rawValue: fontStyleRawValue, preferredLegacyWeight: .medium)
    }

    var body: some View {
        GeometryReader { proxy in
            ScrollView {
                VStack(spacing: ScrambleDetailSeparator.contentSpacing) {
                    Group {
                        if let image {
                            Image(uiImage: image).resizable().scaledToFit()
                                .modifier(ScrambleDiagramActionsModifier(puzzleKey: puzzleKey, scramble: scramble,
                                    colorScheme: colorScheme, exportAppearance: exportAppearance, opensDetail: false))
                        } else if let errorMessage {
                            VStack(spacing: 10) {
                                Image(systemName: "photo.badge.exclamationmark")
                                    .font(.system(size: 28, weight: .semibold))
                                Text("Unable to Render Diagram")
                                    .font(.headline)
                                Text(errorMessage)
                                    .font(.subheadline)
                                    .multilineTextAlignment(.center)
                            }
                            .foregroundStyle(.secondary)
                        } else {
                            ProgressView()
                                .frame(maxWidth: .infinity, minHeight: 220)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .aspectRatio(
                        ScrambleDiagramView.diagramAspectRatio(for: puzzleKey),
                        contentMode: .fit
                    )
                    .modifier(ScrambleDetailSeparator())

                    Text(scramble)
                        .font(fontDesign.font(size: min(max(fontSize, 14), 32), style: fontStyle))
                        .compatibleFontWidth(fontDesign)
                        .foregroundStyle(.primary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity)
                        .selectableContent()
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 16)
                .frame(minHeight: proxy.size.height, alignment: .center)
            }
        }
        .background(Color(uiColor: .systemBackground).ignoresSafeArea())
        .compatibleSoftScrollEdgeEffect()
        .navigationTitle("scramble.viewer_title")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark")
                }
                .accessibilityLabel(Text("common.close"))
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    showingShareChoice = true
                } label: {
                    Image(systemName: "square.and.arrow.up")
                }
                .disabled(image == nil)
                .accessibilityLabel(Text("common.share"))
            }
        }
        .confirmationDialog("common.share", isPresented: $showingShareChoice) {
            Button("share.diagram_only") { share(.diagramOnly) }
            Button("share.diagram_and_scramble") { share(.withScramble) }
            Button("common.cancel", role: .cancel) { }
        }
        .sheet(item: $sharedImage) { item in
            SystemShareSheet(items: [item.image])
        }
        .task(id: "\(puzzleKey)|\(scramble)|\(colorScheme)") {
            do {
                image = try await ScrambleExportRenderer.diagramForDisplay(
                    puzzleKey: puzzleKey,
                    scramble: scramble,
                    colorScheme: colorScheme
                )
                errorMessage = nil
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }

    private func share(_ kind: ScrambleExportKind) {
        Task {
            do {
                let rendered = try await ScrambleExportRenderer.render(
                    puzzleKey: puzzleKey,
                    scramble: scramble,
                    colorScheme: colorScheme,
                    kind: kind,
                    appearance: exportAppearance
                )
                sharedImage = ScrambleSharedImage(image: rendered)
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }
}

private struct ScrambleSharedImage: Identifiable {
    let id = UUID()
    let image: UIImage
}

@MainActor
enum ScrambleExportRenderer {
    /// Viewing follows the surrounding native appearance; export backgrounds
    /// belong only to copy/save/share, never to the on-screen diagram.
    static func diagramForDisplay(puzzleKey: String, scramble: String, colorScheme: String) async throws -> UIImage {
        try await ScrambleDiagramImageRenderer.render(puzzleKey: puzzleKey, scramble: scramble, colorScheme: colorScheme)
    }

    static func render(
        puzzleKey: String,
        scramble: String,
        colorScheme: String,
        kind: ScrambleExportKind,
        appearance: ScrambleExportAppearance
    ) async throws -> UIImage {
        let diagram = try await ScrambleDiagramImageRenderer.render(
            puzzleKey: puzzleKey,
            scramble: scramble,
            colorScheme: colorScheme
        )
        switch appearance {
        case .timer(let configuration):
            return try TimerScrambleCompositeRenderer.render(
                diagram: diagram,
                scramble: kind == .withScramble ? scramble : nil,
                configuration: configuration
            )
        case .solveDetail(let background):
            guard kind == .withScramble else {
                return try renderSolveDiagram(diagram, background: background)
            }
            return try ScrambleCompositeImageRenderer.render(
                diagram: diagram,
                scramble: scramble,
                font: .systemFont(ofSize: 22, weight: .medium),
                background: background
            )
        }
    }

    private static func renderSolveDiagram(
        _ diagram: UIImage,
        background: SolveShareBackground
    ) throws -> UIImage {
        let content = SolveDiagramExportView(diagram: diagram, background: background)
            .frame(width: 720)
        return try ImageExportRenderUtility.render(
            content,
            width: 720,
            isOpaque: true,
            fallbackBackground: background.uiColor
        )
    }
}

@MainActor
enum TimerScrambleCompositeRenderer {
    static func render(
        diagram: UIImage,
        scramble: String?,
        configuration: TimerScrambleExportConfiguration
    ) throws -> UIImage {
        let content = TimerScrambleExportView(
            diagram: diagram,
            scramble: scramble,
            configuration: configuration
        )
        .frame(width: 720)
        .environment(\.colorScheme, configuration.colorScheme)
        return try ImageExportRenderUtility.render(
            content,
            width: 720,
            isOpaque: true,
            fallbackBackground: configuration.colorScheme == .dark ? .black : .white
        )
    }
}

private struct TimerScrambleExportView: View {
    let diagram: UIImage
    let scramble: String?
    let configuration: TimerScrambleExportConfiguration

    private let contentWidth: CGFloat = 640
    private let maximumDiagramHeight: CGFloat = 540

    var body: some View {
        VStack(spacing: scramble == nil ? 0 : 28) {
            Image(uiImage: diagram)
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .frame(
                    width: fittedDiagramSize.width,
                    height: fittedDiagramSize.height
                )

            if let scramble, !scramble.isEmpty {
                notation(scramble)
                    .multilineTextAlignment(.center)
                    .lineSpacing(4)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(width: contentWidth)
            }
        }
        .padding(40)
        .frame(width: 720)
        .background { exportBackground }
        .clipped()
    }

    @ViewBuilder
    private func notation(_ scramble: String) -> some View {
        let fontSize = TimerScrambleExportLayout.notationFontSize(
            for: scramble,
            configuration: configuration,
            availableWidth: contentWidth
        )
        let text = Text(scramble)
            .font(
                configuration.fontDesign.font(
                    size: fontSize,
                    style: configuration.fontStyle
                )
            )
            .compatibleFontWidth(configuration.fontDesign)

        switch configuration.textAppearance.style {
        case .system, .photo:
            text.foregroundStyle(.primary)
        case .color:
            text.foregroundStyle(
                configuration.textAppearance.color(for: configuration.colorScheme)
            )
        case .gradient:
            let gradient = configuration.textAppearance.gradient(for: configuration.colorScheme)
            text.foregroundStyle(
                LinearGradient(
                    gradient: Gradient(stops: gradient.resolvedStops),
                    startPoint: gradientStartPoint(angle: gradient.angle),
                    endPoint: gradientEndPoint(angle: gradient.angle)
                )
            )
        }
    }

    @ViewBuilder
    private var exportBackground: some View {
        ZStack {
            configuration.colorScheme == .dark ? Color.black : Color.white

            switch configuration.backgroundAppearance.style {
            case .system:
                Color.clear
            case .color:
                configuration.backgroundAppearance.color(for: configuration.colorScheme)
            case .gradient:
                let gradient = configuration.backgroundAppearance.gradient(for: configuration.colorScheme)
                LinearGradient(
                    gradient: Gradient(stops: gradient.resolvedStops),
                    startPoint: gradientStartPoint(angle: gradient.angle),
                    endPoint: gradientEndPoint(angle: gradient.angle)
                )
            case .photo:
                if let image = configuration.backgroundImage {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                }
            }
        }
    }

    private var fittedDiagramSize: CGSize {
        guard diagram.size.width > 0, diagram.size.height > 0 else {
            return CGSize(width: contentWidth, height: maximumDiagramHeight)
        }
        let scale = min(
            contentWidth / diagram.size.width,
            maximumDiagramHeight / diagram.size.height
        )
        return CGSize(width: diagram.size.width * scale, height: diagram.size.height * scale)
    }

    private func gradientStartPoint(angle: Double) -> UnitPoint {
        let radians = angle * .pi / 180
        return UnitPoint(x: 0.5 - cos(radians) * 0.5, y: 0.5 - sin(radians) * 0.5)
    }

    private func gradientEndPoint(angle: Double) -> UnitPoint {
        let radians = angle * .pi / 180
        return UnitPoint(x: 0.5 + cos(radians) * 0.5, y: 0.5 + sin(radians) * 0.5)
    }
}

@MainActor
enum SolveShareRenderer {
    static func render(
        sample: SessionSolveSample,
        position: Int?,
        puzzleKey: String?,
        comment: String,
        decimals: Int,
        contentKind: SolveShareContentKind = .solveCard,
        background: SolveShareBackground = .light
    ) async throws -> UIImage {
        let diagram: UIImage?
        if let puzzleKey, !sample.scramble.isEmpty {
            let colorSchemeData = UserDefaults.standard.data(forKey: "scrambleDiagramColorSchemeData")
            let colorScheme = ScrambleColorConfiguration.decode(from: colorSchemeData)
                .schemeString(for: puzzleKey)
            diagram = try await ScrambleDiagramImageRenderer.render(
                puzzleKey: puzzleKey,
                scramble: sample.scramble,
                colorScheme: colorScheme
            )
        } else {
            diagram = nil
        }

        let eventName = PuzzleEvent(rawValue: sample.eventRawValue)
            .map { currentAppLocalizedString($0.localizationKey) }

        switch contentKind {
        case .solveCard:
            let content = SolveShareCardView(
                solveNumber: position,
                time: SolveMetrics.displayTime(for: sample, decimals: decimals),
                penalty: penaltyText(for: sample),
                eventName: eventName,
                comment: comment.trimmingCharacters(in: .whitespacesAndNewlines),
                diagram: diagram,
                scramble: sample.scramble,
                background: background
            )
            .frame(width: 720)
            return try ImageExportRenderUtility.render(
                content,
                width: 720,
                isOpaque: background.isOpaque,
                fallbackBackground: background.uiColor
            )

        case .diagramOnly:
            guard let diagram else { throw ContentImageActionError.unavailable }
            let content = SolveDiagramExportView(diagram: diagram, background: background)
                .frame(width: 720)
            return try ImageExportRenderUtility.render(
                content,
                width: 720,
                isOpaque: true,
                fallbackBackground: background.uiColor
            )

        case .diagramAndScramble:
            guard let diagram else { throw ContentImageActionError.unavailable }
            return try ScrambleCompositeImageRenderer.render(
                diagram: diagram,
                scramble: sample.scramble,
                font: .systemFont(ofSize: 22, weight: .medium),
                background: background
            )
        }
    }

    private static func penaltyText(for sample: SessionSolveSample) -> String? {
        switch SolveResult(rawValue: sample.resultRaw) ?? .solved {
        case .solved:
            return nil
        case .plusTwo:
            return "+2 penalty"
        case .dnf:
            return "DNF"
        }
    }
}

private struct SolveShareCardView: View {
    let solveNumber: Int?
    let time: String
    let penalty: String?
    let eventName: String?
    let comment: String
    let diagram: UIImage?
    let scramble: String
    let background: SolveShareBackground

    private var primary: Color { background.primaryTextColor }

    var body: some View {
        VStack(alignment: .leading, spacing: 28) {
            HStack(alignment: .firstTextBaseline) {
                if let solveNumber {
                    Text("#\(solveNumber)")
                        .font(.system(size: 24, weight: .semibold))
                        .foregroundStyle(primary.opacity(0.48))
                }

                Spacer(minLength: 18)

                if let eventName, !eventName.isEmpty {
                    Text(eventName)
                        .font(.system(size: 20, weight: .medium))
                        .foregroundStyle(primary.opacity(0.55))
                }
            }

            VStack(alignment: .leading, spacing: 8) {
                Text(time)
                    .font(.system(size: 76, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(primary)

                if let penalty {
                    Text(penalty)
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(primary.opacity(0.52))
                }
            }

            if !comment.isEmpty {
                Text(comment)
                    .font(.system(size: 23, weight: .regular))
                    .foregroundStyle(primary.opacity(0.76))
                    .fixedSize(horizontal: false, vertical: true)
            }

            if let diagram {
                Image(uiImage: diagram)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .frame(maxWidth: .infinity, maxHeight: 470)
            }

            if !scramble.isEmpty {
                Text(scramble)
                    .font(.system(size: 22, weight: .medium))
                    .foregroundStyle(primary.opacity(0.82))
                    .multilineTextAlignment(.leading)
                    .lineSpacing(4)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(48)
        .background(background.color)
    }
}

@MainActor
enum ScrambleCompositeImageRenderer {
    static func render(
        diagram: UIImage,
        scramble: String,
        font: UIFont,
        background: SolveShareBackground
    ) throws -> UIImage {
        let canvasWidth: CGFloat = 720
        let contentWidth: CGFloat = 640
        let maximumDiagramHeight: CGFloat = 540
        let outerPadding: CGFloat = 40
        let contentSpacing: CGFloat = 28

        let diagramSize = aspectFitSize(
            diagram.size,
            inside: CGSize(width: contentWidth, height: maximumDiagramHeight)
        )
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .center
        paragraph.lineSpacing = 4
        paragraph.lineBreakMode = .byWordWrapping
        let notationColor: UIColor = background == .dark ? .white : .black
        let notation = NSAttributedString(string: scramble, attributes: [
            .font: font,
            .foregroundColor: notationColor.withAlphaComponent(1),
            .paragraphStyle: paragraph
        ])
        let measuredText = notation.boundingRect(
            with: CGSize(width: contentWidth, height: CGFloat.greatestFiniteMagnitude),
            options: [.usesLineFragmentOrigin, .usesFontLeading],
            context: nil
        )
        let textHeight = max(ceil(measuredText.height), ceil(font.lineHeight))
        let canvasHeight = outerPadding + diagramSize.height + contentSpacing
            + textHeight + outerPadding
        let canvasSize = CGSize(width: canvasWidth, height: ceil(canvasHeight))

        let format = UIGraphicsImageRendererFormat()
        format.opaque = background.isOpaque
        format.scale = 2
        return UIGraphicsImageRenderer(size: canvasSize, format: format).image { context in
            if background.isOpaque {
                background.uiColor.setFill()
                context.fill(CGRect(origin: .zero, size: canvasSize))
            } else {
                context.cgContext.clear(CGRect(origin: .zero, size: canvasSize))
            }

            let diagramRect = CGRect(
                x: (canvasWidth - diagramSize.width) / 2,
                y: outerPadding,
                width: diagramSize.width,
                height: diagramSize.height
            )
            diagram.draw(in: diagramRect)

            let textRect = CGRect(
                x: outerPadding,
                y: diagramRect.maxY + contentSpacing,
                width: contentWidth,
                height: textHeight
            )
            notation.draw(
                with: textRect,
                options: [.usesLineFragmentOrigin, .usesFontLeading],
                context: nil
            )
        }
    }

    private static func aspectFitSize(_ source: CGSize, inside bounds: CGSize) -> CGSize {
        guard source.width > 0, source.height > 0 else { return bounds }
        let scale = min(bounds.width / source.width, bounds.height / source.height)
        return CGSize(width: source.width * scale, height: source.height * scale)
    }
}

private struct SolveDiagramExportView: View {
    let diagram: UIImage
    let background: SolveShareBackground

    var body: some View {
        Image(uiImage: diagram)
            .resizable()
            .interpolation(.high)
            .scaledToFit()
            .frame(maxWidth: 648, maxHeight: 540)
            .padding(36)
            .background(background.color)
    }
}

@MainActor
enum ImageExportRenderUtility {
    static func render<Content: View>(
        _ content: Content,
        width: CGFloat,
        isOpaque: Bool,
        fallbackBackground: UIColor,
        pixelScale: CGFloat = 2
    ) throws -> UIImage {
        let controller = UIHostingController(rootView: content)
        controller.view.backgroundColor = fallbackBackground
        let measured = controller.sizeThatFits(
            in: CGSize(width: width, height: CGFloat.greatestFiniteMagnitude)
        )
        let size = CGSize(width: width, height: max(1, ceil(measured.height)))
        controller.view.bounds = CGRect(origin: .zero, size: size)
        controller.view.layoutIfNeeded()

        if #available(iOS 16.0, *) {
            let renderer = ImageRenderer(content: content)
            renderer.proposedSize = ProposedViewSize(width: size.width, height: size.height)
            renderer.scale = pixelScale
            renderer.isOpaque = isOpaque
            guard let image = renderer.uiImage else { throw ContentImageActionError.unavailable }
            return image
        }

        let format = UIGraphicsImageRendererFormat()
        format.opaque = isOpaque
        format.scale = pixelScale
        return UIGraphicsImageRenderer(size: size, format: format).image { _ in
            controller.view.drawHierarchy(in: controller.view.bounds, afterScreenUpdates: true)
        }
    }
}

private extension SolveShareBackground {
    var uiColor: UIColor {
        switch self {
        case .light: return UIColor(red: 0.965, green: 0.965, blue: 0.975, alpha: 1)
        case .dark: return UIColor(red: 0.075, green: 0.08, blue: 0.095, alpha: 1)
        }
    }
}

@MainActor
enum ScrambleDiagramImageRenderer {
    static func render(puzzleKey: String, scramble: String, colorScheme: String,
                       strokeScale: Double? = nil) async throws -> UIImage {
        let stroke = strokeScale ?? (DiagramStrokeStyle(rawValue: UserDefaults.standard.string(
            forKey: "scrambleDiagramStrokeStyle") ?? "thin") ?? .thin).scale
        guard let geometry = await NativeScrambleDiagramRenderer.prepare(
            puzzleKey: puzzleKey, scramble: scramble, colorScheme: colorScheme,
            strokeScale: stroke, scale: 2
        ) else {
            try Task.checkCancellation()
            throw ContentImageActionError.unavailable
        }
        let worker = Task.detached(priority: .userInitiated) { () -> CGImage? in
            guard !Task.isCancelled else { return nil }
            return geometry.rasterize()
        }
        let image = await withTaskCancellationHandler(operation: { await worker.value },
                                                       onCancel: { worker.cancel() })
        try Task.checkCancellation()
        guard let image else { throw ContentImageActionError.unavailable }
        return UIImage(cgImage: image, scale: 2, orientation: .up)
    }
}

nonisolated enum ScrambleDiagramResources {
    static let moduleNames = [
        "main", "mathlib", "raster_geometry", "fto_state", "cubes/fto", "cubes/nnn",
        "cubes/clk", "cubes/megaminx", "cubes/pyraminx", "cubes/skewb", "cubes/squareone"
    ]
    private static let sources = Dictionary(uniqueKeysWithValues: moduleNames.map { ($0, loadJavaScript(relativePath: "\($0).js")) })
    static func source(for name: String) -> String? { sources[name] }
    static let vectorCanvas = loadJavaScript(relativePath: "vector_canvas.js")
    static func prewarm() { _ = sources; _ = vectorCanvas }

    private static func loadJavaScript(relativePath: String) -> String {
        for candidate in resourceCandidates(relativePath: relativePath) {
            if let url = candidate, let content = try? String(contentsOf: url, encoding: .utf8) {
                return content
            }
        }
        return ""
    }

    private static func resourceCandidates(relativePath: String) -> [URL?] {
        let relative = relativePath.split(separator: "/").map(String.init)
        let fileName = relative.last
        let base = Bundle.main.resourceURL
        let drawScramble = base?.appendingPathComponent("DrawScramble", isDirectory: true)
        let resourcesDrawScramble = base?.appendingPathComponent("Resources/DrawScramble", isDirectory: true)

        func append(_ root: URL?) -> URL? {
            relative.reduce(root) { partial, component in
                partial?.appendingPathComponent(component, isDirectory: false)
            }
        }

        return [
            append(drawScramble),
            append(resourcesDrawScramble),
            drawScramble.flatMap { root in fileName.map { root.appendingPathComponent($0, isDirectory: false) } },
            resourcesDrawScramble.flatMap { root in fileName.map { root.appendingPathComponent($0, isDirectory: false) } },
            append(base)
        ] + [base.flatMap { root in fileName.map { root.appendingPathComponent($0, isDirectory: false) } }]
    }

}
#endif
