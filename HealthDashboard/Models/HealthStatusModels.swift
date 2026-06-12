import Foundation

// MARK: - Health Status Models
//
// Data types for the rule-based, equation-driven "how might I feel today"
// estimation system. These are pure value types with no HealthKit dependency
// so the whole calculation layer works with mock data today and real Apple
// Health data later.
//
// ── IMPORTANT SAFETY NOTE ──────────────────────────────────────────────────
// Nothing here diagnoses a medical condition. Scores are personal-trend
// estimates only: they describe how today compares to *your own* recent
// baseline. Wording is intentionally cautious ("possible illness signal",
// "outside your usual baseline") and never states that the user is sick.
// ───────────────────────────────────────────────────────────────────────────

// MARK: - Baseline window

/// How many trailing days of history are used to build a personal baseline.
/// 14 days is the default; 7- and 30-day windows are supported for the future.
enum BaselineWindow: Int, CaseIterable {
    case sevenDay   = 7
    case fourteenDay = 14
    case thirtyDay  = 30

    var days: Int { rawValue }

    var displayName: String {
        switch self {
        case .sevenDay:   return "7-day"
        case .fourteenDay: return "14-day"
        case .thirtyDay:  return "30-day"
        }
    }

    /// At least this many valid days are required before we draw strong
    /// conclusions. Below this we fall back to neutral scoring + low confidence.
    static let minimumValidDays = 5
}

// MARK: - Metric identity

/// The metrics the engine knows how to reason about. Respiratory rate and
/// wrist temperature are included now so the UI and rules are ready for them,
/// even though real values are wired in later.
enum HealthMetricKind: String, CaseIterable {
    case restingHeartRate
    case hrv
    case sleepDuration
    case sleepConsistency
    case activeEnergy
    case exerciseMinutes
    case steps
    case respiratoryRate
    case wristTemperature

    var displayName: String {
        switch self {
        case .restingHeartRate: return "Resting heart rate"
        case .hrv:              return "HRV"
        case .sleepDuration:    return "Sleep duration"
        case .sleepConsistency: return "Sleep consistency"
        case .activeEnergy:     return "Active energy"
        case .exerciseMinutes:  return "Exercise minutes"
        case .steps:            return "Steps"
        case .respiratoryRate:  return "Respiratory rate"
        case .wristTemperature: return "Wrist temperature"
        }
    }

    var symbolName: String {
        switch self {
        case .restingHeartRate: return "heart.fill"
        case .hrv:              return "waveform.path.ecg"
        case .sleepDuration:    return "bed.double.fill"
        case .sleepConsistency: return "clock.arrow.circlepath"
        case .activeEnergy:     return "flame.fill"
        case .exerciseMinutes:  return "figure.run"
        case .steps:            return "figure.walk"
        case .respiratoryRate:  return "lungs.fill"
        case .wristTemperature: return "thermometer.medium"
        }
    }
}

// MARK: - Inputs

/// A single metric's today value plus its trailing daily history.
///
/// `history` is ordered oldest → newest and may contain `nil` for days where
/// the metric was missing. The engine builds the baseline from `history` and
/// compares `today` against it.
struct MetricSeries {
    var today: Double?
    var history: [Double?]

    init(today: Double? = nil, history: [Double?] = []) {
        self.today = today
        self.history = history
    }

    static let empty = MetricSeries()
}

/// Everything the engine needs to estimate today's status. All values are
/// optional so the engine degrades gracefully when data is missing.
///
/// This is deliberately HealthKit-free: today it is populated from mock data;
/// later the same shape is filled from HealthKit queries.
struct HealthStatusInput {
    /// Baseline window to use (default 14 days).
    var window: BaselineWindow = .fourteenDay

    // Recovery / strain signals
    var restingHeartRate: MetricSeries = .empty   // bpm
    var hrv:              MetricSeries = .empty   // ms (SDNN)
    var sleepDuration:    MetricSeries = .empty   // hours
    var sleepStart:       MetricSeries = .empty   // minutes after 22:00 (consistency proxy)
    var activeEnergy:     MetricSeries = .empty   // kcal (today + history)
    var exerciseMinutes:  MetricSeries = .empty   // minutes
    var steps:            MetricSeries = .empty   // count

    // Future signals — wired in with HealthKit later.
    var respiratoryRate:  MetricSeries = .empty   // breaths/min
    var wristTemperature: MetricSeries = .empty   // °F (today + history)

    /// Yesterday's active energy, used as a recovery "activity load" input
    /// (high load yesterday lowers today's recovery).
    var activeEnergyYesterday: Double?

    init() {}
}

// MARK: - Baseline output

/// A computed personal baseline for one metric over a window.
struct MetricBaseline {
    let mean: Double
    let standardDeviation: Double
    let validDayCount: Int
    let window: BaselineWindow

    /// We have at least one valid day to compare against.
    var isAvailable: Bool { validDayCount >= 1 }

    /// Enough valid days to draw a strong conclusion.
    var isReliable: Bool { validDayCount >= BaselineWindow.minimumValidDays }
}

