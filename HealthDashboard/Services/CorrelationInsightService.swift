import Foundation

// MARK: - CorrelationInsightService
//
// Lightweight, non-causal associations between manually-logged lifestyle
// tags and sleep duration. Intentionally conservative: it only speaks when
// there is a reasonable sample, and it uses "averages"/"associated with"
// language rather than implying cause.
//
// Pure Swift, no HealthKit dependency. HRV/heart correlations are left as a
// future extension; heart trends are accepted now so the signature is stable.

enum CorrelationInsightService {

    /// Minimum number of tagged days required before reporting an association.
    private static let minTaggedDays = 5
    /// Minimum average sleep gap (hours) worth surfacing.
    private static let minSleepDeltaHours = 0.5

    static func makeTagInsights(entries: [DailyHealthJournalEntry],
                                heartTrends: [HeartTrend],
                                sleepTrends: [SleepTrend]) -> [HealthInsight] {
        // Index sleep duration by calendar day for quick lookup.
        var sleepByDay: [Date: Double] = [:]
        for trend in sleepTrends {
            let day = Calendar.current.startOfDay(for: trend.date)
            sleepByDay[day] = trend.durationHours
        }
        guard !sleepByDay.isEmpty else { return [] }

        var insights: [HealthInsight] = []

        for tag in LifestyleTag.allCases {
            var taggedSleep: [Double] = []
            var untaggedSleep: [Double] = []

            for (day, hours) in sleepByDay {
                let entry = entries.first { Calendar.current.isDate($0.date, inSameDayAs: day) }
                if entry?.tags.contains(tag) == true {
                    taggedSleep.append(hours)
                } else {
                    untaggedSleep.append(hours)
                }
            }

            guard taggedSleep.count >= minTaggedDays, !untaggedSleep.isEmpty else { continue }

            let taggedAvg   = taggedSleep.reduce(0, +) / Double(taggedSleep.count)
            let untaggedAvg = untaggedSleep.reduce(0, +) / Double(untaggedSleep.count)
            let delta = taggedAvg - untaggedAvg

            guard abs(delta) >= minSleepDeltaHours else { continue }

            let minutes = Int((abs(delta) * 60).rounded())
            let direction = delta < 0 ? "lower" : "higher"
            insights.append(
                HealthInsight(
                    category: .sleep,
                    message: "Sleep averages \(minutes) min \(direction) on days tagged \(tag.title).",
                    severity: delta < 0 ? .warning : .info
                )
            )
        }

        return insights
    }
}
