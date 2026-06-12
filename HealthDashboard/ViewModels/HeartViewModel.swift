import Foundation

@MainActor
final class HeartViewModel: ObservableObject {

    @Published var todayMetrics: HeartMetrics?
    @Published var trends: [HeartTrend] = []
    @Published var rhrBaseline: Double?
    @Published var hrvBaseline: Double?
    @Published var overnightLowHR: Double?
    @Published var isLoading = false

    private let hk = HealthKitManager.shared

    func load() async {
        #if targetEnvironment(simulator)
        todayMetrics   = MockHealthData.heartMetrics
        trends         = MockHealthData.heartTrends(days: 90)
        rhrBaseline    = MockHealthData.restingHRBaseline
        hrvBaseline    = MockHealthData.hrvBaseline
        overnightLowHR = MockHealthData.overnightLowHeartRate
        #else
        isLoading = true
        defer { isLoading = false }

        async let rhr    = hk.fetchRestingHeartRate()
        async let hrv    = hk.fetchHRV()
        async let avgHR  = hk.fetchAverageHeartRate()
        async let walkHR = hk.fetchWalkingHeartRateAverage()
        // 90 days of history powers the 7D / 14D / 30D / 90D chart ranges.
        async let trends = hk.fetchHeartTrends(days: 90)
        async let rhrB   = hk.fetchRestingHRBaseline()
        async let hrvB   = hk.fetchHRVBaseline()
        async let nightLow = hk.fetchOvernightLowHeartRate()

        let (r, h, a, w, t, rb, hb, low) = await (rhr, hrv, avgHR, walkHR, trends, rhrB, hrvB, nightLow)
        todayMetrics = HeartMetrics(date: .startOfToday,
                                     restingHeartRate: r,
                                     hrv: h,
                                     averageHeartRate: a,
                                     walkingHeartRateAverage: w)
        self.trends      = t
        rhrBaseline      = rb
        hrvBaseline      = hb
        overnightLowHR   = low
        #endif
    }

    // MARK: - Usual ranges (personal mean ± 1 SD over the last 30 days)

    /// Mean ± 1 standard deviation of the most recent 30 valid values, used
    /// as the "usual range" band on charts. Returns nil with little history.
    private func usualRange(_ values: [Double]) -> ClosedRange<Double>? {
        let recent = Array(values.suffix(30))
        guard recent.count >= 5 else { return nil }
        let mean = recent.reduce(0, +) / Double(recent.count)
        let variance = recent.reduce(0) { $0 + ($1 - mean) * ($1 - mean) } / Double(recent.count)
        let sd = variance.squareRoot()
        guard sd > 0 else { return nil }
        return (mean - sd)...(mean + sd)
    }

    var rhrUsualRange: ClosedRange<Double>? {
        usualRange(trends.compactMap(\.restingHR))
    }

    var hrvUsualRange: ClosedRange<Double>? {
        usualRange(trends.compactMap(\.hrv))
    }

    // MARK: - Unusual-signal summary (baseline comparison, never a diagnosis)

    enum HeartSignalState {
        case normal          // both inside the usual range
        case outside([String])  // names of metrics outside the usual range
        case unknown         // not enough data to compare
    }

    var signalState: HeartSignalState {
        var outside: [String] = []
        var comparisons = 0

        if let rhr = todayMetrics?.restingHeartRate, let range = rhrUsualRange {
            comparisons += 1
            if !range.contains(rhr) { outside.append("Resting heart rate") }
        }
        if let hrv = todayMetrics?.hrv, let range = hrvUsualRange {
            comparisons += 1
            if !range.contains(hrv) { outside.append("HRV") }
        }

        if comparisons == 0 { return .unknown }
        return outside.isEmpty ? .normal : .outside(outside)
    }
}
