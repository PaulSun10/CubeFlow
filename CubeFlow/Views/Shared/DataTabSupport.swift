import Foundation

enum SessionSolveCountPhase: Equatable {
    case normal
    case selected
    case deselecting
}

struct RecordStatItem: Identifiable, Sendable {
    let metricRawValue: String
    let title: String
    let secondaryTitle: String?
    let value: String

    nonisolated var id: String { metricRawValue }
}

struct RecordSnapshot: Sendable {
    let sessionMeanText: String
    let sessionMeanSuffix: String?
    let bestTimeText: String
    let worstTimeText: String
    let currentStats: [RecordStatItem]
    let bestStats: [RecordStatItem]

    static let empty = RecordSnapshot(
        sessionMeanText: "",
        sessionMeanSuffix: nil,
        bestTimeText: "",
        worstTimeText: "",
        currentStats: [],
        bestStats: []
    )
}

struct SessionSolveSample: Identifiable, Sendable {
    private nonisolated final class AttemptBox: Sendable {
        let value: EventAttempt
        init(_ value: EventAttempt) { self.value = value }
    }

    let id: UUID
    let date: Date
    let time: Double
    let resultRaw: String
    let scramble: String
    let comment: String
    let eventRawValue: String
    let inputSourceRaw: String?
    private let attemptBox: AttemptBox?

    nonisolated init(id: UUID, date: Date, time: Double, resultRaw: String, scramble: String, comment: String, eventRawValue: String, inputSourceRaw: String? = nil, eventAttempt: EventAttempt? = nil) {
        self.id = id
        self.date = date
        self.time = time
        self.resultRaw = resultRaw
        self.scramble = scramble
        self.comment = comment
        self.eventRawValue = eventRawValue
        self.inputSourceRaw = inputSourceRaw
        attemptBox = eventAttempt.map(AttemptBox.init)
    }

    nonisolated var inputSource: SolveInputSource? { inputSourceRaw.flatMap(SolveInputSource.init(rawValue:)) }
    nonisolated var isEventAttempt: Bool { inputSourceRaw == EventAttempt.storageSource }
    nonisolated var eventAttempt: EventAttempt? { attemptBox?.value }

    nonisolated var adjustedTime: Double? {
        guard !isEventAttempt else { return nil }
        switch SolveResult(rawValue: resultRaw) ?? .solved {
        case .solved:
            return time
        case .plusTwo:
            return time + 2
        case .dnf:
            return nil
        }
    }
}

struct SessionSnapshotKey: Equatable, Sendable {
    let sessionID: UUID
    let solveCount: Int
    let languageCode: String
    let timeDecimals: Int
    var event: PuzzleEvent? = nil
    var revision = 0
}

nonisolated struct SolveStatisticsScope: Hashable, Sendable {
    let sessionID: UUID
    let event: PuzzleEvent
}

nonisolated enum DataEventSelectorVisibility {
    static func shows(events: Set<PuzzleEvent>, scramble: PuzzleEvent, viewed: PuzzleEvent) -> Bool {
        guard let only = events.first else { return false }
        return events.count > 1 || only != scramble || only != viewed
    }
}

nonisolated struct EventScopedSolveStatistics: Sendable {
    let history: [SessionSolveSample]
    let timed: [SessionSolveSample]
    let attempts: [SessionSolveSample]

    init(samples: [SessionSolveSample], event: PuzzleEvent) {
        let matching = samples.filter { event.matchesStatisticsEvent($0.eventRawValue) }
        history = matching
        if event.usesTypedAttemptStatistics {
            timed = []
            attempts = matching.filter {
                guard let attempt = $0.eventAttempt else { return false }
                return attempt.isFMCOutcome == (event == .threeByThreeFM)
            }
        } else {
            timed = matching.filter { !$0.isEventAttempt }
            attempts = []
        }
    }
}

struct SessionStatisticsSnapshot: Equatable, Sendable {
    let solveCount: Int
    let mean: Double?
    let best: Double?
    let currentAverages: [AverageListType: Double]

    static let empty = SessionStatisticsSnapshot(
        solveCount: 0,
        mean: nil,
        best: nil,
        currentAverages: [:]
    )

    nonisolated func currentAverage(for type: AverageListType) -> Double? {
        currentAverages[type]
    }
}

