import Foundation

@MainActor
final class TrendsViewModel: ObservableObject {

    enum Range: String, CaseIterable {
        case week  = "7 Days"
        case month = "30 Days"

        var days: Int { self == .week ? 7 : 30 }
    }

    @Published var selectedRange: Range = .week
    @Published var sleepTrends:    [SleepTrend]    = []
    @Published var heartTrends:    [HeartTrend]    = []
    @Published var activityTrends: [ActivityTrend] = []
    @Published var recoverySeries: [RecoveryDataPoint] = []
    @Published var isLoading = false

    private let hk   = HealthKitManager.shared

    struct RecoveryDataPoint: Identifiable {
        let id    = UUID()
        let date:  Date
        let score: Int
    }

    func load() async {
        let days = selectedRange.days
        #if targetEnvironment(simulator)
        sleepTrends    = MockHealthData.sleepTrends(days: days)
        heartTrends    = MockHealthData.heartTrends(days: days)
        activityTrends = MockHealthData.activityTrends(days: days)
        recoverySeries = zip(lastNDays(days), MockHealthData.recoverySeries(days: days))
            .map { RecoveryDataPoint(date: $0.0, score: $0.1) }
        #else
        isLoading = true
        defer { isLoading = false }
        async let sleep    = hk.fetchSleepTrends(days: days)
        async let heart    = hk.fetchHeartTrends(days: days)
        async let activity = hk.fetchActivityTrends(days: days)
        let (s, h, a) = await (sleep, heart, activity)
        sleepTrends    = s
        heartTrends    = h
        activityTrends = a
        recoverySeries = await buildRecoverySeries(days: days)
        #endif
    }

    private func buildRecoverySeries(days: Int) async -> [RecoveryDataPoint] {
        var points: [RecoveryDataPoint] = []
        for i in 0..<days {
            let day = Date.daysAgo(i)
            async let rhr  = hk.fetchRestingHeartRate(for: day)
            async let hrv  = hk.fetchHRV(for: day)
            async let sleep = hk.fetchSleepMetrics(for: day)
            let (r, h, s) = await (rhr, hrv, sleep)
            let input = RecoveryScoreInput(
                sleepDurationHours:             s.map { $0.totalSleepDuration / 3600 },
                sleepConsistencyDeviationHours: nil,
                restingHeartRate:               r,
                restingHRBaseline:              nil,
                hrv:                            h,
                hrvBaseline:                    nil,
                activeEnergyYesterday:          nil,
                stepsToday:                     nil
            )
            let score = LegacyRecoveryScoreCalculator.calculate(input: input)
            points.append(RecoveryDataPoint(date: day, score: score.value))
        }
        return points.sorted { $0.date < $1.date }
    }
}
