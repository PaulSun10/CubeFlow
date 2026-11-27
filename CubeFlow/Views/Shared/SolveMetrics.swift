import Foundation

enum SolveMetrics {
    typealias AverageRank = (value: Double, isDNF: Bool)

    nonisolated static func formatOfficialSingle(
        _ seconds: Double, decimals: Int, numeralScope: NumeralScope = .app,
        numeralPreferences: NumeralPreferencesSnapshot? = nil
    ) -> String {
        formatTime(seconds, decimals: seconds >= 600 ? 0 : min(decimals, 2),
                   numeralScope: numeralScope, numeralPreferences: numeralPreferences)
    }

    // Practice history retains the user's selected sub-second display precision.
    private nonisolated static func formatPracticeSingle(
        _ seconds: Double, decimals: Int, numeralScope: NumeralScope,
        numeralPreferences: NumeralPreferencesSnapshot?
    ) -> String {
        formatTime(seconds, decimals: seconds >= 600 ? 0 : decimals,
                   numeralScope: numeralScope, numeralPreferences: numeralPreferences)
    }

    nonisolated static func formatTime(
        _ seconds: Double,
        decimals: Int,
        numeralScope: NumeralScope = .app,
        numeralPreferences: NumeralPreferencesSnapshot? = nil
    ) -> String {
        guard seconds.isFinite else {
            return seconds.isNaN
                ? currentAppLocalizedString("common.dnf")
                : currentAppLocalizedString("common.not_available")
        }

        let precision = max(0, decimals)
        let scale = pow(10.0, Double(precision))
        let clampedSeconds = floor(max(0, seconds) * scale) / scale
        let rawValue: String
        if clampedSeconds < 60 {
            rawValue = String(format: "%.\(precision)f", clampedSeconds)
        } else {
            let totalMinutes = Int(clampedSeconds / 60)
            let secondsRemainder = clampedSeconds - Double(totalMinutes * 60)
            let secondsWidth = precision > 0 ? precision + 3 : 2
            let secondsText = String(format: "%0\(secondsWidth).\(precision)f", secondsRemainder)

            if totalMinutes < 60 {
                rawValue = "\(totalMinutes):\(secondsText)"
            } else {
                let hours = totalMinutes / 60
                let minutes = totalMinutes % 60
                rawValue = String(format: "%d:%02d:%@", hours, minutes, secondsText)
            }
        }
        return NumeralPresentation.presentNumericText(
            rawValue,
            scope: numeralScope,
            preferences: numeralPreferences
        )
    }

    nonisolated static func formatAverage(
        _ seconds: Double?,
        decimals: Int,
        numeralScope: NumeralScope = .app,
        numeralPreferences: NumeralPreferencesSnapshot? = nil
    ) -> String {
        guard let seconds else { return currentAppLocalizedString("common.not_available") }
        if seconds.isNaN { return currentAppLocalizedString("common.dnf") }
        return formatTime(
            seconds,
            decimals: decimals,
            numeralScope: numeralScope,
            numeralPreferences: numeralPreferences
        )
    }

    @MainActor
    static func adjustedTime(for solve: Solve) -> Double? {
        guard !solve.isEventAttempt else { return nil }
        switch solve.result {
        case .solved:
            return solve.time
        case .plusTwo:
            return solve.time + 2
        case .dnf:
            return nil
        }
    }

    nonisolated static func adjustedTime(for solve: SessionSolveSample) -> Double? {
        guard !solve.isEventAttempt else { return nil }
        switch SolveResult(rawValue: solve.resultRaw) ?? .solved {
        case .solved:
            return solve.time
        case .plusTwo:
            return solve.time + 2
        case .dnf:
            return nil
        }
    }

    @MainActor
    static func displayTime(
        for solve: Solve,
        decimals: Int,
        numeralScope: NumeralScope = .app,
        numeralPreferences: NumeralPreferencesSnapshot? = nil
    ) -> String {
        if solve.isEventAttempt {
            return solve.eventAttempt?.summary() ?? currentAppLocalizedString("common.not_available")
        }
        switch solve.result {
        case .solved:
            return formatPracticeSingle(solve.time, decimals: decimals, numeralScope: numeralScope, numeralPreferences: numeralPreferences)
        case .plusTwo:
            return "\(formatPracticeSingle(solve.time + 2, decimals: decimals, numeralScope: numeralScope, numeralPreferences: numeralPreferences))+"
        case .dnf:
            return currentAppLocalizedString("common.dnf")
        }
    }

