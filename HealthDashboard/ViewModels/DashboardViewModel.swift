import Foundation
import SwiftUI

@MainActor
final class DashboardViewModel: ObservableObject {

    @Published var recoveryScore: RecoveryScore?
    @Published var healthStatus:  HealthStatusResult?
    @Published var sleepMetrics:  SleepMetrics?
    @Published var heartMetrics:  HeartMetrics?
    @Published var activityMetrics: ActivityMetrics?
    @Published var insights: [HealthInsight] = []
    @Published var isLoading = false
    @Published var permissionsGranted = false
    @Published var errorMessage: String?

    // Baselines + recent history powering the glance cards' baselines,
    // sparklines, and the status engine's personal-baseline comparison.
    @Published var lastUpdated: Date?
    @Published var rhrBaseline: Double?
    @Published var hrvBaseline: Double?
    @Published var sleepAvgHours: Double?
    @Published var sleepTrends: [SleepTrend] = []
    @Published var heartTrends: [HeartTrend] = []
    @Published var activityTrends: [ActivityTrend] = []

    /// History windows: 14 days feeds the baseline engine; the glance cards
    /// show the most recent 7 as sparklines.
    private let historyDays = 14

    private let hk = HealthKitManager.shared

    /// Qualitative activity load used by the dashboard ("Light" / "Moderate" / "High").
    var activityLoadLabel: String {
        guard let kcal = activityMetrics?.activeEnergyBurned else { return "--" }
        switch kcal {
        case ..<300:    return "Light"
        case 300..<650: return "Moderate"
        default:        return "High"
        }
    }

    func requestPermissionsAndLoad() async {
        #if targetEnvironment(simulator)
        loadMockData()
        return
        #else
        isLoading = true
        defer { isLoading = false }
        do {
            try await hk.requestAuthorization()
            permissionsGranted = true
            await loadAll()
        } catch {
            errorMessage = "HealthKit permission request failed: \(error.localizedDescription)"
        }
        #endif
    }

    /// Populates the dashboard with presentation-only sample data
    /// (Simulator / SwiftUI previews — HealthKit is unavailable there).
    func loadMockData() {
        recoveryScore   = MockHealthData.recoveryScore
        healthStatus    = MockHealthData.healthStatusResult
        sleepMetrics    = MockHealthData.sleepMetrics
        heartMetrics    = MockHealthData.heartMetrics
        activityMetrics = MockHealthData.activityMetrics
        insights        = MockHealthData.insights
        rhrBaseline     = MockHealthData.restingHRBaseline
        hrvBaseline     = MockHealthData.hrvBaseline
        sleepAvgHours   = MockHealthData.sleepAverageHours
        sleepTrends     = MockHealthData.sleepTrends(days: historyDays)
        heartTrends     = MockHealthData.heartTrends(days: historyDays)
        activityTrends  = MockHealthData.activityTrends(days: historyDays)
        lastUpdated     = Date()
        isLoading       = false
    }

    func loadAll() async {
        #if targetEnvironment(simulator)
        loadMockData()
        return
        #else
        isLoading = true
        defer { isLoading = false }

        // Fetch all core metrics concurrently
        async let sleep      = hk.fetchSleepMetrics()
        async let rhr        = hk.fetchRestingHeartRate()
        async let hrv        = hk.fetchHRV()
        async let avgHR      = hk.fetchAverageHeartRate()
        async let walkHR     = hk.fetchWalkingHeartRateAverage()
        async let activity   = hk.fetchActivityMetrics()
        async let rhrBaselineFetch = hk.fetchRestingHRBaseline()
        async let hrvBaselineFetch = hk.fetchHRVBaseline()
        async let sleepAvg   = hk.fetchSleepAverage()
        async let kcalYesterday = hk.fetchActivityMetrics(for: .startOfYesterday)
        async let sleepHistory = hk.fetchSleepTrends(days: historyDays)
        async let heartHistory = hk.fetchHeartTrends(days: historyDays)
        async let activityHistory = hk.fetchActivityTrends(days: historyDays)

        let (s, r, h, a, wh, act, rhrB, hrvB, sleepAv, yAct) = await (
            sleep, rhr, hrv, avgHR, walkHR, activity,
            rhrBaselineFetch, hrvBaselineFetch, sleepAvg, kcalYesterday
        )
        let (sleepT, heartT, activityT) = await (sleepHistory, heartHistory, activityHistory)

        sleepMetrics   = s
        heartMetrics   = HeartMetrics(date: .startOfToday,
                                       restingHeartRate: r,
                                       hrv: h,
                                       averageHeartRate: a,
                                       walkingHeartRateAverage: wh)
        activityMetrics = act
        rhrBaseline    = rhrB
        hrvBaseline    = hrvB
        sleepAvgHours  = sleepAv
        sleepTrends    = sleepT
        heartTrends    = heartT
        activityTrends = activityT

        // Sleep consistency deviation
        let sleepDev: Double? = {
            guard let dur = s?.totalSleepDuration, let avg = sleepAv else { return nil }
            return abs(dur / 3600 - avg)
        }()

        let input = RecoveryScoreInput(
            sleepDurationHours:              s.map { $0.totalSleepDuration / 3600 },
            sleepConsistencyDeviationHours:  sleepDev,
            restingHeartRate:                r,
            restingHRBaseline:               rhrB,
            hrv:                             h,
            hrvBaseline:                     hrvB,
            activeEnergyYesterday:           yAct.activeEnergyBurned > 0 ? yAct.activeEnergyBurned : nil,
            stepsToday:                      act.steps > 0 ? act.steps : nil
        )
        recoveryScore = LegacyRecoveryScoreCalculator.calculate(input: input)

        // Health Status estimate, now fed with real trailing history so the
        // engine can build personal baselines and report honest confidence.
        // Respiratory rate / wrist temperature stay empty until wired in.
        var statusInput = HealthStatusInput()
        statusInput.window = .fourteenDay
        statusInput.restingHeartRate = MetricSeries(
            today: r,
            history: alignedHistory(heartT, date: \.date, value: \.restingHR))
        statusInput.hrv = MetricSeries(
            today: h,
            history: alignedHistory(heartT, date: \.date, value: \.hrv))
        statusInput.sleepDuration = MetricSeries(
            today: s.map { $0.totalSleepDuration / 3600 },
            history: alignedHistory(sleepT, date: \.date, value: { $0.durationHours }))
        statusInput.activeEnergy = MetricSeries(
            today: act.activeEnergyBurned > 0 ? act.activeEnergyBurned : nil,
            history: alignedHistory(activityT, date: \.date,
                                    value: { $0.activeEnergy > 0 ? $0.activeEnergy : nil }))
        statusInput.exerciseMinutes  = MetricSeries(today: Double(act.exerciseMinutes))
        statusInput.steps = MetricSeries(
            today: act.steps > 0 ? Double(act.steps) : nil,
            history: alignedHistory(activityT, date: \.date,
                                    value: { $0.steps > 0 ? Double($0.steps) : nil }))
        statusInput.activeEnergyYesterday = yAct.activeEnergyBurned > 0 ? yAct.activeEnergyBurned : nil
        healthStatus = HealthStatusEngine.evaluate(statusInput)

        insights = InsightGenerator.generate(
            sleep: s, heart: heartMetrics, activity: act,
            rhrBaseline: rhrB, hrvBaseline: hrvB, sleepAvgHours: sleepAv
        )
        lastUpdated = Date()
        #endif
    }

