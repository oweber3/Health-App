import SwiftUI

// MARK: - BaselineViewModel
//
// Drives the Baseline tab, which answers one question: "What is normal for me,
// how is today different, and why does it matter?"
//
// It loads up to 90 days of history (so the detail trend charts can offer the
// 7D / 14D / 30D / 90D ranges), builds a personal 14-day baseline for each
// metric with `BaselineMath`, and compares today against it. The same series
// feed `HealthStatusEngine` so the summary, confidence, and recommendation stay
// consistent with the rest of the app.
//
// ── SAFETY NOTE ─────────────────────────────────────────────────────────────
// Everything here is a personal-trend estimate, never a diagnosis. Copy uses
// cautious wording only ("outside your usual baseline", "worth monitoring").
// ────────────────────────────────────────────────────────────────────────────

// MARK: - Card model

/// Everything one baseline card needs to render: today's value, the personal
/// baseline, the difference, a cautious interpretation, a compact trend, and
/// the fully resolved detail screen shown when the card is tapped.
struct BaselineCardModel: Identifiable {
    let id = UUID()
    let metric: HealthMetricType
    let title: String
    let symbol: String
    let color: Color
    let todayValue: String
    let baselineValue: String
    let deltaText: String
    let percentText: String?
    let statusText: String
    let statusColor: Color
    let interpretation: String
    let confidenceText: String
    let trend: MetricTrend?
    let detail: MetricDetailContent
}

// MARK: - View model

@MainActor
final class BaselineViewModel: ObservableObject {

    @Published var isLoading = false
    @Published var summaryText = ""
    @Published var confidence: StatusConfidence = .low
    @Published var recommendationTitle = "Normal day"
    @Published var recommendationDetail = ""
    @Published var baselineCards: [BaselineCardModel] = []
    @Published var recoverySeries: [RecoveryDataPoint] = []
    @Published var sleepTrends:    [SleepTrend]    = []
    @Published var heartTrends:    [HeartTrend]    = []
    @Published var activityTrends: [ActivityTrend] = []

    /// Disclaimer shown under the recommendation.
    static let recommendationCaveat = "This is based on personal trends, not a diagnosis."

    static let limitedDataMessage =
        "Limited data today. Keep wearing your device so the app can build a stronger baseline."

    private let hk = HealthKitManager.shared

    /// Default comparison window (7- and 30-day are supported by the math for later).
    private let window: BaselineWindow = .fourteenDay

    /// History loaded for charting; the baseline itself only uses the most
    /// recent `window.days` valid days before today.
    private let historyDays = 90

    struct RecoveryDataPoint: Identifiable {
        let id    = UUID()
        let date:  Date
        let score: Int
    }

    // MARK: Load

    func load() async {
        isLoading = true
        defer { isLoading = false }

        #if targetEnvironment(simulator)
        // Simulator / previews: realistic mock series, no HealthKit.
        sleepTrends    = MockHealthData.sleepTrends(days: historyDays)
        heartTrends    = MockHealthData.heartTrends(days: historyDays)
        activityTrends = MockHealthData.activityTrends(days: historyDays)
        #else
        // Real device: HealthKit history. Missing days simply come back absent.
        async let sleep    = hk.fetchSleepTrends(days: historyDays)
        async let heart    = hk.fetchHeartTrends(days: historyDays)
        async let activity = hk.fetchActivityTrends(days: historyDays)
        let (s, h, a) = await (sleep, heart, activity)
        sleepTrends    = s
        heartTrends    = h
        activityTrends = a
        #endif

        recoverySeries = buildRecoverySeries()

        // One engine evaluation drives the summary, confidence, and
        // recommendation, computed from the same series as the cards.
        let result = HealthStatusEngine.evaluate(statusInput())
        confidence  = result.confidence
        summaryText = buildSummary(result)
        let rec = recommendation(result)
        recommendationTitle  = rec.0
        recommendationDetail = rec.1
        baselineCards = buildCards(result)
    }

    // MARK: Engine input

    /// Splits a trailing daily series into (today, history) for the engine.
    private func metricSeries(_ values: [Double?]) -> MetricSeries {
        guard !values.isEmpty else { return .empty }
        return MetricSeries(today: values.last ?? nil,
                            history: Array(values.dropLast().suffix(window.days)))
    }