/// Today's reading of one metric paired with its baseline and z-score.
struct MetricSignal {
    let kind: HealthMetricKind
    let todayValue: Double?
    let baseline: MetricBaseline
    /// z-score of today vs baseline, or `nil` when today or the baseline is
    /// missing (no spread / no value).
    let zScore: Double?

    var isAvailable: Bool { todayValue != nil && baseline.isAvailable }

    /// Signed difference of today from the baseline mean, in the metric's
    /// native unit (e.g. +8 bpm, -0.7 h).
    var delta: Double? {
        guard let v = todayValue, baseline.isAvailable else { return nil }
        return v - baseline.mean
    }

    /// Fractional difference from baseline (e.g. -0.18 for "18% below").
    var percentDifference: Double? {
        guard let v = todayValue, baseline.isAvailable else { return nil }
        return BaselineMath.percentDifference(value: v, baseline: baseline.mean)
    }
}

// MARK: - Status label

/// The user-facing status. Wording is intentionally cautious and never
/// diagnostic. `possibleIllnessSignal` only appears when several independent
/// metrics are simultaneously outside the personal baseline.
enum HealthStatusLabel: String {
    case recovered            = "Recovered"
    case normal               = "Normal"
    case mildStrain           = "Mild strain"
    case recoveryNeeded       = "Recovery needed"
    case highFatigue          = "High fatigue"
    case unusualStrain        = "Unusual strain"
    case possibleIllnessSignal = "Possible illness signal"

    /// SF Symbol used to represent the state.
    var symbolName: String {
        switch self {
        case .recovered:            return "checkmark.seal.fill"
        case .normal:               return "checkmark.circle.fill"
        case .mildStrain:           return "gauge.medium"
        case .recoveryNeeded:       return "battery.25"
        case .highFatigue:          return "battery.0"
        case .unusualStrain:        return "exclamationmark.triangle.fill"
        case .possibleIllnessSignal: return "waveform.path.ecg.rectangle"
        }
    }

    /// Named color (mapped to SwiftUI / CSS colors in the views).
    var colorName: String {
        switch self {
        case .recovered:            return "green"
        case .normal:               return "blue"
        case .mildStrain:           return "teal"
        case .recoveryNeeded:       return "orange"
        case .highFatigue:          return "red"
        case .unusualStrain:        return "orange"
        case .possibleIllnessSignal: return "red"
        }
    }
}

// MARK: - Confidence

/// How much to trust today's estimate, driven by baseline coverage and
/// availability of the major metrics (sleep, HRV, resting HR).
enum StatusConfidence: String {
    case low    = "Low"
    case medium = "Medium"
    case high   = "High"

    var displayName: String { rawValue }

    var detail: String {
        switch self {
        case .low:    return "Limited baseline or missing key data"
        case .medium: return "Building a personal baseline"
        case .high:   return "Strong personal baseline"
        }
    }
}

// MARK: - Insight

/// A single human-readable factor explaining the status (a "Why?" row).
struct HealthStatusInsight: Identifiable {
    let id = UUID()
    let title: String
    let detail: String
    let severity: Severity
    let relatedMetric: HealthMetricKind?
    let symbolName: String

    enum Severity: Equatable {
        case normal   // neutral / informational
        case notice   // mildly outside baseline
        case warning  // clearly outside baseline

        var colorName: String {
            switch self {
            case .normal:  return "secondary"
            case .notice:  return "orange"
            case .warning: return "red"
            }
        }
    }
}

// MARK: - Score drivers

/// One structured "Why this score?" entry: a metric's value today against the
/// personal baseline, and whether it pushed today's recovery up or down.
/// Values are pre-formatted so the UI can render them directly.
struct ScoreDriver: Identifiable {
    enum Impact {
        case helped     // pushed recovery up
        case hurt       // pushed recovery down
        case neutral    // close to baseline
        case unknown    // missing data or no baseline yet

        var chipText: String {
            switch self {
            case .helped:  return "Helped"
            case .hurt:    return "Hurt"
            case .neutral: return "Neutral"
            case .unknown: return "No data"
            }
        }
    }

    let id = UUID()
    /// The metric behind this driver; `nil` for the combined strain/load driver.
    let kind: HealthMetricKind?
    let title: String
    let symbolName: String
    let todayText: String        // e.g. "7h 24m", "64 ms", "--"
    let baselineText: String     // e.g. "Baseline 7h 06m", "Building baseline"
    let detail: String           // plain-language explanation
    let impact: Impact
}

// MARK: - Result

/// The full output of `HealthStatusEngine.evaluate(_:)`.
struct HealthStatusResult {
    let recoveryScore: Int        // 0–100, higher = more recovered
    let bodyBattery: Int          // 0–100, estimated available energy
    let fatigueScore: Int         // 0–100, higher = more fatigued
    let illnessSignalScore: Int   // 0–100, higher = more unusual / possible illness
    let strainScore: Int          // 0–100, higher = more physical strain

    let status: HealthStatusLabel
    let confidence: StatusConfidence
    let insights: [HealthStatusInsight]

    /// Structured "Why this score?" rows (sleep, HRV, resting HR, strain).
    let drivers: [ScoreDriver]

    /// One-sentence, plain-language summary for the recovery card.
    let summary: String

    /// String form of the status label (matches the requested model shape).
    var statusLabel: String { status.rawValue }
}
