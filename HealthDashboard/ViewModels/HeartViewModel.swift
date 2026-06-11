import Foundation

@MainActor
final class HeartViewModel: ObservableObject {

    @Published var todayMetrics: HeartMetrics?
    @Published var trends: [HeartTrend] = []
    @Published var rhrBaseline: Double?
    @Published var hrvBaseline: Double?
    @Published var isLoading = false

    private let hk = HealthKitManager.shared

    func load() async {
        #if targetEnvironment(simulator)
        todayMetrics = MockHealthData.heartMetrics
        trends       = MockHealthData.heartTrends(days: 30)
        rhrBaseline  = MockHealthData.restingHRBaseline
        hrvBaseline  = MockHealthData.hrvBaseline
        #else
        isLoading = true
        defer { isLoading = false }

        async let rhr    = hk.fetchRestingHeartRate()
        async let hrv    = hk.fetchHRV()
        async let avgHR  = hk.fetchAverageHeartRate()
        async let walkHR = hk.fetchWalkingHeartRateAverage()
        // 30 days of history powers the detail trend card's 7D / 14D / 30D ranges.
        async let trends = hk.fetchHeartTrends(days: 30)
        async let rhrB   = hk.fetchRestingHRBaseline()
        async let hrvB   = hk.fetchHRVBaseline()

        let (r, h, a, w, t, rb, hb) = await (rhr, hrv, avgHR, walkHR, trends, rhrB, hrvB)
        todayMetrics = HeartMetrics(date: .startOfToday,
                                     restingHeartRate: r,
                                     hrv: h,
                                     averageHeartRate: a,
                                     walkingHeartRateAverage: w)
        self.trends      = t
        rhrBaseline      = rb
        hrvBaseline      = hb
        #endif
    }
}
