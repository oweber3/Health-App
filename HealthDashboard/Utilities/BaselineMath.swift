import Foundation

// MARK: - BaselineMath
//
// Pure, dependency-free statistics used by the Health Status engine.
//
// Everything here is deterministic and side-effect free so it can be unit
// tested and reused from SwiftUI previews with mock data. No HealthKit, no
// Foundation date math — just numbers in, numbers out.
//
// Core idea: instead of comparing a metric to a generic "normal" value, we
// compare today's value to the user's *own* recent baseline using a z-score:
//
//     zScore = (todayValue - baselineMean) / baselineStandardDeviation
//
// A z-score of 0 means "right on your personal average". +1 means one standard
// deviation above your average, -2 means two standard deviations below, etc.

enum BaselineMath {

    // MARK: Clamping

    /// Clamp a comparable value into a closed range.
    static func clamp<T: Comparable>(_ value: T, _ lower: T, _ upper: T) -> T {
        min(max(value, lower), upper)
    }

    // MARK: Central tendency / spread

    /// Arithmetic mean of a sample, or `nil` for an empty sample.
    static func mean(_ values: [Double]) -> Double? {
        guard !values.isEmpty else { return nil }
        return values.reduce(0, +) / Double(values.count)
    }

    /// Sample standard deviation (Bessel-corrected, divides by n-1).
    ///
    /// Returns `nil` when fewer than two values are available (spread is
    /// undefined for a single point).
    static func sampleStandardDeviation(_ values: [Double]) -> Double? {
        guard values.count >= 2, let m = mean(values) else { return nil }
        let sumSquares = values.reduce(0) { $0 + ($1 - m) * ($1 - m) }
        return (sumSquares / Double(values.count - 1)).squareRoot()
    }

    // MARK: z-score

    /// z-score of `value` against an explicit mean and standard deviation.
    ///
    /// Returns 0 (neutral) when the standard deviation is not positive, which
    /// happens when the baseline is flat or has too few points — in that case
    /// we have no meaningful notion of "unusual", so we treat today as average.
    static func zScore(value: Double, mean: Double, standardDeviation: Double) -> Double {
        guard standardDeviation > 0 else { return 0 }
        return (value - mean) / standardDeviation
    }

    /// Percentage difference of `value` relative to `baseline` (e.g. -0.18 for
    /// "18% below baseline"). Returns 0 when the baseline is zero.
    static func percentDifference(value: Double, baseline: Double) -> Double {
        guard baseline != 0 else { return 0 }
        return (value - baseline) / baseline
    }

    // MARK: Baseline construction

    /// Build a `MetricBaseline` from a history of (possibly missing) daily values.
    ///
    /// - Parameters:
    ///   - history: Trailing daily values ordered oldest → newest. `nil` entries
    ///     represent days where the metric was missing and are excluded.
    ///   - window:  How many trailing days to consider (7 / 14 / 30).
    ///
    /// Obviously-missing values (`nil`, NaN, infinite) are dropped before the
    /// mean and standard deviation are computed.
    static func makeBaseline(history: [Double?], window: BaselineWindow) -> MetricBaseline {
        // Only look at the most recent `window.days` entries.
        let windowed = history.suffix(window.days)

        // Exclude obviously missing / invalid values.
        let valid = windowed.compactMap { $0 }.filter { $0.isFinite }

        let mean = BaselineMath.mean(valid) ?? 0
        // A single valid day has no spread; fall back to 0 (z-scores become neutral).
        let sd = BaselineMath.sampleStandardDeviation(valid) ?? 0

        return MetricBaseline(
            mean: mean,
            standardDeviation: sd,
            validDayCount: valid.count,
            window: window
        )
    }
}
