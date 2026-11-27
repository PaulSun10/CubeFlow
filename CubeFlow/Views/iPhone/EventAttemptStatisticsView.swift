#if os(iOS)
import Charts
import SwiftUI
import UIKit

nonisolated struct EventAttemptStatistics: Sendable {
    let fmc: [EventAttempt]
    let multiBlind: [EventAttempt]
    let pausedFMCCount: Int

    init(samples: [SessionSolveSample]) {
        let attempts = samples.compactMap(\.eventAttempt)
        fmc = attempts.filter { $0.isFMCOutcome && $0.pausedDuration == nil }
        pausedFMCCount = attempts.filter { $0.isFMCOutcome && $0.pausedDuration != nil }.count
        multiBlind = attempts.filter { !$0.isFMCOutcome }
    }

    var isEmpty: Bool { fmc.isEmpty && multiBlind.isEmpty && pausedFMCCount == 0 }
    var bestFMC: EventAttempt? {
        fmc.filter { $0.validMoveCount != nil }.min { ($0.validMoveCount ?? 0) < ($1.validMoveCount ?? 0) }
    }
    var bestMultiBlind: EventAttempt? {
        multiBlind.filter { !$0.isDNF }.min { $0.ranksAhead(of: $1) }
    }
    var hasFMCMean: Bool { fmc.count >= 3 }
    var recentFMCMean: Double? {
        guard hasFMCMean else { return nil }
        let counts = fmc.prefix(3).compactMap(\.validMoveCount)
        guard counts.count == 3 else { return .nan }
        return (Double(counts.reduce(0, +)) / 3 * 100).rounded() / 100
    }
    var fmcMeanText: String? {
        recentFMCMean.map { mean in
            mean.isNaN ? currentAppLocalizedString("common.dnf")
                : String(format: currentAppLocalizedString("event_attempt.moves_format"),
                         mean.formatted(.number.precision(.fractionLength(2))))
        }
    }
}

extension EventAttempt {
    nonisolated var isFMCOutcome: Bool {
        if case .fewestMoves = outcome { return true }
        return false
    }
    nonisolated var validMoveCount: Int? {
        guard case .fewestMoves(_, let moves, true) = outcome else { return nil }
        return moves
    }
}

struct EventAttemptStatisticsSections: View {
    let statistics: EventAttemptStatistics
    let open: (UUID) -> Void
    var allowsOpening = true

    var body: some View {
        if !statistics.fmc.isEmpty {
            Section(currentAppLocalizedString("event_attempt.fmc")) {
                bestRow(statistics.bestFMC)
                if let mean = statistics.recentFMCMean {
                    let value = mean.isNaN ? currentAppLocalizedString("common.dnf")
                        : String(format: currentAppLocalizedString("event_attempt.moves_format"),
                                 mean.formatted(.number.precision(.fractionLength(2))))
                    LabeledContentCompat(title: currentAppLocalizedString("data.mo3"), value: value)
                }
                if #available(iOS 16.0, *) {
                    let latest = Array(statistics.fmc.prefix(100).reversed())
                    let data = latest.enumerated().compactMap { index, attempt in
                        attempt.validMoveCount.map { Datum(index: index + 1, moves: $0) }
                    }
                    if !data.isEmpty {
                        Chart(data) { sample in
                            PointMark(x: .value(currentAppLocalizedString("event_attempt.fmc"), sample.index),
                                      y: .value(currentAppLocalizedString("event_attempt.obtm"), sample.moves))
                        }
                        .frame(height: 130)
                    }
                }
            }
        }
        if !statistics.multiBlind.isEmpty {
            Section(currentAppLocalizedString("event_attempt.multi_blind")) {
                bestRow(statistics.bestMultiBlind)
            }
        }
        if statistics.pausedFMCCount > 0 {
            Section {
                LabeledContentCompat(title: currentAppLocalizedString("event_attempt.paused_practice"),
                                     value: NumeralPresentation.formatInteger(statistics.pausedFMCCount))
            }
        }
    }

    private struct Datum: Identifiable {
        let index: Int
        let moves: Int
        var id: Int { index }
    }

    @ViewBuilder private func bestRow(_ attempt: EventAttempt?) -> some View {
        if let attempt, allowsOpening {
            Button { open(attempt.id) } label: {
                LabeledContentCompat(title: currentAppLocalizedString("common.best"), value: bestValue(attempt))
            }
        } else {
            LabeledContentCompat(title: currentAppLocalizedString("common.best"),
                                 value: attempt.map(bestValue) ?? currentAppLocalizedString("common.dnf"))
        }
    }

    private func bestValue(_ attempt: EventAttempt) -> String {
        guard let points = attempt.points else { return attempt.summary() }
        return attempt.summary() + " · " + NumeralPresentation.formatInteger(points) + " " +
            currentAppLocalizedString("event_attempt.points") + " · " +
            SolveMetrics.formatTime(attempt.officialMultiBlindTime, decimals: 0)
    }
}

