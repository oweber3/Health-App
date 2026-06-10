import Foundation

// MARK: - RecoveryScoreCalculator (Health Status calculation layer)
//
// This is the single place where every health-status equation lives. The
// `HealthStatusEngine` builds a `ScoringContext` of z-scores from the raw
// input, then asks this calculator for each of the five scores:
//
//   • recoveryScore       – how recovered you are (0–100, higher better)
//   • bodyBattery         – estimated available energy (0–100, higher better)
//   • fatigueScore        – how fatigued you are (0–100, higher = more tired)
//   • strainScore         – physical strain from today's load (0–100)
//   • illnessSignalScore  – how far the data drifts toward illness/strain (0–100)
//
// Every weight is a tunable constant in `ScoreWeights` so the formulas can be
// adjusted without touching the math. All scores compare today against the
// user's *personal* baseline (via z-scores), never against generic norms.
//
// SAFETY: `illnessSignalScore` is a trend signal only. It never asserts the
// user is ill — that wording lives in the engine's cautious labels.

/// z-scores and a few absolute fallbacks describing today vs the personal
/// baseline. Sign convention is the raw z-score: (today − mean) / sd, so a
/// positive value always means "above your average".
struct ScoringContext {
    var restingHRz: Double?          // + = resting HR above baseline (worse)
    var hrvZ: Double?                // + = HRV above baseline (better)
    var sleepDurationZ: Double?      // + = slept more than baseline (better)
    var sleepConsistencyZ: Double?   // ≥0, larger = bedtime further from usual (worse)
    var activeEnergyTodayZ: Double?  // + = more active energy today than usual
    var exerciseMinutesZ: Double?    // + = more exercise today than usual
    var stepsZ: Double?              // + = more steps today than usual
    var activityLoadYesterdayZ: Double?  // + = harder day yesterday than usual
    var respiratoryRateZ: Double?    // + = breathing faster than baseline
    var wristTempDeltaF: Double?     // today − baseline, °F (+ = warmer)

    // Absolute fallbacks (used when a baseline isn't available)
    var sleepDurationHours: Double?
    var sleepDurationBaseline: Double?
    var activeEnergyToday: Double?
}

/// All tunable weights. Numbers map directly to the point budgets described in
/// the spec, so they are easy to find and adjust.
struct ScoreWeights {
    // ── Recovery (starts at `recoveryBaseline`) ──
    var recoveryBaseline: Double = 70

    var sleepDurationBonus: Double    = 15   // good sleep duration
    var sleepConsistencyBonus: Double = 10   // consistent bedtime
    var hrvBonus: Double              = 10   // HRV at/above baseline
    var restingHRBonus: Double        = 5    // resting HR at/below baseline

    var sleepDebtPenalty: Double      = 15   // short sleep
    var lowHRVPenalty: Double         = 15   // HRV below baseline
    var elevatedRHRPenalty: Double    = 15   // resting HR above baseline
    var activityLoadPenalty: Double   = 10   // hard day yesterday
    var inconsistencyPenalty: Double  = 10   // erratic bedtime

    // ── Body Battery ──
    var sleepRechargeMax: Double   = 60   // recharge from last night's sleep
    var hrvRechargeMax: Double     = 20   // recharge from HRV
    var restingHRRechargeMax: Double = 10 // recharge from low resting HR
    var activityDrainMax: Double   = 25   // drain from today's activity
    var strainDrainMax: Double     = 20   // drain from accumulated strain

    // ── Fatigue (components sum to ~100) ──
    var fatigueSleepDebt: Double     = 30
    var fatigueLowHRV: Double        = 25
    var fatigueElevatedRHR: Double   = 20
    var fatigueActivity: Double      = 15
    var fatigueConsistency: Double   = 10

    // ── Strain (per-component max, averaged) ──
    var strainComponentMax: Double = 100

    // ── Illness signal ──
    var illnessMild: Double   = 25   // one mildly abnormal signal
    var illnessStrong: Double = 45   // one strongly abnormal signal

    /// z at which a bonus/penalty reaches its full value. ~1.5 SD from baseline.
    var fullDeviationZ: Double = 1.5

    static let `default` = ScoreWeights()
}

enum RecoveryScoreCalculator {

