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
        trends          = MockHealthData.activityTrends(days: 30)
        weeklyAvgSteps  = MockHealthData.activityTrends().map { Double($0.steps) }.reduce(0, +) / 7
        weeklyAvgEnergy = MockHealthData.activityTrends().map { $0.activeEnergy }.reduce(0, +) / 7
        #else
        isLoading = true
        defer { isLoading = false }

        async let today = hk.fetchActivityMetrics()
        // 30 days of history powers the detail trend card's 7D / 14D / 30D ranges;
        // the displayed "7-day avg" still uses only the most recent 7 days.
        async let trend = hk.fetchActivityTrends(days: 30)
        let (t, tr) = await (today, trend)
        todayMetrics = t
        trends = tr
        let recent = tr.suffix(7)
        if !recent.isEmpty {
            weeklyAvgSteps  = recent.map { Double($0.steps)  }.reduce(0, +) / Double(recent.count)
            weeklyAvgEnergy = recent.map { $0.activeEnergy   }.reduce(0, +) / Double(recent.count)
        }
        #endif
    }
}
