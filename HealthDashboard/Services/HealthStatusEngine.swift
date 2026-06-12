import Foundation

// MARK: - HealthStatusEngine
//
// Orchestrates the health-status estimate. It does NOT contain scoring math —
// all equations live in `RecoveryScoreCalculator`. The engine's job is to:
//
//   1. Build personal baselines + z-scores for each metric (BaselineMath).
//   2. Ask the calculator for the five scores.
//   3. Decide the cautious, user-facing status label.
//   4. Decide confidence from baseline coverage + data availability.
//   5. Produce plain-language "Why?" insights.
//
// ── SAFETY ─────────────────────────────────────────────────────────────────
// The engine never diagnoses. It only ever says today's data is or isn't
// outside the user's own baseline. "Possible illness signal" requires two or
// more independent abnormal signals; otherwise we describe trends neutrally.
// ───────────────────────────────────────────────────────────────────────────

enum HealthStatusEngine {

    /// Tunable thresholds for label/confidence decisions, kept next to the
    /// engine so they're easy to adjust alongside `ScoreWeights`.
    struct Thresholds {
        /// illnessSignalScore at/above which an illness *signal* may be shown.
        var illnessSignalHigh: Int = 60
        /// |z| beyond which a metric is "abnormal" for the unusual-strain label.
        var abnormalZ: Double = 1.0
        static let `default` = Thresholds()
    }

    // MARK: Entry point

    static func evaluate(_ input: HealthStatusInput,
                         weights: ScoreWeights = .default,
                         thresholds: Thresholds = .default) -> HealthStatusResult {

        // 1. Baselines + z-scores for every metric.
        let signals = buildSignals(from: input)
        let consistency = consistencySignal(from: input)

        // 2. Assemble the scoring context the calculator understands.
        let context = makeContext(signals: signals,
                                   consistency: consistency,
                                   input: input)

        // 3. Scores (all math lives in RecoveryScoreCalculator).
        let recovery = RecoveryScoreCalculator.recoveryScore(context, weights: weights)
        let battery  = RecoveryScoreCalculator.bodyBattery(context, weights: weights)
        let fatigue  = RecoveryScoreCalculator.fatigueScore(context, weights: weights)
        let strain   = RecoveryScoreCalculator.strainScore(context, weights: weights)
        let illness  = RecoveryScoreCalculator.illnessSignal(context, weights: weights)

        // 4. Confidence from baseline coverage + availability of major metrics.
        let confidence = confidence(for: signals, input: input)

        // 5. Cautious label. With too little baseline we stay neutral.
        let hasBaseline = effectiveBaselineDays(signals) >= BaselineWindow.minimumValidDays
        let status = statusLabel(recovery: recovery,
                                 illness: illness,
                                 context: context,
                                 hasBaseline: hasBaseline,
                                 thresholds: thresholds)

        // 6. Plain-language insights + one-line summary.
        let insights = buildInsights(signals: signals,
                                     consistency: consistency,
                                     status: status,
                                     hasBaseline: hasBaseline)
        let summary = summaryText(status: status,
                                  confidence: confidence,
                                  topInsight: insights.first,
                                  hasBaseline: hasBaseline)

        // 7. Structured "Why this score?" rows for the dashboard.
        let drivers = buildDrivers(signals: signals,
                                   input: input,
                                   hasBaseline: hasBaseline)

        return HealthStatusResult(
            recoveryScore: recovery,
            bodyBattery: battery,
            fatigueScore: fatigue,
            illnessSignalScore: illness.score,
            strainScore: strain,
            status: status,
            confidence: confidence,
            insights: insights,
            drivers: drivers,
            summary: summary
        )
    }

    // MARK: - Signals

    private static func buildSignals(from input: HealthStatusInput) -> [HealthMetricKind: MetricSignal] {
        let pairs: [(HealthMetricKind, MetricSeries)] = [
            (.restingHeartRate, input.restingHeartRate),
            (.hrv,              input.hrv),
            (.sleepDuration,    input.sleepDuration),
            (.activeEnergy,     input.activeEnergy),
            (.exerciseMinutes,  input.exerciseMinutes),
            (.steps,            input.steps),
            (.respiratoryRate,  input.respiratoryRate),
            (.wristTemperature, input.wristTemperature),
        ]

        var result: [HealthMetricKind: MetricSignal] = [:]
        for (kind, series) in pairs {
            result[kind] = signal(kind: kind, series: series, window: input.window)
        }
        return result
    }

