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

    // MARK: Health Status (baseline-driven estimate)
    //
    // A realistic 14-day baseline plus today's values. Today sits clearly below
    // baseline (resting heart rate up ~6 bpm, HRV down ~18%, ~46 min less sleep)
    // so the demo lands on the cautious "Unusual strain" label with high
    // confidence — exercising the full engine path (z-scores, label override,
    // illness scoring, and the "Why?" insights) used by the cards and previews.

    static var healthStatusInput: HealthStatusInput {
        var input = HealthStatusInput()
        input.window = .fourteenDay

        // Resting HR: baseline ≈ 56 bpm, today 62 (≈ +6, z ≈ +1.4).
        input.restingHeartRate = MetricSeries(
            today: 62,
            history: [50, 60, 52, 62, 54, 58, 51, 61, 56, 53, 59, 50, 60, 54])
        // HRV: baseline ≈ 45 ms, today 37 (≈ -18%, z ≈ -1.5).
        input.hrv = MetricSeries(
            today: 37,
            history: [48, 40, 52, 42, 50, 38, 46, 54, 44, 41, 49, 37, 51, 43])
        // Sleep: baseline ≈ 7.5 h, today 6.7 h (≈ -46 min, z ≈ -1.8).
        input.sleepDuration = MetricSeries(
            today: 6.7,
            history: [7.8, 6.9, 8.0, 7.1, 7.6, 6.8, 7.9, 7.0, 7.5, 8.1, 7.3, 7.7, 7.2, 7.6])
        // Bedtime in minutes after 22:00 (e.g. 50 = 10:50 PM). Today is on time.
        input.sleepStart = MetricSeries(
            today: 50,
            history: [52, 48, 55, 45, 50, 47, 53, 49, 51, 46, 54, 48, 52, 50])
        input.activeEnergy = MetricSeries(
            today: 460,
            history: [470, 510, 440, 520, 460, 500, 430, 540, 480, 490, 450, 530, 470, 460])
        input.exerciseMinutes = MetricSeries(
            today: 20,
            history: [24, 28, 20, 30, 22, 26, 18, 27, 24, 25, 21, 29, 23, 24])
        input.steps = MetricSeries(
            today: 8_241,
            history: [6_900, 8_800, 7_400, 9_600, 7_100, 8_200, 7_800, 8_500,
                      8_000, 7_600, 8_900, 7_300, 8_100, 7_950])
        // Future signals (respiratory rate / wrist temperature) intentionally
        // left empty until HealthKit reads are added.
        input.activeEnergyYesterday = 510
        return input
    }

    static var healthStatusResult: HealthStatusResult {
        HealthStatusEngine.evaluate(healthStatusInput)
    }

    // MARK: Trends (most recent day last)
    //
    // Mock-only series. The value arrays below are intentionally ~30 entries of
    // varied, mildly-trending data so the detail trend cards have enough history
    // to exercise the 7D / 14D / 30D ranges in the Simulator and SwiftUI previews.
    // On a physical device these are never used — the view models read HealthKit.

    static func sleepTrends(days: Int = 7) -> [SleepTrend] {
        let hours: [Double] = [7.2, 6.6, 7.8, 7.1, 6.4, 7.9, 7.3, 6.8, 8.1, 7.0,
                               6.9, 7.5, 6.3, 7.7, 7.2, 6.7, 7.4, 8.0, 6.5, 7.6,
                               7.1, 6.9, 7.8, 7.3, 6.6, 7.5, 7.0, 6.8, 7.6, 7.4]
        // Bedtime jitter (minutes around 11:10 PM) and wake jitter (around 7:05 AM)
        // so the consistency score lands in a realistic "Good" range in previews.
        let bedJitter:  [Int] = [-8, 12, -20, 5, 18, -14, 0, 22, -10, 8,
                                 -18, 15, 25, -6, 10, -22, 4, -12, 20, -4,
                                 14, -16, 6, -8, 18, -10, 0, 12, -20, 8]
        let wakeJitter: [Int] = [6, -10, 14, -4, -18, 8, 0, -12, 16, -6,
                                 12, -8, -20, 10, -4, 18, -10, 6, -14, 4,
                                 -8, 16, -6, 10, -18, 8, 0, -12, 14, -6]
        let cal = Calendar.current
        return series(days: days, values: hours).enumerated().map { i, item in
            let bed = cal.date(bySettingHour: 23, minute: 10, second: 0, of: item.date)
                .flatMap { cal.date(byAdding: .day, value: -1, to: $0) }
                .flatMap { cal.date(byAdding: .minute, value: bedJitter[i % bedJitter.count], to: $0) }
            let wake = cal.date(bySettingHour: 7, minute: 5, second: 0, of: item.date)
                .flatMap { cal.date(byAdding: .minute, value: wakeJitter[i % wakeJitter.count], to: $0) }
            // Score loosely tracks duration with some night-to-night spread.
            let score = min(100, max(35, Int(item.value * 11) + [4, -6, 8, -2, 6, -8, 2][i % 7]))
            return SleepTrend(date: item.date,
                              durationHours: item.value,
                              sleepStart: bed,
                              sleepEnd: wake,
                              score: score)
        }
    }

    // MARK: Daily Journal (manual tags + check-in)
    //
    // Sample entries so Simulator/previews show selected tags and a completed
    // check-in. Persistence is keyed off the absence of stored data, so these
    // only seed when nothing has been saved yet.

    static var journalEntries: [DailyHealthJournalEntry] {
        let cal = Calendar.current
        func day(_ n: Int) -> Date { cal.startOfDay(for: Date.daysAgo(n)) }
        return [
            DailyHealthJournalEntry(
                date: day(0),
                tags: [.stressfulDay],
                energy: 3, mood: 4, soreness: 2, stress: 3,
                sickSymptoms: false,
                notes: "Busy afternoon, felt okay overall."),
            DailyHealthJournalEntry(
                date: day(1),
                tags: [.caffeineLate, .hardWorkout],
                energy: 3, mood: 4, soreness: 3, stress: 2,
                sickSymptoms: false,
                notes: "Late espresso after dinner."),
            DailyHealthJournalEntry(
                date: day(2),
                tags: [.stressfulDay],
                energy: 2, mood: 3, soreness: 2, stress: 4,
                sickSymptoms: false, notes: nil),
            DailyHealthJournalEntry(
                date: day(3),
                tags: [.alcohol, .poorSleepEnvironment],
                energy: 2, mood: 3, soreness: 1, stress: 3,
                sickSymptoms: false, notes: "Warm room, noisy street."),
            DailyHealthJournalEntry(
                date: day(5),
                tags: [.travel],
                energy: 3, mood: 4, soreness: 2, stress: 2,
                sickSymptoms: false, notes: nil),
        ]
    }

    static func heartTrends(days: Int = 7) -> [HeartTrend] {
        let rhr: [Double] = [60, 59, 61, 58, 57, 59, 56, 58, 55, 57,
                             59, 56, 58, 57, 55, 56, 58, 54, 57, 56,
                             55, 57, 56, 58, 55, 56, 54, 57, 56, 55]
        let hrv: [Double] = [38, 41, 39, 43, 42, 40, 44, 41, 46, 43,
                             40, 45, 42, 44, 47, 43, 41, 48, 44, 45,
                             46, 43, 45, 42, 47, 44, 49, 45, 46, 47]
        let avg: [Double] = [72, 70, 74, 69, 71, 68, 73, 70, 69, 72,
                             71, 68, 70, 73, 69, 71, 70, 67, 72, 70,
                             69, 71, 70, 68, 72, 69, 67, 71, 70, 68]
        let walk: [Double] = [104, 101, 106, 99, 102, 98, 103, 100, 97, 102,
                              101, 98, 100, 104, 99, 101, 100, 96, 103, 100,
                              99, 101, 100, 97, 102, 99, 96, 101, 100, 98]
        let dates = lastNDays(days)
        return dates.enumerated().map { i, date in
            HeartTrend(date: date,
                       restingHR: rhr[i % rhr.count],
                       hrv: hrv[i % hrv.count],
                       averageHR: avg[i % avg.count],
                       walkingHR: walk[i % walk.count])
        }
    }

    static let overnightLowHeartRate: Double = 51

    static func activityTrends(days: Int = 7) -> [ActivityTrend] {
        let steps:  [Int]    = [6_900, 8_800, 5_400, 9_600, 7_100, 10_200, 8_241, 7_600, 4_900, 9_100,
                                8_300, 6_500, 11_200, 7_800, 5_900, 9_400, 8_000, 7_200, 10_500, 6_800,
                                8_600, 7_400, 9_900, 5_600, 8_900, 7_700, 10_100, 6_300, 9_200, 8_400]
        let energy: [Double] = [410, 520, 360, 560, 430, 600, 480, 450, 330, 540,
                                500, 390, 640, 470, 350, 560, 480, 440, 610, 400,
                                510, 430, 590, 340, 530, 460, 600, 380, 550, 500]
        let dates = lastNDays(days)
        return dates.enumerated().map { i, date in
            ActivityTrend(date: date,
                          steps: steps[i % steps.count],
                          activeEnergy: energy[i % energy.count])
        }
    }

    static func recoverySeries(days: Int = 7) -> [Int] {
        let base: [Int] = [71, 74, 68, 80, 73, 79, 78, 66, 82, 75,
                           70, 77, 64, 81, 76, 69, 78, 83, 67, 80,
                           74, 72, 79, 65, 77, 73, 84, 68, 81, 76]
        return (0..<days).map { base[$0 % base.count] }
    }

    // Repeats / trims a value list to match the requested day count.
    private static func series(days: Int, values: [Double]) -> [(date: Date, value: Double)] {
        lastNDays(days).enumerated().map { i, date in
            (date, values[i % values.count])
        }
    }
}