    // MARK: - Recovery score
    //
    // recoveryScore =
    //   70
    //   + sleepDurationBonus + sleepConsistencyBonus + hrvBonus + restingHRBonus
    //   − sleepDebtPenalty − lowHRVPenalty − elevatedRHRPenalty
    //   − activityLoadPenalty − inconsistencyPenalty
    static func recoveryScore(_ c: ScoringContext, weights w: ScoreWeights = .default) -> Int {
        var score = w.recoveryBaseline

        // Bonuses — reward being at or better than your personal baseline.
        score += rewardAbove(c.sleepDurationZ, max: w.sleepDurationBonus, fullZ: w.fullDeviationZ)
        score += consistencyBonus(c.sleepConsistencyZ, max: w.sleepConsistencyBonus, fullZ: w.fullDeviationZ)
        score += rewardAbove(c.hrvZ, max: w.hrvBonus, fullZ: w.fullDeviationZ)
        score += rewardBelow(c.restingHRz, max: w.restingHRBonus, fullZ: w.fullDeviationZ)

        // Penalties — subtract for being worse than your personal baseline.
        score -= rewardBelow(c.sleepDurationZ, max: w.sleepDebtPenalty, fullZ: w.fullDeviationZ)
        score -= rewardBelow(c.hrvZ, max: w.lowHRVPenalty, fullZ: w.fullDeviationZ)
        score -= rewardAbove(c.restingHRz, max: w.elevatedRHRPenalty, fullZ: w.fullDeviationZ)
        score -= rewardAbove(c.activityLoadYesterdayZ, max: w.activityLoadPenalty, fullZ: w.fullDeviationZ)
        score -= inconsistencyPenalty(c.sleepConsistencyZ, max: w.inconsistencyPenalty, fullZ: w.fullDeviationZ)

        return clampScore(score)
    }

    // MARK: - Body Battery
    //
    // bodyBattery =
    //   sleepRecharge + hrvRecharge + restingHRRecharge
    //   − activityDrain − strainDrain
    static func bodyBattery(_ c: ScoringContext, weights w: ScoreWeights = .default) -> Int {
        let sleepRecharge   = sleepRechargePoints(c, max: w.sleepRechargeMax)
        // HRV / resting HR recharge are centered on the baseline: at your
        // average you get half the budget, above/below scales up or down.
        let hrvRecharge     = centeredPoints(c.hrvZ, max: w.hrvRechargeMax, fullZ: w.fullDeviationZ)
        let restingRecharge = centeredPoints(c.restingHRz.map { -$0 }, max: w.restingHRRechargeMax, fullZ: w.fullDeviationZ)
        let activityDrain   = activityDrainPoints(c, max: w.activityDrainMax, fullZ: w.fullDeviationZ)
        let strainDrain     = Double(strainScore(c, weights: w)) / 100.0 * w.strainDrainMax

        let battery = sleepRecharge + hrvRecharge + restingRecharge - activityDrain - strainDrain
        return clampScore(battery)
    }

    // MARK: - Strain
    //
    // Physical strain from *today's* load relative to your usual load. Only
    // above-baseline load adds strain; an easy day scores near zero.
    static func strainScore(_ c: ScoringContext, weights w: ScoreWeights = .default) -> Int {
        var components: [Double] = []
        if c.activeEnergyTodayZ != nil {
            components.append(rewardAbove(c.activeEnergyTodayZ, max: w.strainComponentMax, fullZ: 2.0))
        }
        if c.exerciseMinutesZ != nil {
            components.append(rewardAbove(c.exerciseMinutesZ, max: w.strainComponentMax, fullZ: 2.0))
        }
        if c.stepsZ != nil {
            components.append(rewardAbove(c.stepsZ, max: w.strainComponentMax, fullZ: 2.0))
        }
        guard !components.isEmpty else { return 0 }
        return clampScore(components.reduce(0, +) / Double(components.count))
    }

    // MARK: - Fatigue
    //
    // fatigueScore =
    //   sleepDebt + lowHRV + elevatedRHR + activityLoad + sleepConsistency
    static func fatigueScore(_ c: ScoringContext, weights w: ScoreWeights = .default) -> Int {
        let sleepDebt   = rewardBelow(c.sleepDurationZ, max: w.fatigueSleepDebt, fullZ: w.fullDeviationZ)
        let lowHRV      = rewardBelow(c.hrvZ, max: w.fatigueLowHRV, fullZ: w.fullDeviationZ)
        let elevatedRHR = rewardAbove(c.restingHRz, max: w.fatigueElevatedRHR, fullZ: w.fullDeviationZ)
        let activity    = rewardAbove(c.activityLoadYesterdayZ ?? c.activeEnergyTodayZ,
                                      max: w.fatigueActivity, fullZ: w.fullDeviationZ)
        let consistency = inconsistencyPenalty(c.sleepConsistencyZ, max: w.fatigueConsistency, fullZ: w.fullDeviationZ)

        return clampScore(sleepDebt + lowHRV + elevatedRHR + activity + consistency)
    }