    private static func signal(kind: HealthMetricKind,
                               series: MetricSeries,
                               window: BaselineWindow) -> MetricSignal {
        let baseline = BaselineMath.makeBaseline(history: series.history, window: window)
        let z: Double? = {
            guard let today = series.today, baseline.isAvailable, baseline.standardDeviation > 0 else { return nil }
            return BaselineMath.zScore(value: today,
                                       mean: baseline.mean,
                                       standardDeviation: baseline.standardDeviation)
        }()
        return MetricSignal(kind: kind, todayValue: series.today, baseline: baseline, zScore: z)
    }

    /// Sleep consistency is derived from how far tonight's bedtime sits from the
    /// user's usual bedtime, expressed as an absolute z-score (≥ 0).
    private static func consistencySignal(from input: HealthStatusInput) -> MetricSignal {
        let baseline = BaselineMath.makeBaseline(history: input.sleepStart.history, window: input.window)
        let z: Double? = {
            guard let today = input.sleepStart.today, baseline.isAvailable, baseline.standardDeviation > 0 else { return nil }
            let raw = BaselineMath.zScore(value: today, mean: baseline.mean, standardDeviation: baseline.standardDeviation)
            return abs(raw)   // earlier or later than usual both reduce consistency
        }()
        return MetricSignal(kind: .sleepConsistency, todayValue: input.sleepStart.today, baseline: baseline, zScore: z)
    }

    // MARK: - Context assembly

    private static func makeContext(signals: [HealthMetricKind: MetricSignal],
                                    consistency: MetricSignal,
                                    input: HealthStatusInput) -> ScoringContext {
        var context = ScoringContext()
        context.restingHRz       = signals[.restingHeartRate]?.zScore
        context.hrvZ             = signals[.hrv]?.zScore
        context.sleepDurationZ   = signals[.sleepDuration]?.zScore
        context.sleepConsistencyZ = consistency.zScore
        context.activeEnergyTodayZ = signals[.activeEnergy]?.zScore
        context.exerciseMinutesZ = signals[.exerciseMinutes]?.zScore
        context.stepsZ           = signals[.steps]?.zScore
        context.respiratoryRateZ = signals[.respiratoryRate]?.zScore

        // Wrist temperature uses an absolute °F delta, not a z-score.
        if let temp = signals[.wristTemperature], temp.isAvailable {
            context.wristTempDeltaF = temp.delta
        }

        // Activity load yesterday vs the active-energy baseline.
        if let yesterday = input.activeEnergyYesterday {
            let base = signals[.activeEnergy]?.baseline
            if let base, base.isAvailable, base.standardDeviation > 0 {
                context.activityLoadYesterdayZ = BaselineMath.zScore(
                    value: yesterday, mean: base.mean, standardDeviation: base.standardDeviation)
            }
        }

        context.sleepDurationHours    = input.sleepDuration.today
        context.sleepDurationBaseline = signals[.sleepDuration]?.baseline.isAvailable == true
            ? signals[.sleepDuration]?.baseline.mean : nil
        context.activeEnergyToday     = input.activeEnergy.today
        return context
    }

    // MARK: - Confidence

    /// Smallest valid-day count among the major metrics (sleep, HRV, RHR).
    private static func effectiveBaselineDays(_ signals: [HealthMetricKind: MetricSignal]) -> Int {
        let core: [HealthMetricKind] = [.sleepDuration, .hrv, .restingHeartRate]
        let counts = core.compactMap { signals[$0]?.baseline.validDayCount }
        return counts.min() ?? 0
    }

    private static func confidence(for signals: [HealthMetricKind: MetricSignal],
                                   input: HealthStatusInput) -> StatusConfidence {
        let majorAvailableToday =
            input.sleepDuration.today != nil &&
            input.hrv.today != nil &&
            input.restingHeartRate.today != nil

        let days = effectiveBaselineDays(signals)

        // Low: not enough baseline OR a major metric is missing today.
        if days < BaselineWindow.minimumValidDays || !majorAvailableToday {
            return .low
        }
        // High: a full window of baseline with all three major metrics present.
        if days >= BaselineWindow.fourteenDay.days && majorAvailableToday {
            return .high
        }
        // Medium: 5–13 baseline days.
        return .medium
    }

    // MARK: - Status label