    private func statusInput() -> HealthStatusInput {
        var input = HealthStatusInput()
        input.window = window
        input.restingHeartRate = metricSeries(heartTrends.map(\.restingHR))
        input.hrv              = metricSeries(heartTrends.map(\.hrv))
        input.sleepDuration    = metricSeries(sleepTrends.map { Optional($0.durationHours) })
        input.activeEnergy     = metricSeries(activityTrends.map { Optional($0.activeEnergy) })
        input.steps            = metricSeries(activityTrends.map { Optional(Double($0.steps)) })
        input.activeEnergyYesterday = activityTrends.dropLast().last?.activeEnergy
        return input
    }

    // MARK: Recovery series

    /// Recalculates a recovery score for each day in the loaded history,
    /// using a rolling 14-day resting-HR / HRV baseline for each day so older
    /// scores are judged against the baseline that existed at the time.
    /// Built from the already-fetched trend series — no extra HealthKit queries.
    private func buildRecoverySeries() -> [RecoveryDataPoint] {
        guard !heartTrends.isEmpty else { return [] }
        let cal = Calendar.current
        var sleepByDay: [Date: Double] = [:]
        for t in sleepTrends { sleepByDay[cal.startOfDay(for: t.date)] = t.durationHours }

        let heart = heartTrends.sorted { $0.date < $1.date }
        var points: [RecoveryDataPoint] = []
        for (i, day) in heart.enumerated() {
            let prior = heart[max(0, i - window.days)..<i]
            let input = RecoveryScoreInput(
                sleepDurationHours:             sleepByDay[cal.startOfDay(for: day.date)],
                sleepConsistencyDeviationHours: nil,
                restingHeartRate:               day.restingHR,
                restingHRBaseline:              BaselineMath.mean(prior.compactMap(\.restingHR)),
                hrv:                            day.hrv,
                hrvBaseline:                    BaselineMath.mean(prior.compactMap(\.hrv)),
                activeEnergyYesterday:          nil,
                stepsToday:                     nil
            )
            let score = LegacyRecoveryScoreCalculator.calculate(input: input)
            points.append(RecoveryDataPoint(date: day.date, score: score.value))
        }
        return points
    }

    // MARK: Summary

    private func buildSummary(_ r: HealthStatusResult) -> String {
        let hasData = !(sleepTrends.isEmpty && heartTrends.isEmpty && activityTrends.isEmpty)
        guard hasData else { return Self.limitedDataMessage }

        // Lead with the engine's one-liner, then the strongest "why" factors.
        let factors = r.insights
            .filter { $0.severity != .normal }
            .prefix(2)
            .map(\.detail)
        if factors.isEmpty {
            return r.summary + " Today looks close to your usual baseline."
        }
        return r.summary + " " + factors.joined(separator: " ")
    }

    // MARK: Recommendation

    /// Maps the engine scores to cautious, non-prescriptive daily guidance.
    private func recommendation(_ r: HealthStatusResult) -> (String, String) {
        let hasData = !(sleepTrends.isEmpty && heartTrends.isEmpty && activityTrends.isEmpty)
        guard hasData else {
            return ("Building baseline",
                    "Not enough data yet for guidance. Keep wearing your device so the app can learn your normal range.")
        }

        // Is HRV sitting below the personal baseline?
        let hrvCmp = comparison(heartTrends.map(\.hrv))
        let hrvBelowBaseline = (hrvCmp.percent ?? 0) <= -0.08 && hrvCmp.baseline.isReliable

        if r.illnessSignalScore >= 60 {
            return ("Monitor unusual data",
                    "Several metrics sit outside your usual baseline at the same time. This can be worth monitoring — it is a wellness signal, not a diagnosis.")
        }
        if r.recoveryScore < 45 || r.fatigueScore >= 67 {
            return ("Prioritize recovery",
                    "Today's data sits well below your usual range. Rest, light movement, and an earlier night may help.")
        }
        if r.recoveryScore < 60 || hrvBelowBaseline {
            return ("Take it easier",
                    "Some signals are below your usual baseline. A lighter day can support recovery.")
        }
        if r.recoveryScore >= 75 && r.fatigueScore < 34 {
            return ("Normal training day",
                    "Your data looks close to or better than your usual baseline. Today may suit your normal routine, including training.")
        }
        return ("Normal day",
                "Your data looks broadly in line with your usual baseline.")
    }

    // MARK: Baseline comparison

    private struct Comparison {
        let today: Double?
        let baseline: MetricBaseline

        var delta: Double? {
            guard let t = today, baseline.isAvailable else { return nil }
            return t - baseline.mean
        }
        var percent: Double? {
            guard let t = today, baseline.isAvailable, baseline.mean != 0 else { return nil }
            return BaselineMath.percentDifference(value: t, baseline: baseline.mean)
        }
    }

