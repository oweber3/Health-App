import Foundation

// MARK: - Recovery Score Calculator
//
// The Recovery score (0–100) estimates how recovered you are today.
// Each input metric is normalized to a 0–1 sub-score, then multiplied by
// its weight (defined in RecoveryWeights). All weighted sub-scores are summed
// to produce the final 0–100 score.
//
// Normalization targets (adjust to match your personal baselines):
//   Sleep duration:    target 8h, floor 4h
//   Sleep consistency: deviation from 7-day average, ±2h window
//   Resting HR:        lower is better; baseline derived from 7-day avg
//   HRV:               higher is better; baseline derived from 7-day avg
//   Activity load:     active kcal yesterday; high load reduces recovery
//   Steps:             moderate steps (≥5k) are neutral/positive

struct RecoveryScoreInput {
    // Today / last night values
    let sleepDurationHours: Double?         // hours slept last night
    let sleepConsistencyDeviationHours: Double?  // |today – 7-day avg| in hours

    let restingHeartRate: Double?           // today's resting HR (bpm)
    let restingHRBaseline: Double?          // 7-day average resting HR

    let hrv: Double?                        // today's HRV SDNN (ms)
    let hrvBaseline: Double?                // 7-day average HRV

    let activeEnergyYesterday: Double?      // kcal (workout strain proxy)
    let stepsToday: Int?
}

// NOTE: Renamed from `RecoveryScoreCalculator` to avoid a name collision with
// the newer baseline-driven calculator in Services/RecoveryScoreCalculator.swift.
// This legacy calculator still powers the simple Recovery ring fallback.
enum LegacyRecoveryScoreCalculator {

    // MARK: Primary entry point

    static func calculate(input: RecoveryScoreInput) -> RecoveryScore {
        let components = buildComponents(from: input)
        let rawScore = computeRaw(components)
        let clamped  = min(100, max(0, Int(rawScore.rounded())))
        let label    = labelFor(score: clamped)

        return RecoveryScore(
            value: clamped,
            label: label,
            components: components,
            date: Date()
        )
    }

    // MARK: Build sub-scores

    private static func buildComponents(from input: RecoveryScoreInput) -> RecoveryComponents {
        let sleepScore       = sleepSubScore(input.sleepDurationHours)
        let consistencyScore = consistencySubScore(input.sleepConsistencyDeviationHours)
        let rhrScore         = rhrSubScore(current: input.restingHeartRate,
                                           baseline: input.restingHRBaseline)
        let hrvScore         = hrvSubScore(current: input.hrv,
                                           baseline: input.hrvBaseline)
        let activityScore    = activitySubScore(input.activeEnergyYesterday)
        let stepsScore       = stepsSubScore(input.stepsToday)

        return RecoveryComponents(
            sleepScore:            sleepScore,
            sleepConsistencyScore: consistencyScore,
            restingHRScore:        rhrScore,
            hrvScore:              hrvScore,
            activityLoadScore:     activityScore,
            stepsScore:            stepsScore
        )
    }

    private static func computeRaw(_ c: RecoveryComponents) -> Double {
        c.sleepScore            * RecoveryWeights.sleep
        + c.sleepConsistencyScore * RecoveryWeights.sleepConsistency
        + c.restingHRScore        * RecoveryWeights.restingHR
        + c.hrvScore              * RecoveryWeights.hrv
        + c.activityLoadScore     * RecoveryWeights.activityLoad
        + c.stepsScore            * RecoveryWeights.steps
    }

    // MARK: Sub-score normalizations

    // Sleep duration: 0h → 0.0, 8h → 1.0, linear between 4h–8h
    private static func sleepSubScore(_ hours: Double?) -> Double {
        guard let h = hours else { return 0.5 }
        let floor:  Double = 4.0
        let target: Double = 8.0
        if h >= target { return 1.0 }
        if h <= floor  { return 0.0 }
        return (h - floor) / (target - floor)
    }

    // Sleep consistency: deviation of 0h → 1.0, ≥2h deviation → 0.0
    private static func consistencySubScore(_ deviationHours: Double?) -> Double {
        guard let d = deviationHours else { return 0.5 }
        let maxDeviation: Double = 2.0
        return max(0, 1 - (d / maxDeviation))
    }

    // Resting HR: at or below baseline → 1.0; 15 bpm above baseline → 0.0
    private static func rhrSubScore(current: Double?, baseline: Double?) -> Double {
        guard let rhr = current, let base = baseline else {
            if let rhr = current { return rhrAbsoluteSubScore(rhr) }
            return 0.5
        }
        let delta = rhr - base       // positive = elevated
        let maxDelta: Double = 15.0
        if delta <= 0 { return 1.0 }
        return max(0, 1 - (delta / maxDelta))
    }

    // Fallback when no baseline: 50 bpm → 1.0, 80 bpm → 0.0
    private static func rhrAbsoluteSubScore(_ rhr: Double) -> Double {
        let best:  Double = 50
        let worst: Double = 80
        if rhr <= best  { return 1.0 }
        if rhr >= worst { return 0.0 }
        return 1 - ((rhr - best) / (worst - best))
    }

    // HRV: at or above baseline → 1.0; 40% below baseline → 0.0
    private static func hrvSubScore(current: Double?, baseline: Double?) -> Double {
        guard let hrv = current, let base = baseline, base > 0 else {
            if let hrv = current { return hrvAbsoluteSubScore(hrv) }
            return 0.5
        }
        let ratio = hrv / base    // < 1 = suppressed
        let floor: Double = 0.6   // 40% below baseline = 0.0
        if ratio >= 1.0    { return 1.0 }
        if ratio <= floor  { return 0.0 }
        return (ratio - floor) / (1.0 - floor)
    }

    // Fallback: HRV 80ms → 1.0, HRV 20ms → 0.0
    private static func hrvAbsoluteSubScore(_ hrv: Double) -> Double {
        let best:  Double = 80
        let worst: Double = 20
        if hrv >= best  { return 1.0 }
        if hrv <= worst { return 0.0 }
        return (hrv - worst) / (best - worst)
    }

    // Activity load (previous day): 0 kcal → 1.0, 800+ kcal → 0.0
    // High activity yesterday reduces today's recovery score.
    private static func activitySubScore(_ kcal: Double?) -> Double {
        guard let k = kcal else { return 0.7 }
        let low:  Double = 200
        let high: Double = 800
        if k <= low  { return 1.0 }
        if k >= high { return 0.0 }
        return 1 - ((k - low) / (high - low))
    }

    // Steps: 0 → 0.5, ≥8000 → 1.0  (light movement is neutral–good)
    private static func stepsSubScore(_ steps: Int?) -> Double {
        guard let s = steps else { return 0.5 }
        let target = 8000.0
        let d = Double(s)
        if d >= target { return 1.0 }
        return 0.5 + 0.5 * (d / target)
    }

    // MARK: Label

    static func labelFor(score: Int) -> RecoveryScore.RecoveryLabel {
        switch score {
        case 75...100: return .recovered
        case 50..<75:  return .normal
        case 25..<50:  return .low
        default:       return .drained
        }
    }
}