    nonisolated static func displayTime(
        for solve: SessionSolveSample,
        decimals: Int,
        numeralScope: NumeralScope = .app,
        numeralPreferences: NumeralPreferencesSnapshot? = nil
    ) -> String {
        if solve.isEventAttempt {
            return solve.eventAttempt?.summary() ?? currentAppLocalizedString("common.not_available")
        }
        switch SolveResult(rawValue: solve.resultRaw) ?? .solved {
        case .solved:
            return formatPracticeSingle(solve.time, decimals: decimals, numeralScope: numeralScope, numeralPreferences: numeralPreferences)
        case .plusTwo:
            return "\(formatPracticeSingle(solve.time + 2, decimals: decimals, numeralScope: numeralScope, numeralPreferences: numeralPreferences))+"
        case .dnf:
            return currentAppLocalizedString("common.dnf")
        }
    }

    nonisolated static func displayDate(_ date: Date, languageCode: String) -> String {
        SolveDisplayDateCache.shared.string(date, language: languageCode)
    }

    @MainActor
    static func trimmedAverage(from solves: [Solve], count: Int) -> Double? {
        guard solves.count >= count else { return nil }
        return averageValue(from: Array(solves.prefix(count)), trimmingCount: 1)
    }

    @MainActor
    static func averageValue(from solves: [Solve], trimmingCount: Int) -> Double? {
        averageValue(
            adjustedTimes: solves.map { adjustedTime(for: $0) },
            trimmingCount: trimmingCount
        )
    }

    nonisolated static func averageValue(from solves: [SessionSolveSample], trimmingCount: Int) -> Double? {
        averageValue(
            adjustedTimes: solves.map { adjustedTime(for: $0) },
            trimmingCount: trimmingCount
        )
    }

    @MainActor
    static func percentageTrimmedAverage(from solves: [Solve], percentage: Double) -> Double? {
        let trimmingCount = Int(Double(solves.count) * percentage)
        return averageValue(from: solves, trimmingCount: trimmingCount)
    }

    nonisolated static func percentageTrimmedAverage(from solves: [SessionSolveSample], percentage: Double) -> Double? {
        let trimmingCount = Int(Double(solves.count) * percentage)
        return averageValue(from: solves, trimmingCount: trimmingCount)
    }

    nonisolated static func standardDeviation(
        from solves: [SessionSolveSample],
        trimmingCount: Int
    ) -> Double? {
        guard trimmingCount >= 0, trimmingCount * 2 < solves.count else { return nil }

        let ranked = solves
            .map(\.adjustedTime)
            .sorted { lhs, rhs in
                switch (lhs, rhs) {
                case let (lhs?, rhs?): lhs < rhs
                case (nil, _?): false
                case (_?, nil): true
                case (nil, nil): false
                }
            }
        let included = ranked
            .dropFirst(trimmingCount)
            .dropLast(trimmingCount)

        guard included.count > 1, included.allSatisfy({ $0 != nil }) else { return nil }
        let values = included.compactMap { $0 }
        let mean = values.reduce(0, +) / Double(values.count)
        let squaredDeviations = values.reduce(0) { partialResult, value in
            partialResult + pow(value - mean, 2)
        }
        return sqrt(squaredDeviations / Double(values.count - 1))
    }

    @MainActor
    static func sessionMean(from solves: [Solve]) -> Double? {
        let validTimes = solves.compactMap { adjustedTime(for: $0) }
        guard !validTimes.isEmpty else { return nil }
        let total = validTimes.reduce(0, +)
        return total / Double(validTimes.count)
    }

    nonisolated private static func averageValue(adjustedTimes: [Double?], trimmingCount: Int) -> Double? {
        guard !adjustedTimes.isEmpty else { return nil }
        guard trimmingCount >= 0, trimmingCount * 2 < adjustedTimes.count else { return nil }

        var ranked = adjustedTimes.map(averageRank)
        return averageValue(ranking: &ranked, trimmingCount: trimmingCount)
    }

    nonisolated static func averageRank(_ adjusted: Double?) -> AverageRank {
        if let adjusted { return (adjusted, false) }
        return (Double.greatestFiniteMagnitude, true)
    }

    /// Sort in place so rolling-window callers can reuse their scratch storage.
    nonisolated static func averageValue(ranking ranked: inout [AverageRank], trimmingCount: Int) -> Double? {
        guard trimmingCount >= 0, trimmingCount * 2 < ranked.count else { return nil }
        ranked.sort { $0.value < $1.value }
        let trimmed = ranked.dropFirst(trimmingCount).dropLast(trimmingCount)
        guard !trimmed.isEmpty else { return nil }

        if trimmed.contains(where: \.isDNF) {
            return Double.nan
        }

        let total = trimmed.reduce(0) { $0 + $1.value }
        return total / Double(trimmed.count)
    }
}
