import Foundation

@MainActor
final class SleepViewModel: ObservableObject {

    @Published var todayMetrics: SleepMetrics?
    @Published var trends: [SleepTrend] = []
    @Published var averageDurationHours: Double?
    @Published var sleepDebtSummary: SleepDebtSummary?
    @Published var consistencySummary: SleepConsistencySummary?
    @Published var isLoading = false

    private let hk = HealthKitManager.shared

    func load() async {
        #if targetEnvironment(simulator)
        todayMetrics = MockHealthData.sleepMetrics
        trends = MockHealthData.sleepTrends(days: 30)
        averageDurationHours = MockHealthData.sleepAverageHours
        updateAnalysis()
        #else
        isLoading = true
        defer { isLoading = false }
        async let today  = hk.fetchSleepMetrics()
        // Fetch 30 days so the detail trend card can offer 7D / 14D / 30D ranges;
        // the displayed "7-day avg" still uses only the most recent 7 days.
        async let trend  = hk.fetchSleepTrends(days: 30)
        let (t, tr) = await (today, trend)
        todayMetrics = t
        trends = tr
        let recent = tr.suffix(7)
        if !recent.isEmpty {
            averageDurationHours = recent.map(\.durationHours).reduce(0, +) / Double(recent.count)
        }
        updateAnalysis()
        #endif
    }

    /// Derive sleep-debt and consistency summaries from the loaded trends.
    private func updateAnalysis() {
        sleepDebtSummary = SleepAnalysisService.makeSleepDebtSummary(trends: trends)
        consistencySummary = SleepAnalysisService.makeConsistencySummary(trends: trends)
    }
}