private struct LabeledContentCompat: View {
    let title: String
    let value: String

    var body: some View {
        HStack {
            Text(title)
            Spacer()
            Text(value).monospacedDigit()
        }
    }
}

struct StatisticsImageShareButton: View {
    let card: StatisticsShareCard
    @State private var presentation: Presentation?
    @State private var failed = false
    @Environment(\.colorScheme) private var scheme

    private struct Presentation: Identifiable {
        let id = UUID()
        let image: UIImage
    }

    var body: some View {
        Button {
            do {
                let background: UIColor = scheme == .dark ? .black : .white
                let image = try ImageExportRenderUtility.render(card.environment(\.colorScheme, scheme),
                    width: 560, isOpaque: true, fallbackBackground: background)
                presentation = Presentation(image: image)
            } catch { failed = true }
        } label: {
            Image(systemName: "square.and.arrow.up")
        }
        .accessibilityLabel(currentAppLocalizedString("share.share"))
        .sheet(item: $presentation) { SystemShareSheet(items: [$0.image]) }
        .alert(currentAppLocalizedString("event_attempt.unavailable"), isPresented: $failed) {
            Button(currentAppLocalizedString("common.done"), role: .cancel) {}
        }
    }
}

struct StatisticsShareCard: View {
    let title: String
    let result: String
    let rows: [(title: String, value: String)]
    @Environment(\.colorScheme) private var scheme

    init(title: String, result: String, rows: [(String, String)]) {
        self.title = title
        self.result = result
        self.rows = rows
    }

    init(attempt: EventAttempt) {
        title = currentAppLocalizedString(attempt.titleKey)
        result = attempt.summary()
        var rows = [(currentAppLocalizedString("event_attempt.total_time"),
            SolveMetrics.formatTime(attempt.points == nil ? attempt.elapsed : attempt.officialMultiBlindTime, decimals: 0))]
        if let points = attempt.points {
            rows.append((currentAppLocalizedString("event_attempt.points"), NumeralPresentation.formatInteger(points)))
        } else if case .fewestMoves(let solution, _, _) = attempt.outcome {
            rows.append((currentAppLocalizedString("event_attempt.etm"), NumeralPresentation.formatInteger(solution.count)))
            if attempt.pausedDuration != nil {
                rows.append((currentAppLocalizedString("event_attempt.paused_practice"), ""))
            }
        }
        self.rows = rows
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text(title).font(.title2.weight(.semibold))
            Text(result).font(.system(size: 72, weight: .bold)).monospacedDigit()
                .minimumScaleFactor(0.5).lineLimit(1)
            Divider()
            ForEach(rows.indices, id: \.self) { index in
                LabeledContentCompat(title: rows[index].title, value: rows[index].value)
            }
            Text("CubeFlow").font(.headline).foregroundStyle(.secondary)
        }
        .padding(32)
        .frame(width: 560, alignment: .leading)
        .background(scheme == .dark ? Color.black : Color.white)
        .foregroundStyle(scheme == .dark ? Color.white : Color.black)
    }
}
#endif