struct RecordAverageMetric: Identifiable, Sendable {
    enum Kind: Sendable {
        case meanOfThree
        case trimmed(Int)
        case percentage(Double)
    }

    let title: String
    let solveCount: Int
    let kind: Kind

    nonisolated var id: String { title }

    nonisolated func localizedTitle(languageCode: String) -> String {
        switch title {
        case "mo3":
            return dataTabLocalizedString(for: "data.mo3", languageCode: languageCode)
        case "ao5":
            return dataTabLocalizedString(for: "data.ao5", languageCode: languageCode)
        case "ao12":
            return dataTabLocalizedString(for: "data.ao12", languageCode: languageCode)
        case "ao50":
            return dataTabLocalizedString(for: "data.ao50", languageCode: languageCode)
        case "ao100":
            return dataTabLocalizedString(for: "data.ao100", languageCode: languageCode)
        case "ao500":
            return dataTabLocalizedString(for: "data.ao500", languageCode: languageCode)
        case "ao1000":
            return dataTabLocalizedString(for: "data.ao1000", languageCode: languageCode)
        case "ao5000":
            return dataTabLocalizedString(for: "data.ao5000", languageCode: languageCode)
        case "ao10000":
            return dataTabLocalizedString(for: "data.ao10000", languageCode: languageCode)
        default:
            return title
        }
    }

    nonisolated var trimCount: Int {
        switch kind {
        case .meanOfThree:
            return 0
        case .trimmed(let count):
            return count
        case .percentage(let percentage):
            return Int(Double(solveCount) * percentage)
        }
    }

    nonisolated func averageValue(from solves: [SessionSolveSample]) -> Double? {
        switch kind {
        case .meanOfThree:
            return SolveMetrics.averageValue(from: solves, trimmingCount: 0)
        case .trimmed(let trimmingCount):
            return SolveMetrics.averageValue(from: solves, trimmingCount: trimmingCount)
        case .percentage(let percentage):
            return SolveMetrics.percentageTrimmedAverage(from: solves, percentage: percentage)
        }
    }

    nonisolated static let defaultMetrics: [RecordAverageMetric] = [
        RecordAverageMetric(title: "mo3", solveCount: 3, kind: .meanOfThree),
        RecordAverageMetric(title: "ao5", solveCount: 5, kind: .trimmed(1)),
        RecordAverageMetric(title: "ao12", solveCount: 12, kind: .trimmed(1)),
        RecordAverageMetric(title: "ao50", solveCount: 50, kind: .percentage(0.05)),
        RecordAverageMetric(title: "ao100", solveCount: 100, kind: .percentage(0.05)),
        RecordAverageMetric(title: "ao500", solveCount: 500, kind: .percentage(0.05)),
        RecordAverageMetric(title: "ao1000", solveCount: 1000, kind: .percentage(0.05)),
        RecordAverageMetric(title: "ao5000", solveCount: 5000, kind: .percentage(0.05)),
        RecordAverageMetric(title: "ao10000", solveCount: 10000, kind: .percentage(0.05))
    ]
}

enum DataSegment: Sendable {
    case time
    case average
    case record

    nonisolated var segmentIndex: Int {
        switch self {
        case .time: 0
        case .average: 1
        case .record: 2
        }
    }
}

enum AverageListType: String, CaseIterable, Identifiable, Sendable {
    case mo3
    case ao5
    case ao12
    case ao50
    case ao100

    nonisolated var id: String { rawValue }

    nonisolated func title(languageCode: String) -> String {
        switch self {
        case .mo3:
            return dataTabLocalizedString(for: "data.mo3", languageCode: languageCode)
        case .ao5:
            return dataTabLocalizedString(for: "data.ao5", languageCode: languageCode)
        case .ao12:
            return dataTabLocalizedString(for: "data.ao12", languageCode: languageCode)
        case .ao50:
            return dataTabLocalizedString(for: "data.ao50", languageCode: languageCode)
        case .ao100:
            return dataTabLocalizedString(for: "data.ao100", languageCode: languageCode)
        }
    }

    nonisolated var solveCount: Int {
        switch self {
        case .mo3: 3
        case .ao5: 5
        case .ao12: 12
        case .ao50: 50
        case .ao100: 100
        }
    }

    nonisolated var trimmingCount: Int {
        switch self {
        case .mo3: 0
        case .ao5, .ao12: 1
        case .ao50: 2
        case .ao100: 5
        }
    }