    /// Today = last entry; baseline = the previous `window.days` valid days
    /// (today is excluded so it isn't compared against itself).
    private func comparison(_ values: [Double?]) -> Comparison {
        let today = values.last ?? nil
        let baseline = BaselineMath.makeBaseline(history: Array(values.dropLast()), window: window)
        return Comparison(today: today, baseline: baseline)
    }

    private func confidenceText(_ b: MetricBaseline) -> String {
        if b.validDayCount == 0 { return "Building baseline" }
        if !b.isReliable { return "Low confidence · \(b.validDayCount) of \(window.days) days" }
        return "\(window.displayName) baseline · \(b.validDayCount) days"
    }

    private func deltaDescription(_ delta: Double?, magnitude: (Double) -> String) -> String {
        guard let d = delta else { return "—" }
        if abs(d) < 0.0001 { return "Right at baseline" }
        return "\(magnitude(abs(d))) \(d > 0 ? "above" : "below") normal"
    }

    private func percentDescription(_ percent: Double?) -> String? {
        guard let p = percent, abs(p) >= 0.01 else { return nil }
        return "\(Int((abs(p) * 100).rounded()))% \(p > 0 ? "above" : "below") baseline"
    }

    /// Which side of normal today sits on, with a per-metric dead zone.
    private enum Zone { case above, below, normal, missing }

    private func zone(_ cmp: Comparison, deadband: Double) -> Zone {
        guard cmp.today != nil else { return .missing }
        guard let p = cmp.percent else { return .normal }
        if p >= deadband  { return .above }
        if p <= -deadband { return .below }
        return .normal
    }

    // MARK: Cards

    private func buildCards(_ result: HealthStatusResult) -> [BaselineCardModel] {
        [recoveryCard(result),
         sleepCard(),
         hrvCard(),
         restingHRCard(),
         stepsCard(),
         activeEnergyCard()]
    }

    private func recoveryCard(_ result: HealthStatusResult) -> BaselineCardModel {
        let values: [Double?] = recoverySeries.map { Optional(Double($0.score)) }
        var cmp = comparison(values)
        // Prefer the engine's full recovery score for today when available —
        // it folds in strain and illness signals the per-day series doesn't.
        if !(sleepTrends.isEmpty && heartTrends.isEmpty) {
            cmp = Comparison(today: Double(result.recoveryScore), baseline: cmp.baseline)
        }

        let trend = MetricTrend(
            points: recoverySeries.map { .init(date: $0.date, value: Double($0.score)) },
            unit: "", style: .area, color: .blue,
            baseline: cmp.baseline.isAvailable ? cmp.baseline.mean : nil,
            valueKind: .score, title: "Recovery", higherIsBetter: true)

        let status: (String, Color) = cmp.today.map { MetricStatus.score(Int($0.rounded())) }
            ?? ("No data today", .secondary)

        let interpretation: String
        switch zone(cmp, deadband: 0.08) {
        case .below:   interpretation = "Recovery is below your usual range. " + result.summary
        case .above:   interpretation = "Recovery is above your usual range — your body looks well recovered."
        case .normal:  interpretation = "Recovery is close to your usual range."
        case .missing: interpretation = "No data today. Keep wearing your device so the app can keep estimating recovery."
        }

        return BaselineCardModel(
            metric: .recovery, title: "Recovery", symbol: "heart.circle.fill", color: .blue,
            todayValue: cmp.today.map { "\(Int($0.rounded()))" } ?? "No data",
            baselineValue: cmp.baseline.isAvailable ? "\(Int(cmp.baseline.mean.rounded()))" : "Building baseline",
            deltaText: deltaDescription(cmp.delta) { "\(Int($0.rounded())) pts" },
            percentText: percentDescription(cmp.percent),
            statusText: status.0, statusColor: status.1,
            interpretation: interpretation,
            confidenceText: confidenceText(cmp.baseline),
            trend: trend,
            detail: .recoveryTrend(dates: recoverySeries.map(\.date),
                                   scores: recoverySeries.map(\.score)))
    }