    private static func statusLabel(recovery: Int,
                                    illness: (score: Int, abnormalSignals: Int),
                                    context: ScoringContext,
                                    hasBaseline: Bool,
                                    thresholds: Thresholds) -> HealthStatusLabel {

        // Base label from the recovery score bands.
        let base: HealthStatusLabel = {
            switch recovery {
            case 85...100: return .recovered
            case 70..<85:  return .normal
            case 55..<70:  return .mildStrain
            case 40..<55:  return .recoveryNeeded
            default:       return .highFatigue
            }
        }()

        // Without a real baseline we don't escalate to strain/illness wording.
        guard hasBaseline else { return base }

        // Count of independent metrics clearly outside baseline (for strain).
        let rhrElevated = (context.restingHRz ?? 0) > thresholds.abnormalZ
        let hrvLow      = (context.hrvZ ?? 0) < -thresholds.abnormalZ

        // Override 1 — possible illness signal: requires a high illness score
        // AND at least two independent abnormal signals. Cautious wording only.
        if illness.score >= thresholds.illnessSignalHigh && illness.abnormalSignals >= 2 {
            return .possibleIllnessSignal
        }
        // Override 2 — unusual strain: elevated resting HR together with low HRV.
        if rhrElevated && hrvLow {
            return .unusualStrain
        }
        return base
    }

    // MARK: - Insights

    private static func buildInsights(signals: [HealthMetricKind: MetricSignal],
                                      consistency: MetricSignal,
                                      status: HealthStatusLabel,
                                      hasBaseline: Bool) -> [HealthStatusInsight] {

        // When there's not enough baseline, be explicit and stop there.
        guard hasBaseline else {
            return [HealthStatusInsight(
                title: "Not enough baseline data",
                detail: "Keep wearing your device for a couple of weeks so we can learn your usual ranges. Until then this is a rough, low-confidence estimate.",
                severity: .normal,
                relatedMetric: nil,
                symbolName: "hourglass"
            )]
        }

        var insights: [HealthStatusInsight] = []

        // Resting heart rate vs baseline.
        if let s = signals[.restingHeartRate], let z = s.zScore, let delta = s.delta {
            if z > 0.75 {
                insights.append(.init(
                    title: "Resting heart rate elevated",
                    detail: "Resting heart rate is \(Int(delta.rounded())) bpm above your \(s.baseline.window.displayName) baseline.",
                    severity: z > 1.5 ? .warning : .notice,
                    relatedMetric: .restingHeartRate,
                    symbolName: HealthMetricKind.restingHeartRate.symbolName))
            } else if z < -0.5 {
                insights.append(.init(
                    title: "Resting heart rate is low",
                    detail: "Resting heart rate is \(abs(Int(delta.rounded()))) bpm below your baseline — usually a good recovery sign.",
                    severity: .normal,
                    relatedMetric: .restingHeartRate,
                    symbolName: HealthMetricKind.restingHeartRate.symbolName))
            }
        }

        // HRV vs baseline (reported as a percentage).
        if let s = signals[.hrv], let z = s.zScore, let pct = s.percentDifference {
            if z < -0.75 {
                insights.append(.init(
                    title: "HRV below your average",
                    detail: "HRV is \(Int(abs(pct) * 100))% below your \(s.baseline.window.displayName) average.",
                    severity: z < -1.5 ? .warning : .notice,
                    relatedMetric: .hrv,
                    symbolName: HealthMetricKind.hrv.symbolName))
            } else if z > 0.75 {
                insights.append(.init(
                    title: "HRV above your average",
                    detail: "HRV is \(Int(pct * 100))% above your baseline — recovery looks strong.",
                    severity: .normal,
                    relatedMetric: .hrv,
                    symbolName: HealthMetricKind.hrv.symbolName))
            }
        }

        // Sleep duration vs baseline (reported in minutes).
        if let s = signals[.sleepDuration], let z = s.zScore, let delta = s.delta {
            let minutes = Int((abs(delta) * 60).rounded())
            if z < -0.5 {
                insights.append(.init(
                    title: "Shorter sleep than usual",
                    detail: "Sleep was \(minutes) minutes shorter than your baseline.",
                    severity: z < -1.5 ? .warning : .notice,
                    relatedMetric: .sleepDuration,
                    symbolName: HealthMetricKind.sleepDuration.symbolName))
            } else if z > 0.75 {
                insights.append(.init(
                    title: "Good sleep duration",
                    detail: "Sleep was \(minutes) minutes longer than your baseline.",
                    severity: .normal,
                    relatedMetric: .sleepDuration,
                    symbolName: HealthMetricKind.sleepDuration.symbolName))
            }
        }

        // Bedtime consistency.
        if let z = consistency.zScore, z > 1.5 {
            insights.append(.init(
                title: "Bedtime was off your usual",
                detail: "Your sleep timing was further from your usual schedule than normal.",
                severity: .notice,
                relatedMetric: .sleepConsistency,
                symbolName: HealthMetricKind.sleepConsistency.symbolName))
        }

        // Activity load (today's active energy well above baseline).
        if let s = signals[.activeEnergy], let z = s.zScore, z > 1.0 {
            insights.append(.init(
                title: "Higher activity load",
                detail: "Activity load was higher than usual recently — factor in extra recovery.",
                severity: .notice,
                relatedMetric: .activeEnergy,
                symbolName: HealthMetricKind.activeEnergy.symbolName))
        }

        // Respiratory rate (future signal).
        if let s = signals[.respiratoryRate], let z = s.zScore, z > 1.5 {
            insights.append(.init(
                title: "Breathing rate above baseline",
                detail: "Respiratory rate is above your usual range overnight.",
                severity: .warning,
                relatedMetric: .respiratoryRate,
                symbolName: HealthMetricKind.respiratoryRate.symbolName))
        }

        // Wrist temperature (future signal).
        if let s = signals[.wristTemperature], let delta = s.delta, delta > 1.0 {
            insights.append(.init(
                title: "Wrist temperature elevated",
                detail: "Wrist temperature is about \(String(format: "%.1f", delta))°F above your baseline.",
                severity: .warning,
                relatedMetric: .wristTemperature,
                symbolName: HealthMetricKind.wristTemperature.symbolName))
        }

        // Sort most-significant first: warnings before notices before normal.
        let order: [HealthStatusInsight.Severity] = [.warning, .notice, .normal]
        insights.sort { a, b in
            (order.firstIndex(of: a.severity) ?? 99) < (order.firstIndex(of: b.severity) ?? 99)
        }

        // If everything looks good, reassure rather than show nothing.
        if insights.isEmpty {
            insights.append(.init(
                title: "Everything near your baseline",
                detail: "Today's signals are close to your personal averages.",
                severity: .normal,
                relatedMetric: nil,
                symbolName: "checkmark.circle"))
        }

        // Top 3 factors keep the card focused.
        return Array(insights.prefix(3))
    }