    nonisolated var recordMetricKind: RecordAverageMetric.Kind {
        switch self {
        case .mo3:
            return .meanOfThree
        case .ao5, .ao12:
            return .trimmed(1)
        case .ao50, .ao100:
            return .percentage(0.05)
        }
    }

    nonisolated func currentValue(from solves: [SessionSolveSample]) -> Double? {
        guard solves.count >= solveCount else { return nil }
        let metric = RecordAverageMetric(
            title: rawValue,
            solveCount: solveCount,
            kind: recordMetricKind
        )
        return metric.averageValue(from: Array(solves.prefix(solveCount)))
    }
}

struct AverageListEntry: Identifiable, Sendable {
    let position: Int
    let date: Date
    let value: Double?
    let isPersonalBest: Bool
    private let window: ArraySlice<SessionSolveSample>
    nonisolated var solves: [SessionSolveSample] { Array(window) }

    nonisolated init(position: Int, date: Date, value: Double?, isPersonalBest: Bool, solves: [SessionSolveSample]) {
        self.init(position: position, date: date, value: value, isPersonalBest: isPersonalBest, window: solves[...])
    }
    nonisolated init(position: Int, date: Date, value: Double?, isPersonalBest: Bool, window: ArraySlice<SessionSolveSample>) {
        self.position = position; self.date = date; self.value = value
        self.isPersonalBest = isPersonalBest; self.window = window
    }

    nonisolated var id: Int { position }

    nonisolated var bestSolveID: UUID? {
        window
            .compactMap { solve -> (UUID, Double)? in
                guard let adjustedTime = solve.adjustedTime else { return nil }
                return (solve.id, adjustedTime)
            }
            .min { $0.1 < $1.1 }?.0
    }

    nonisolated var worstSolveID: UUID? {
        let dnfs = window.filter { $0.adjustedTime == nil }
        if let firstDNF = dnfs.first { return firstDNF.id }
        return window
            .compactMap { solve -> (UUID, Double)? in
                guard let adjustedTime = solve.adjustedTime else { return nil }
                return (solve.id, adjustedTime)
            }
            .max { $0.1 < $1.1 }?.0
    }
}

nonisolated func dataTabLocalizedString(for key: String, languageCode: String) -> String {
    appLocalizedString(key, languageCode: languageCode)
}

struct MetricEvaluation: Sendable {
    let currentValue: Double?
    let bestValue: Double?
    let windowValues: [Double?]
    let bestFiniteIndex: Int?
    var currentIsStrictlyBest = false
}

struct FenwickTree: Sendable {
    private var tree: [Double]

    nonisolated init(size: Int) {
        self.tree = Array(repeating: 0, count: max(0, size) + 1)
    }

    nonisolated mutating func add(index: Int, value: Double) {
        guard index >= 0 else { return }
        var treeIndex = index + 1
        while treeIndex < tree.count {
            tree[treeIndex] += value
            treeIndex += treeIndex & -treeIndex
        }
    }

    nonisolated func prefixSum(at treeIndex: Int) -> Double {
        guard !tree.isEmpty else { return 0 }
        if treeIndex <= 0 { return 0 }

        var index = min(treeIndex, tree.count - 1)
        var sum = 0.0
        while index > 0 {
            sum += tree[index]
            index -= index & -index
        }
        return sum
    }

    nonisolated func lowerBound(prefixSumAtLeast target: Double) -> Int {
        guard target > 0, tree.count > 1 else { return 1 }

        var index = 0
        var bit = 1
        while bit < tree.count {
            bit <<= 1
        }

        var remaining = target
        while bit > 0 {
            let next = index + bit
            if next < tree.count, tree[next] < remaining {
                index = next
                remaining -= tree[next]
            }
            bit >>= 1
        }

        return min(index + 1, tree.count - 1)
    }
}

enum DataTabComputation {
    nonisolated static func buildSessionStatisticsSnapshot(
        from solves: [SessionSolveSample]
    ) -> SessionStatisticsSnapshot {
        let validTimes = solves.compactMap(\.adjustedTime)
        let currentAverages = Dictionary(
            uniqueKeysWithValues: AverageListType.allCases.compactMap { type in
                type.currentValue(from: solves).map { (type, $0) }
            }
        )
        return SessionStatisticsSnapshot(
            solveCount: solves.count,
            mean: validTimes.isEmpty ? nil : validTimes.reduce(0, +) / Double(validTimes.count),
            best: validTimes.min(),
            currentAverages: currentAverages
        )
    }

