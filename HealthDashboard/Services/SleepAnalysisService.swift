import Foundation

// MARK: - SleepAnalysisService
//
// Pure Swift sleep analytics with no HealthKit dependency, so it is easy to
// reason about and test. All calculations operate on `[SleepTrend]` values,
// which carry duration plus optional sleep start/end timing.
//
// Conventions:
//   • Trends are assumed sorted oldest → newest. Window helpers take the
//     most recent N entries (the suffix).
//   • Times are compared in "minutes after noon" so bedtimes that cross
//     midnight average correctly (11:30 PM ≈ 12:30 AM, not 23h apart).

enum SleepAnalysisService {

    // Default sleep need until enough personal baseline exists.
    static let defaultNormalSleepHours = 8.0
    private static let minNormalSleepHours = 6.0
    private static let maxNormalSleepHours = 9.5

    // MARK: Sleep Debt

    static func makeSleepDebtSummary(trends: [SleepTrend]) -> SleepDebtSummary {
        let normal = normalSleepHours(trends: trends)

        return SleepDebtSummary(
            normalSleepHours: normal,
            debt3DayHours:    debt(trends: trends, window: 3, normal: normal),
            debt7DayHours:    debt(trends: trends, window: 7, normal: normal),
            debt14DayHours:   debt(trends: trends, window: 14, normal: normal),
            average3DayHours:  averageHours(trends: trends, window: 3),
            average7DayHours:  averageHours(trends: trends, window: 7),
            average14DayHours: averageHours(trends: trends, window: 14),
            availableDays3:  trends.suffix(3).count,
            availableDays7:  trends.suffix(7).count,
            availableDays14: trends.suffix(14).count
        )
    }

    /// The user's personal sleep need, clamped to a sane range. Uses the
    /// 14-day average when available, otherwise the 7-day average, but only
    /// once at least 7 nights of history exist; falls back to the default.
    private static func normalSleepHours(trends: [SleepTrend]) -> Double {
        guard trends.count >= 7 else { return defaultNormalSleepHours }
        let baseline = averageHours(trends: trends, window: 14)
            ?? averageHours(trends: trends, window: 7)
            ?? defaultNormalSleepHours
        return min(maxNormalSleepHours, max(minNormalSleepHours, baseline))
    }

    /// Average actual sleep hours over the most recent `window` nights.
    /// Missing nights simply aren't present in `trends`, so they never count
    /// as zero. Returns nil when no nights are available.
    private static func averageHours(trends: [SleepTrend], window: Int) -> Double? {
        let recent = trends.suffix(window)
        guard !recent.isEmpty else { return nil }
        let total = recent.map(\.durationHours).reduce(0, +)
        return total / Double(recent.count)
    }

    /// Cumulative debt over the most recent `window` nights:
    /// `Σ max(0, normal − actual)` across available nights only.
    private static func debt(trends: [SleepTrend], window: Int, normal: Double) -> Double {
        let recent = trends.suffix(window)
        return recent.reduce(0.0) { partial, trend in
            partial + max(0, normal - trend.durationHours)
        }
    }

    // MARK: Sleep Consistency

    static func makeConsistencySummary(trends: [SleepTrend]) -> SleepConsistencySummary {
        // Use up to the last 14 nights that have both a start and end time.
        let timed = trends.suffix(14).compactMap { trend -> (bed: Int, wake: Int)? in
            guard let start = trend.sleepStart, let end = trend.sleepEnd else { return nil }
            return (minutesAfterNoon(start), minutesAfterNoon(end))
        }

        guard timed.count >= 5 else {
            return SleepConsistencySummary(
                averageBedtimeMinutes: nil,
                averageWakeTimeMinutes: nil,
                bedtimeDeviationMinutes: nil,
                wakeTimeDeviationMinutes: nil,
                consistencyScore: nil,
                status: .insufficientData,
                availableDays: timed.count
            )
        }

        let bedtimes  = timed.map(\.bed)
        let waketimes = timed.map(\.wake)

        let avgBed  = circularAverageMinutes(bedtimes)
        let avgWake = circularAverageMinutes(waketimes)

        let bedDeviation  = meanAbsoluteDeviation(bedtimes,  around: avgBed)
        let wakeDeviation = meanAbsoluteDeviation(waketimes, around: avgWake)

        // Start at 100; bedtime drift costs more than wake drift.
        let raw = 100
            - Int((Double(bedDeviation)  / 2.0).rounded())
            - Int((Double(wakeDeviation) / 3.0).rounded())
        let score = min(100, max(0, raw))

        return SleepConsistencySummary(
            averageBedtimeMinutes: avgBed,
            averageWakeTimeMinutes: avgWake,
            bedtimeDeviationMinutes: bedDeviation,
            wakeTimeDeviationMinutes: wakeDeviation,
            consistencyScore: score,
            status: status(for: score),
            availableDays: timed.count
        )
    }

    private static func status(for score: Int) -> SleepConsistencyStatus {
        switch score {
        case 85...100: return .excellent
        case 70...84:  return .good
        case 50...69:  return .fair
        default:       return .poor
        }
    }

    // MARK: Time helpers

    /// Minutes elapsed since the most recent noon (0...1439). Anchoring at
    /// noon keeps an evening bedtime and an after-midnight bedtime numerically
    /// adjacent instead of a full day apart.
    static func minutesAfterNoon(_ date: Date) -> Int {
        let comps = Calendar.current.dateComponents([.hour, .minute], from: date)
        let minutesAfterMidnight = (comps.hour ?? 0) * 60 + (comps.minute ?? 0)
        return (minutesAfterMidnight - 720 + 1440) % 1440
    }

    /// Average of a set of clock times expressed in minutes-after-noon,
    /// handling wrap-around via vector (circular) averaging.
    static func circularAverageMinutes(_ minutes: [Int]) -> Int {
        guard !minutes.isEmpty else { return 0 }
        var sinSum = 0.0
        var cosSum = 0.0
        for m in minutes {
            let angle = Double(m) / 1440.0 * 2 * .pi
            sinSum += sin(angle)
            cosSum += cos(angle)
        }
        var angle = atan2(sinSum, cosSum)
        if angle < 0 { angle += 2 * .pi }
        return Int((angle / (2 * .pi) * 1440).rounded()) % 1440
    }

    /// Shortest distance between two minute-of-day values around a 24h clock.
    static func shortestMinuteDifference(_ a: Int, _ b: Int) -> Int {
        let diff = abs(a - b) % 1440
        return min(diff, 1440 - diff)
    }

    private static func meanAbsoluteDeviation(_ minutes: [Int], around center: Int) -> Int {
        guard !minutes.isEmpty else { return 0 }
        let total = minutes.reduce(0) { $0 + shortestMinuteDifference($1, center) }
        return Int((Double(total) / Double(minutes.count)).rounded())
    }

    /// Formats a minutes-after-noon value into "11:42 PM" style text.
    static func clockString(fromMinutesAfterNoon minutes: Int) -> String {
        let minutesAfterMidnight = (minutes + 720) % 1440
        let hour = minutesAfterMidnight / 60
        let minute = minutesAfterMidnight % 60
        var comps = DateComponents()
        comps.hour = hour
        comps.minute = minute
        let date = Calendar.current.date(from: comps) ?? Date()
        return date.timeString
    }
}
