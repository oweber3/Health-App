import Foundation
import HealthKit

// MARK: - Mock Health Data
//
// Realistic sample data used to drive the UI in the iOS Simulator and in
// SwiftUI previews, where HealthKit is unavailable. On a physical device the
// view models query HealthKit directly and never touch this file.
//
// This is presentation-only mock data — no real HealthKit queries are added.

enum MockHealthData {

    // MARK: Dashboard

    static var recoveryScore: RecoveryScore {
        let components = RecoveryComponents(
            sleepScore:            0.86,
            sleepConsistencyScore: 0.90,
            restingHRScore:        0.82,
            hrvScore:              0.78,
            activityLoadScore:     0.60,
            stepsScore:            0.92
        )
        return RecoveryScore(value: 78, label: .normal, components: components, date: Date())
    }

    static var sleepMetrics: SleepMetrics {
        let now   = Date()
        let start = Calendar.current.date(byAdding: .hour, value: -8, to: now)
        return SleepMetrics(
            date:               .startOfYesterday,
            totalSleepDuration: 7 * 3600 + 22 * 60,   // 7h 22m
            timeInBed:          7 * 3600 + 48 * 60,    // 7h 48m
            sleepStart:         start,
            sleepEnd:           now,
            stages: SleepStages(
                awake: 12 * 60,
                rem:   1 * 3600 + 45 * 60,
                core:  3 * 3600 + 50 * 60,
                deep:  1 * 3600 + 47 * 60
            ),
            score: 84
        )
    }

    static var heartMetrics: HeartMetrics {
        HeartMetrics(
            date:                    .startOfToday,
            restingHeartRate:        56,
            hrv:                     44,
            averageHeartRate:        68,
            walkingHeartRateAverage: 102
        )
    }

    static var activityMetrics: ActivityMetrics {
        ActivityMetrics(
            date:               .startOfToday,
            steps:              8_241,
            activeEnergyBurned: 480,
            exerciseMinutes:    24,
            standHours:         10,
            workouts: [
                WorkoutSummary(
                    id: UUID(),
                    activityType: .running,
                    duration: 28 * 60,
                    energyBurned: 310,
                    startDate: Calendar.current.date(byAdding: .hour, value: -5, to: Date()) ?? Date(),
                    endDate:   Calendar.current.date(byAdding: .hour, value: -4, to: Date()) ?? Date()
                )
            ]
        )
    }

    static var insights: [HealthInsight] {
        [
            .init(category: .sleep,    message: "Sleep was close to your baseline.",            severity: .positive),
            .init(category: .heart,    message: "HRV is slightly above your 7-day average.",    severity: .positive),
            .init(category: .activity, message: "Activity load is moderate today.",             severity: .info),
        ]
    }

    static let restingHRBaseline: Double = 58
    static let hrvBaseline:       Double = 41
    static let sleepAverageHours: Double = 7.3

    // MARK: Trends (most recent day last)

    static func sleepTrends(days: Int = 7) -> [SleepTrend] {
        let hours: [Double] = [6.9, 7.4, 6.6, 7.8, 7.1, 7.6, 7.4]
        return series(days: days, values: hours).map { SleepTrend(date: $0.date, durationHours: $0.value) }
    }

    static func heartTrends(days: Int = 7) -> [HeartTrend] {
        let rhr: [Double] = [59, 58, 57, 58, 56, 57, 56]
        let hrv: [Double] = [40, 42, 41, 43, 45, 44, 46]
        let dates = lastNDays(days)
        return dates.enumerated().map { i, date in
            HeartTrend(date: date,
                       restingHR: rhr[i % rhr.count],
                       hrv: hrv[i % hrv.count])
        }
    }

    static func activityTrends(days: Int = 7) -> [ActivityTrend] {
        let steps:  [Int]    = [6_900, 8_800, 5_400, 9_600, 7_100, 10_200, 8_241]
        let energy: [Double] = [410,   520,   360,   560,   430,   600,    480]
        let dates = lastNDays(days)
        return dates.enumerated().map { i, date in
            ActivityTrend(date: date,
                          steps: steps[i % steps.count],
                          activeEnergy: energy[i % energy.count])
        }
    }

    static func recoverySeries(days: Int = 7) -> [Int] {
        let base: [Int] = [71, 74, 68, 80, 73, 79, 78]
        return (0..<days).map { base[$0 % base.count] }
    }

    // Repeats / trims a value list to match the requested day count.
    private static func series(days: Int, values: [Double]) -> [(date: Date, value: Double)] {
        lastNDays(days).enumerated().map { i, date in
            (date, values[i % values.count])
        }
    }
}