    nonisolated static func buildAverageEntriesSnapshot(
        from solves: [SessionSolveSample],
        averageType: AverageListType
    ) -> [AverageListEntry] {
        guard solves.count >= averageType.solveCount else { return [] }
        let metric = RecordAverageMetric(
            title: averageType.rawValue,
            solveCount: averageType.solveCount,
            kind: averageType.recordMetricKind
        )
        let evaluation = evaluateRecordMetric(metric: metric, solves: solves, includeWindowValues: true)
        let values = evaluation.windowValues
        let totalWindows = values.count

        var personalBestIndices = Set<Int>()
        var bestValue: Double?
        for index in values.indices.reversed() {
            guard let value = values[index], !value.isNaN else { continue }
            if bestValue == nil || value < bestValue! {
                bestValue = value
                personalBestIndices.insert(index)
            }
        }

        return values.enumerated().map { index, value in
            return AverageListEntry(
                position: totalWindows - index,
                date: solves[index].date,
                value: value,
                isPersonalBest: personalBestIndices.contains(index),
                window: solves[index..<(index + averageType.solveCount)]
            )
        }
    }

    nonisolated static func buildRecordSnapshotData(
        from solves: [SessionSolveSample],
        notAvailable: String,
        languageCode: String,
        timeDecimals: Int
    ) -> RecordSnapshot {
        buildRecordSnapshotData(from: solves, notAvailable: notAvailable, languageCode: languageCode,
            timeDecimals: timeDecimals, checkCancellation: {})
    }

    nonisolated static func buildRecordSnapshotData(
        from solves: [SessionSolveSample],
        notAvailable: String,
        languageCode: String,
        timeDecimals: Int,
        checkCancellation: () throws -> Void
    ) rethrows -> RecordSnapshot {
        try checkCancellation()
        let availableMetrics = RecordAverageMetric.defaultMetrics.filter { solves.count >= $0.solveCount }
        let validTimes = solves.compactMap { $0.adjustedTime }
        let validCount = validTimes.count
        let sessionStatistics = buildSessionStatisticsSnapshot(from: solves)

        let evaluations = zip(availableMetrics, try evaluateRecordSummaries(
            metrics: availableMetrics, solves: solves, checkCancellation: checkCancellation))
        try checkCancellation()

        var currentStats: [RecordStatItem] = []
        if let currentSingle = solves.first {
            currentStats.append(
                RecordStatItem(
                    metricRawValue: "single",
                    title: dataTabLocalizedString(for: "data.single", languageCode: languageCode),
                    secondaryTitle: nil,
                    value: SolveMetrics.displayTime(for: currentSingle, decimals: timeDecimals)
                )
            )
        }
        currentStats += evaluations.compactMap { metric, evaluation -> RecordStatItem? in
            let value = AverageListType(rawValue: metric.title)
                .flatMap { sessionStatistics.currentAverage(for: $0) }
                ?? evaluation.currentValue
            guard let value else { return nil }
            let currentWindow = Array(solves.prefix(metric.solveCount))
            return RecordStatItem(
                metricRawValue: metric.title,
                title: metric.localizedTitle(languageCode: languageCode),
                secondaryTitle: standardDeviationLabel(
                    solves: currentWindow,
                    trimmingCount: metric.trimCount,
                    decimals: timeDecimals
                ),
                value: SolveMetrics.formatAverage(value, decimals: timeDecimals)
            )
        }

        var bestStats: [RecordStatItem] = []
        if let bestSingle = solves.compactMap({ solve -> (SessionSolveSample, Double)? in
            guard let value = solve.adjustedTime else { return nil }
            return (solve, value)
        }).min(by: { $0.1 < $1.1 })?.0 {
            bestStats.append(
                RecordStatItem(
                    metricRawValue: "single",
                    title: dataTabLocalizedString(for: "data.single", languageCode: languageCode),
                    secondaryTitle: nil,
                    value: SolveMetrics.displayTime(for: bestSingle, decimals: timeDecimals)
                )
            )
        }
        bestStats += evaluations.compactMap { metric, evaluation -> RecordStatItem? in
            guard let bestValue = evaluation.bestValue else { return nil }
            let bestWindow = evaluation.bestFiniteIndex.map {
                Array(solves[$0..<($0 + metric.solveCount)])
            } ?? []
            return RecordStatItem(
                metricRawValue: metric.title,
                title: metric.localizedTitle(languageCode: languageCode),
                secondaryTitle: standardDeviationLabel(
                    solves: bestWindow,
                    trimmingCount: metric.trimCount,
                    decimals: timeDecimals
                ),
                value: SolveMetrics.formatAverage(bestValue, decimals: timeDecimals)
            )
        }

        return RecordSnapshot(
            sessionMeanText: sessionStatistics.mean
                .map { SolveMetrics.formatTime($0, decimals: timeDecimals) }
                ?? notAvailable,
            sessionMeanSuffix: validCount < solves.count
                ? "(\(NumeralPresentation.formatInteger(validCount))/\(NumeralPresentation.formatInteger(solves.count)))"
                : nil,
            bestTimeText: sessionStatistics.best.map { SolveMetrics.formatTime($0, decimals: timeDecimals) } ?? notAvailable,
            worstTimeText: validTimes.max().map { SolveMetrics.formatTime($0, decimals: timeDecimals) } ?? notAvailable,
            currentStats: currentStats,
            bestStats: bestStats
        )
    }