    private func sleepCard() -> BaselineCardModel {
        let cmp = comparison(sleepTrends.map { Optional($0.durationHours) })
        let hours: (Double) -> String = { ($0 * 3600).hoursAndMinutes }

        let trend = MetricTrend(
            points: sleepTrends.map { .init(date: $0.date, value: $0.durationHours) },
            unit: "", style: .bar, color: .indigo,
            baseline: cmp.baseline.isAvailable ? cmp.baseline.mean : nil,
            valueKind: .hours, title: "Sleep", higherIsBetter: true)

        let status = statusFor(cmp, higherIsBetter: true)
        let interpretation: String
        switch zone(cmp, deadband: 0.07) {
        case .below:   interpretation = "Shorter than your usual sleep. This may lower recovery today."
        case .above:   interpretation = "Longer than your usual sleep — extra rest can support recovery."
        case .normal:  interpretation = "Right around your usual sleep range."
        case .missing: interpretation = "No data today. Sleep is the biggest driver of recovery, so this lowers confidence."
        }

        return BaselineCardModel(
            metric: .sleep, title: "Sleep", symbol: "bed.double.fill", color: .indigo,
            todayValue: cmp.today.map(hours) ?? "No data",
            baselineValue: cmp.baseline.isAvailable ? hours(cmp.baseline.mean) : "Building baseline",
            deltaText: deltaDescription(cmp.delta, magnitude: hours),
            percentText: percentDescription(cmp.percent),
            statusText: status.0, statusColor: status.1,
            interpretation: interpretation,
            confidenceText: confidenceText(cmp.baseline),
            trend: trend,
            detail: .sleepTrend(sleepTrends))
    }

    private func hrvCard() -> BaselineCardModel {
        let cmp = comparison(heartTrends.map(\.hrv))
        let ms: (Double) -> String = { "\(Int($0.rounded())) ms" }

        let trend = MetricTrend(
            points: heartTrends.compactMap { t in t.hrv.map { .init(date: t.date, value: $0) } },
            unit: " ms", style: .area, color: .green,
            baseline: cmp.baseline.isAvailable ? cmp.baseline.mean : nil,
            valueKind: .integer, title: "HRV", higherIsBetter: true)

        let status = statusFor(cmp, higherIsBetter: true)
        let interpretation: String
        switch zone(cmp, deadband: 0.08) {
        case .below:   interpretation = "Below your usual HRV range. This can reflect fatigue, stress, hard training, alcohol, illness, or poor sleep."
        case .above:   interpretation = "Above your usual HRV range, which usually reflects good recovery."
        case .normal:  interpretation = "Within your usual HRV range."
        case .missing: interpretation = "No data today. HRV is usually measured overnight by your device."
        }

        return BaselineCardModel(
            metric: .hrv, title: "HRV", symbol: "waveform.path.ecg", color: .green,
            todayValue: cmp.today.map(ms) ?? "No data",
            baselineValue: cmp.baseline.isAvailable ? ms(cmp.baseline.mean) : "Building baseline",
            deltaText: deltaDescription(cmp.delta, magnitude: ms),
            percentText: percentDescription(cmp.percent),
            statusText: status.0, statusColor: status.1,
            interpretation: interpretation,
            confidenceText: confidenceText(cmp.baseline),
            trend: trend,
            detail: .hrvTrend(heartTrends))
    }

    private func restingHRCard() -> BaselineCardModel {
        let cmp = comparison(heartTrends.map(\.restingHR))
        let bpm: (Double) -> String = { "\(Int($0.rounded())) bpm" }

        let trend = MetricTrend(
            points: heartTrends.compactMap { t in t.restingHR.map { .init(date: t.date, value: $0) } },
            unit: " bpm", style: .line, color: .pink,
            baseline: cmp.baseline.isAvailable ? cmp.baseline.mean : nil,
            valueKind: .integer, title: "Resting HR", higherIsBetter: false)

        let status = statusFor(cmp, higherIsBetter: false)
        let interpretation: String
        switch zone(cmp, deadband: 0.05) {
        case .above:   interpretation = "Above your usual resting heart rate. This can reduce recovery confidence."
        case .below:   interpretation = "Below your usual resting heart rate — generally a good sign."
        case .normal:  interpretation = "Within your usual resting heart rate range."
        case .missing: interpretation = "No data today. Resting heart rate is usually measured overnight."
        }

        let deltaText: String
        if let d = cmp.delta, abs(d) >= 0.0001 {
            deltaText = d > 0
                ? "+\(Int(d.rounded())) bpm above normal"
                : "\(Int(abs(d).rounded())) bpm below normal"
        } else {
            deltaText = deltaDescription(cmp.delta, magnitude: bpm)
        }

        return BaselineCardModel(
            metric: .restingHeartRate, title: "Resting Heart Rate", symbol: "heart.fill", color: .pink,
            todayValue: cmp.today.map(bpm) ?? "No data",
            baselineValue: cmp.baseline.isAvailable ? bpm(cmp.baseline.mean) : "Building baseline",
            deltaText: deltaText,
            percentText: nil,   // bpm deltas read better than percentages here
            statusText: status.0, statusColor: status.1,
            interpretation: interpretation,
            confidenceText: confidenceText(cmp.baseline),
            trend: trend,
            detail: .rhrTrend(heartTrends))
    }