    // MARK: - Score drivers ("Why this score?")

    /// Builds the four structured driver rows: sleep, HRV, resting heart rate,
    /// and yesterday's activity strain. Each row reports today's value, the
    /// baseline, and whether it pushed recovery up or down. Wording stays
    /// baseline-relative and cautious.
    private static func buildDrivers(signals: [HealthMetricKind: MetricSignal],
                                     input: HealthStatusInput,
                                     hasBaseline: Bool) -> [ScoreDriver] {

        func hoursText(_ h: Double) -> String {
            let total = Int((h * 60).rounded())
            return "\(total / 60)h \(String(format: "%02d", total % 60))m"
        }

        // Generic builder for the three metric-backed drivers.
        // `higherIsBetter` flips the helped/hurt direction for resting HR.
        func driver(kind: HealthMetricKind,
                    title: String,
                    higherIsBetter: Bool,
                    format: (Double) -> String,
                    aboveDetail: (Double) -> String,
                    belowDetail: (Double) -> String,
                    nearDetail: String) -> ScoreDriver {

            guard let s = signals[kind], let today = s.todayValue else {
                return ScoreDriver(kind: kind, title: title,
                                   symbolName: kind.symbolName,
                                   todayText: "--",
                                   baselineText: "No data today",
                                   detail: "No \(title.lowercased()) data is available for today.",
                                   impact: .unknown)
            }
            guard hasBaseline, s.baseline.isAvailable else {
                return ScoreDriver(kind: kind, title: title,
                                   symbolName: kind.symbolName,
                                   todayText: format(today),
                                   baselineText: "Building baseline",
                                   detail: "Not enough history yet to compare today against your usual range.",
                                   impact: .unknown)
            }

            let mean = s.baseline.mean
            let z = s.zScore ?? 0
            let impact: ScoreDriver.Impact
            if abs(z) <= 0.25 {
                impact = .neutral
            } else if (z > 0) == higherIsBetter {
                impact = .helped
            } else {
                impact = .hurt
            }
            let detail: String
            if z > 0.25 { detail = aboveDetail(today - mean) }
            else if z < -0.25 { detail = belowDetail(mean - today) }
            else { detail = nearDetail }

            return ScoreDriver(kind: kind, title: title,
                               symbolName: kind.symbolName,
                               todayText: format(today),
                               baselineText: "Baseline \(format(mean))",
                               detail: detail,
                               impact: impact)
        }

        let sleep = driver(
            kind: .sleepDuration, title: "Sleep", higherIsBetter: true,
            format: hoursText,
            aboveDetail: { "\(Int(($0 * 60).rounded())) min above your usual sleep — a positive recovery sign." },
            belowDetail: { "\(Int(($0 * 60).rounded())) min below your usual sleep." },
            nearDetail: "Close to your usual sleep duration.")

        let hrv = driver(
            kind: .hrv, title: "HRV", higherIsBetter: true,
            format: { "\(Int($0.rounded())) ms" },
            aboveDetail: { _ in "Above your usual range — usually a good recovery sign." },
            belowDetail: { _ in "Below your usual range — recovery may be lower today." },
            nearDetail: "Within your usual range.")

        let rhr = driver(
            kind: .restingHeartRate, title: "Resting HR", higherIsBetter: false,
            format: { "\(Int($0.rounded())) bpm" },
            aboveDetail: { "\(Int($0.rounded())) bpm above your baseline — can reflect strain or poor recovery." },
            belowDetail: { "\(Int($0.rounded())) bpm below your baseline — within a good range." },
            nearDetail: "Close to your usual resting heart rate.")

        // Strain driver: yesterday's active energy vs the active-energy baseline.
        let strain: ScoreDriver = {
            let kcalText: (Double) -> String = { "\(Int($0.rounded())) kcal" }
            guard let yesterday = input.activeEnergyYesterday else {
                return ScoreDriver(kind: nil, title: "Strain",
                                   symbolName: "flame.fill",
                                   todayText: "--",
                                   baselineText: "No data yesterday",
                                   detail: "No activity data from yesterday to estimate strain.",
                                   impact: .unknown)
            }
            let base = signals[.activeEnergy]?.baseline
            guard hasBaseline, let base, base.isAvailable, base.standardDeviation > 0 else {
                return ScoreDriver(kind: nil, title: "Strain",
                                   symbolName: "flame.fill",
                                   todayText: kcalText(yesterday),
                                   baselineText: "Building baseline",
                                   detail: "Not enough history yet to compare yesterday's load against your usual.",
                                   impact: .unknown)
            }
            let z = BaselineMath.zScore(value: yesterday, mean: base.mean,
                                        standardDeviation: base.standardDeviation)
            let impact: ScoreDriver.Impact = z > 0.5 ? .hurt : (z < -0.5 ? .helped : .neutral)
            let detail: String
            switch impact {
            case .hurt:    detail = "Yesterday's activity was above your usual load, so today needs more recovery."
            case .helped:  detail = "Yesterday was lighter than usual, which supports recovery today."
            default:       detail = "Yesterday's activity load was close to your usual."
            }
            return ScoreDriver(kind: nil, title: "Strain",
                               symbolName: "flame.fill",
                               todayText: kcalText(yesterday),
                               baselineText: "Baseline \(kcalText(base.mean))",
                               detail: detail,
                               impact: impact)
        }()

        return [sleep, hrv, rhr, strain]
    }

    // MARK: - Summary

    private static func summaryText(status: HealthStatusLabel,
                                    confidence: StatusConfidence,
                                    topInsight: HealthStatusInsight?,
                                    hasBaseline: Bool) -> String {
        guard hasBaseline else {
            return "Not enough baseline data yet — this is a low-confidence estimate."
        }
        switch status {
        case .recovered:
            return "Your signals are at or above your usual baseline today."
        case .normal:
            return topInsight?.detail ?? "Today looks close to your personal baseline."
        case .mildStrain:
            return topInsight?.detail ?? "A few signals are slightly below your usual baseline."
        case .recoveryNeeded:
            return topInsight?.detail ?? "Several signals are below your usual baseline — consider an easier day."
        case .highFatigue:
            return topInsight?.detail ?? "Several signals are well below your usual baseline today."
        case .unusualStrain:
            return "Your data is outside your usual baseline — resting heart rate and HRV both look off."
        case .possibleIllnessSignal:
            return "Several signals are outside your usual baseline. This is a trend signal, not a diagnosis."
        }
    }
}