    nonisolated private static func standardDeviationLabel(
        solves: [SessionSolveSample],
        trimmingCount: Int,
        decimals: Int
    ) -> String? {
        SolveMetrics.standardDeviation(from: solves, trimmingCount: trimmingCount).map {
            "(σ = \(SolveMetrics.formatTime($0, decimals: decimals)))"
        }
    }

    private struct MetricInput {
        let distinctValues: [Double]
        // Fenwick ranks are one-based. Zero means a DNF or unrankable value.
        let solveRanks: [Int]

        nonisolated init(_ solves: [SessionSolveSample]) {
            let times = solves.map(\.adjustedTime)
            distinctValues = Set(times.lazy.compactMap { $0 }).sorted()
            let valueToIndex = Dictionary(uniqueKeysWithValues: distinctValues.enumerated().map { ($1, $0 + 1) })
            solveRanks = times.map { $0.flatMap { valueToIndex[$0] } ?? 0 }
        }
    }

    nonisolated static func evaluateRecordSummaries(metrics: [RecordAverageMetric], solves: [SessionSolveSample]) -> [MetricEvaluation] {
        evaluateRecordSummaries(metrics: metrics, solves: solves, checkCancellation: {})
    }

    nonisolated private static func evaluateRecordSummaries(
        metrics: [RecordAverageMetric], solves: [SessionSolveSample], checkCancellation: () throws -> Void
    ) rethrows -> [MetricEvaluation] {
        guard !metrics.isEmpty else { return [] }
        try checkCancellation()
        let input = MetricInput(solves)
        return try metrics.map {
            try evaluateRecordMetric(metric: $0, solves: solves, includeWindowValues: false,
                input: input, checkCancellation: checkCancellation)
        }
    }

    nonisolated static func evaluateRecordMetric(
        metric: RecordAverageMetric,
        solves: [SessionSolveSample],
        includeWindowValues: Bool
    ) -> MetricEvaluation {
        evaluateRecordMetric(metric: metric, solves: solves, includeWindowValues: includeWindowValues,
            input: nil, checkCancellation: {})
    }