    // MARK: - Illness signal
    //
    // Higher = the data drifts further toward illness / unusual strain. Each
    // independent abnormal metric adds a mild or strong amount. The engine only
    // surfaces "Possible illness signal" when *two or more* independent signals
    // are abnormal — never on a single metric.
    //
    // Returns both the 0–100 score and the count of independent abnormal signals.
    static func illnessSignal(_ c: ScoringContext, weights w: ScoreWeights = .default) -> (score: Int, abnormalSignals: Int) {
        var score = 0.0
        var signals = 0

        // Resting heart rate elevated.
        if let z = c.restingHRz {
            if z > 2.0 { score += w.illnessStrong; signals += 1 }
            else if z > 1.0 { score += w.illnessMild; signals += 1 }
        }
        // HRV suppressed.
        if let z = c.hrvZ {
            if z < -2.0 { score += w.illnessStrong; signals += 1 }
            else if z < -1.0 { score += w.illnessMild; signals += 1 }
        }
        // Sleep meaningfully shorter than baseline (< 80%).
        if let hrs = c.sleepDurationHours, let base = c.sleepDurationBaseline, base > 0, hrs < 0.8 * base {
            score += w.illnessMild; signals += 1
        }
        // Respiratory rate elevated (future signal).
        if let z = c.respiratoryRateZ, z > 1.5 {
            score += w.illnessStrong; signals += 1
        }
        // Wrist temperature elevated (future signal).
        if let deltaF = c.wristTempDeltaF, deltaF > 1.0 {
            score += w.illnessStrong; signals += 1
        }
        // Sudden activity drop combined with elevated resting HR.
        if let load = c.activityLoadYesterdayZ, let rhr = c.restingHRz, load < -1.0, rhr > 1.0 {
            score += w.illnessMild; signals += 1
        }

        return (clampScore(score), signals)
    }

    // MARK: - Shared shaping helpers
    //
    // These convert z-scores into point values. `fullZ` is the deviation at
    // which the bonus/penalty reaches its full magnitude.

    /// Reward that grows as `z` rises above the baseline (z > 0).
    private static func rewardAbove(_ z: Double?, max: Double, fullZ: Double) -> Double {
        guard let z else { return 0 }
        return BaselineMath.clamp(z / fullZ, 0, 1) * max
    }

    /// Reward that grows as `z` falls below the baseline (z < 0).
    private static func rewardBelow(_ z: Double?, max: Double, fullZ: Double) -> Double {
        guard let z else { return 0 }
        return BaselineMath.clamp(-z / fullZ, 0, 1) * max
    }

    /// Consistency bonus: full when bedtime is right on your usual time
    /// (z ≈ 0), fading to zero by `fullZ` of deviation.
    private static func consistencyBonus(_ z: Double?, max: Double, fullZ: Double) -> Double {
        guard let z else { return 0 }
        return BaselineMath.clamp(1 - z / fullZ, 0, 1) * max
    }

    /// Inconsistency penalty: zero until bedtime drifts past `fullZ`, then
    /// grows up to its max by `2 * fullZ`. Complements `consistencyBonus`
    /// without double-counting the mid range.
    private static func inconsistencyPenalty(_ z: Double?, max: Double, fullZ: Double) -> Double {
        guard let z else { return 0 }
        return BaselineMath.clamp((z - fullZ) / fullZ, 0, 1) * max
    }

    /// Points centered on the baseline: half the budget at z = 0, scaling to
    /// full at +fullZ and to zero at −fullZ.
    private static func centeredPoints(_ z: Double?, max: Double, fullZ: Double) -> Double {
        guard let z else { return max * 0.5 }
        return BaselineMath.clamp(0.5 + z / (2 * fullZ), 0, 1) * max
    }

    /// Sleep recharge: scales with how close last night's sleep came to your
    /// usual duration (or an 8h target when no baseline exists).
    private static func sleepRechargePoints(_ c: ScoringContext, max: Double) -> Double {
        let target = c.sleepDurationBaseline ?? 8.0
        guard let hours = c.sleepDurationHours, target > 0 else { return max * 0.5 }
        let ratio = BaselineMath.clamp(hours / target, 0, 1)
        return ratio * max
    }

    /// Activity drain: only above-baseline activity drains the battery. Falls
    /// back to an absolute estimate (today's kcal vs ~600) when no baseline.
    private static func activityDrainPoints(_ c: ScoringContext, max: Double, fullZ: Double) -> Double {
        if let z = c.activeEnergyTodayZ {
            return BaselineMath.clamp(z / fullZ, 0, 1) * max
        }
        if let kcal = c.activeEnergyToday {
            return BaselineMath.clamp(kcal / 600, 0, 1) * max
        }
        return 0
    }

    // MARK: - Clamp

    /// Round and clamp a raw score into the 0–100 integer range.
    private static func clampScore(_ value: Double) -> Int {
        Int(BaselineMath.clamp(value.rounded(), 0, 100))
    }
}
