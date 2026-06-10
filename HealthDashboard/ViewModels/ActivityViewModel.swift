import Foundation

@MainActor
final class ActivityViewModel: ObservableObject {

    @Published var todayMetrics: ActivityMetrics?
    @Published var trends: [ActivityTrend] = []
    @Published var weeklyAvgSteps: Double?
    @Published var weeklyAvgEnergy: Double?
    @Published var isLoading = false

    private let hk = HealthKitManager.shared

    func load() async {
        #if targetEnvironment(simulator)
        todayMetrics    = MockHealthData.activityMetrics
        trends          = MockHealthData.activityTrends()
        weeklyAvgSteps  = MockHealthData.activityTrends().map { Double($0.steps) }.reduce(0, +) / 7
        weeklyAvgEnergy = MockHealthData.activityTrends().map { $0.activeEnergy }.reduce(0, +) / 7
        #else
        isLoading = true
        defer { isLoading = false }

        async let today = hk.fetchActivityMetrics()
        async let trend = hk.fetchActivityTrends(days: 7)
        let (t, tr) = await (today, trend)
        todayMetrics = t
        trends = tr
        if !tr.isEmpty {
            weeklyAvgSteps  = tr.map { Double($0.steps)  }.reduce(0, +) / Double(tr.count)
            weeklyAvgEnergy = tr.map { $0.activeEnergy   }.reduce(0, +) / Double(tr.count)
        }
        #endif
    }
}