    nonisolated private static func evaluateRecordMetric(
        metric: RecordAverageMetric,
        solves: [SessionSolveSample],
        includeWindowValues: Bool,
        input: MetricInput?,
        checkCancellation: () throws -> Void
    ) rethrows -> MetricEvaluation {
    try checkCancellation()
    guard solves.count >= metric.solveCount else {
        return MetricEvaluation(currentValue: nil, bestValue: nil, windowValues: [], bestFiniteIndex: nil)
    }

    let trimCount = metric.trimCount
    guard trimCount * 2 < metric.solveCount else {
        return MetricEvaluation(currentValue: nil, bestValue: nil, windowValues: [], bestFiniteIndex: nil)
    }

    let input = input ?? MetricInput(solves)
    let distinctValues = input.distinctValues
    let solveRanks = input.solveRanks
    var countsTree = FenwickTree(size: distinctValues.count)
    var sumsTree = FenwickTree(size: distinctValues.count)
    var finiteCount = 0
    var finiteSum = 0.0
    var dnfCount = 0

    func add(_ index: Int) {
        guard index != 0 else {
            dnfCount += 1
            return
        }
        let adjusted = distinctValues[index - 1]
        countsTree.add(index: index - 1, value: 1)
        sumsTree.add(index: index - 1, value: adjusted)
        finiteCount += 1
        finiteSum += adjusted
    }

    func remove(_ index: Int) {
        guard index != 0 else {
            dnfCount -= 1
            return
        }
        let adjusted = distinctValues[index - 1]
        countsTree.add(index: index - 1, value: -1)
        sumsTree.add(index: index - 1, value: -adjusted)
        finiteCount -= 1
        finiteSum -= adjusted
    }

    func sumOfSmallest(_ count: Int) -> Double {
        guard count > 0 else { return 0 }
        let searchOrder = Double(count)
        let treeIndex = countsTree.lowerBound(prefixSumAtLeast: searchOrder)
        let prefixCountBefore = countsTree.prefixSum(at: treeIndex - 1)
        let prefixSumBefore = sumsTree.prefixSum(at: treeIndex - 1)
        let remaining = searchOrder - prefixCountBefore
        let valueAtIndex = distinctValues[treeIndex - 1]
        return prefixSumBefore + remaining * valueAtIndex
    }

    func currentWindowValue() -> Double? {
        if dnfCount > trimCount {
            return Double.nan
        }

        let smallestTrimSum = sumOfSmallest(trimCount)
        let largestFiniteTrimCount = max(0, trimCount - dnfCount)
        let largestTrimSum: Double
        if largestFiniteTrimCount > 0 {
            largestTrimSum = finiteSum - sumOfSmallest(finiteCount - largestFiniteTrimCount)
        } else {
            largestTrimSum = 0
        }

        let trimmedCount = metric.solveCount - (trimCount * 2)
        guard trimmedCount > 0 else { return nil }
        return (finiteSum - smallestTrimSum - largestTrimSum) / Double(trimmedCount)
    }

    for (index, rank) in solveRanks.prefix(metric.solveCount).enumerated() {
        if index.isMultiple(of: 256) { try checkCancellation() }
        add(rank)
    }

    var windowValues: [Double?] = []
    if includeWindowValues { windowValues.reserveCapacity(solves.count - metric.solveCount + 1) }
    let firstValue = currentWindowValue()
    if includeWindowValues {
        windowValues.append(firstValue)
    }

    var bestValue = firstValue
    var bestFiniteValue = firstValue.flatMap { $0.isFinite ? $0 : nil } ?? .infinity
    var bestFiniteIndex: Int? = bestFiniteValue.isFinite ? 0 : nil
    var currentIsStrictlyBest = !includeWindowValues && bestFiniteValue.isFinite

    if solves.count > metric.solveCount {
        for startIndex in 1...(solves.count - metric.solveCount) {
            if startIndex.isMultiple(of: 256) { try checkCancellation() }
            remove(solveRanks[startIndex - 1])
            add(solveRanks[startIndex + metric.solveCount - 1])

            let value = currentWindowValue()
            if currentIsStrictlyBest, let value, let firstValue, value.isFinite, value <= firstValue {
                currentIsStrictlyBest = false
            }
            if includeWindowValues {
                windowValues.append(value)
            } else if let value, value.isFinite, value < bestFiniteValue {
                bestFiniteIndex = startIndex
                bestFiniteValue = value
            }

            switch (bestValue, value) {
            case (nil, let newValue):
                bestValue = newValue
            case (let existing?, let newValue?):
                if existing.isNaN {
                    bestValue = newValue
                } else if !newValue.isNaN, newValue < existing {
                    bestValue = newValue
                }
            default:
                break
            }
        }
    }

    let currentValue = includeWindowValues ? windowValues.first ?? firstValue : firstValue
    return MetricEvaluation(
        currentValue: currentValue,
        bestValue: bestValue,
        windowValues: windowValues,
        bestFiniteIndex: includeWindowValues ? nil : bestFiniteIndex,
        currentIsStrictlyBest: currentIsStrictlyBest
    )
    }
}
