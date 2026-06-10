import Foundation

@MainActor
final class SleepViewModel: ObservableObject {

    @Published var todayMetrics: SleepMetrics?
    @Published var trends: [SleepTrend] = []
    @Published var averageDurationHours: Double?
    @Published var isLoading = false

    private let hk = HealthKitManager.shared

    func load() async {
        #if targetEnvironment(simulator)
        todayMetrics = MockHealthData.sleepMetrics
        trends = MockHealthData.sleepTrends()
        averageDurationHours = MockHealthData.sleepAverageHours
        #else
        isLoading = true
        defer { isLoading = false }
        async let today  = hk.fetchSleepMetrics()
        async let trend  = hk.fetchSleepTrends(days: 7)
        let (t, tr) = await (today, trend)
        todayMetrics = t
        trends = tr
        if !tr.isEmpty {
            averageDurationHours = tr.map(\.durationHours).reduce(0, +) / Double(tr.count)
        }
        #endif
    }
}