    /// Maps sparse per-day trend entries onto a fixed oldest-to-newest day grid
    /// (yesterday backwards, excluding today), with `nil` for missing days —
    /// the shape `MetricSeries.history` expects.
    private func alignedHistory<T>(_ items: [T],
                                   date: (T) -> Date,
                                   value: (T) -> Double?) -> [Double?] {
        let cal = Calendar.current
        var byDay: [Date: Double] = [:]
        for item in items {
            if let v = value(item) {
                byDay[cal.startOfDay(for: date(item))] = v
            }
        }
        return (1...historyDays).reversed().map { byDay[cal.startOfDay(for: Date.daysAgo($0))] }
    }
}

// MARK: - Insight Generator

enum InsightGenerator {

    static func generate(sleep: SleepMetrics?,
                         heart: HeartMetrics?,
                         activity: ActivityMetrics?,
                         rhrBaseline: Double?,
                         hrvBaseline: Double?,
                         sleepAvgHours: Double?) -> [HealthInsight] {
        var insights: [HealthInsight] = []

        // Sleep insights
        if let s = sleep {
            let hours = s.totalSleepDuration / 3600
            if let avg = sleepAvgHours, hours < avg - 0.75 {
                insights.append(.init(category: .sleep,
                                       message: "Sleep was shorter than your 7-day average (\(String(format: "%.1f", avg))h).",
                                       severity: .warning))
            } else if hours >= 7.5 {
                insights.append(.init(category: .sleep,
                                       message: "Good sleep duration last night.",
                                       severity: .positive))
            }
            if hours < 6 {
                insights.append(.init(category: .sleep,
                                       message: "Less than 6 hours of sleep. Consider an early bedtime tonight.",
                                       severity: .warning))
            }
        } else {
            insights.append(.init(category: .sleep,
                                   message: "No sleep data found for last night.",
                                   severity: .info))
        }

        // Heart insights
        if let rhr = heart?.restingHeartRate, let base = rhrBaseline {
            let delta = rhr - base
            if delta >= 7 {
                insights.append(.init(category: .heart,
                                       message: "Resting heart rate is elevated by \(Int(delta)) bpm compared to your 7-day average.",
                                       severity: .warning))
            } else if delta <= -3 {
                insights.append(.init(category: .heart,
                                       message: "Resting heart rate is lower than usual — a good sign.",
                                       severity: .positive))
            }
        }

        if let hrv = heart?.hrv, let base = hrvBaseline, base > 0 {
            let ratio = hrv / base
            if ratio < 0.75 {
                insights.append(.init(category: .heart,
                                       message: "HRV is noticeably lower than your recent baseline.",
                                       severity: .warning))
            } else if ratio >= 1.1 {
                insights.append(.init(category: .heart,
                                       message: "HRV is above your baseline — recovery looks strong.",
                                       severity: .positive))
            }
        }

        // Activity insights
        if let act = activity {
            if act.steps < 3000 {
                insights.append(.init(category: .activity,
                                       message: "Low step count so far today. A short walk can help.",
                                       severity: .info))
            }
            if act.activeEnergyBurned > 700 {
                insights.append(.init(category: .activity,
                                       message: "High activity load today. Prioritize recovery tonight.",
                                       severity: .info))
            }
        }

        return insights
    }
}