    private func stepsCard() -> BaselineCardModel {
        let cmp = comparison(activityTrends.map { Optional(Double($0.steps)) })
        let count: (Double) -> String = { Int($0.rounded()).formatted() }

        let trend = MetricTrend(
            points: activityTrends.map { .init(date: $0.date, value: Double($0.steps)) },
            unit: "", style: .bar, color: .orange,
            baseline: cmp.baseline.isAvailable ? cmp.baseline.mean : nil,
            valueKind: .integer, title: "Steps", higherIsBetter: true)

        let status = neutralStatus(cmp, deadband: 0.15)
        let interpretation: String
        switch zone(cmp, deadband: 0.15) {
        case .above:   interpretation = "More movement than usual. Regular movement supports recovery and mood."
        case .below:   interpretation = "Less movement than usual so far today."
        case .normal:  interpretation = "Right around your usual daily movement."
        case .missing: interpretation = "No data today."
        }

        return BaselineCardModel(
            metric: .steps, title: "Steps", symbol: "figure.walk", color: .orange,
            todayValue: cmp.today.map(count) ?? "No data",
            baselineValue: cmp.baseline.isAvailable ? count(cmp.baseline.mean) : "Building baseline",
            deltaText: deltaDescription(cmp.delta, magnitude: count),
            percentText: percentDescription(cmp.percent),
            statusText: status.0, statusColor: status.1,
            interpretation: interpretation,
            confidenceText: confidenceText(cmp.baseline),
            trend: trend,
            detail: .stepsTrend(activityTrends))
    }

    private func activeEnergyCard() -> BaselineCardModel {
        let cmp = comparison(activityTrends.map { Optional($0.activeEnergy) })
        let kcal: (Double) -> String = { "\(Int($0.rounded())) kcal" }

        let trend = MetricTrend(
            points: activityTrends.map { .init(date: $0.date, value: $0.activeEnergy) },
            unit: " kcal", style: .bar, color: .pink,
            baseline: cmp.baseline.isAvailable ? cmp.baseline.mean : nil,
            valueKind: .integer, title: "Active Energy")

        let status = neutralStatus(cmp, deadband: 0.15)
        let interpretation: String
        switch zone(cmp, deadband: 0.15) {
        case .above:   interpretation = "A more demanding day than usual. Hard days can lower tomorrow's recovery without rest."
        case .below:   interpretation = "A lighter day than usual — that can help recovery."
        case .normal:  interpretation = "Around your usual activity load."
        case .missing: interpretation = "No data today."
        }

        return BaselineCardModel(
            metric: .activeEnergy, title: "Active Energy", symbol: "flame.fill", color: .pink,
            todayValue: cmp.today.map(kcal) ?? "No data",
            baselineValue: cmp.baseline.isAvailable ? kcal(cmp.baseline.mean) : "Building baseline",
            deltaText: deltaDescription(cmp.delta, magnitude: kcal),
            percentText: percentDescription(cmp.percent),
            statusText: status.0, statusColor: status.1,
            interpretation: interpretation,
            confidenceText: confidenceText(cmp.baseline),
            trend: trend,
            detail: .energyTrend(activityTrends))
    }

    // MARK: Card status helpers

    private func statusFor(_ cmp: Comparison, higherIsBetter: Bool) -> (String, Color) {
        guard cmp.today != nil else { return ("No data today", .secondary) }
        guard cmp.baseline.isAvailable else { return ("Building baseline", .secondary) }
        let base = cmp.baseline.mean
        let result = higherIsBetter
            ? MetricStatus.higherIsBetter(cmp.today, baseline: base)
            : MetricStatus.lowerIsBetter(cmp.today, baseline: base)
        return (result.0 ?? "Normal", result.1)
    }

    /// For directionless metrics (steps, energy) where above/below isn't
    /// inherently good or bad.
    private func neutralStatus(_ cmp: Comparison, deadband: Double) -> (String, Color) {
        switch zone(cmp, deadband: deadband) {
        case .missing: return ("No data today", .secondary)
        case .above:   return ("Above usual", .teal)
        case .below:   return ("Below usual", .orange)
        case .normal:  return ("Typical", .blue)
        }
    }
}
