import SwiftUI
import Charts

struct HeartView: View {
    @StateObject private var vm = HeartViewModel()
    @State private var range: TrendRange = .twoWeeks

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if vm.isLoading && vm.todayMetrics == nil {
                        LoadingCardView(message: "Reading heart data", height: 220)
                    } else {
                        todayMetricsGrid

                        if vm.todayMetrics?.restingHeartRate == nil {
                            HealthEmptyStateView.restingHR
                        }
                        if vm.todayMetrics?.hrv == nil {
                            HealthEmptyStateView.hrv
                        }

                        overnightRow

                        SectionHeaderView("Unusual heart signals")
                            .padding(.top, 4)
                        unusualSignalsCard

                        SectionHeaderView("Trends")
                            .padding(.top, 4)
                        RangeSelectorView(selection: $range)
                        hrvTrendChart
                        rhrTrendChart
                        avgHRTrendChart
                        walkingHRTrendChart
                    }
                }
                .padding()
                .padding(.bottom, Theme.tabBarClearance)
            }
            .scrollIndicators(.hidden)
            .navigationTitle("Heart")
            .toolbarBackground(.hidden, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { Task { await vm.load() } } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                    .disabled(vm.isLoading)
                }
            }
        }
        .task { await vm.load() }
    }

    // MARK: - Today metrics

    private var todayMetricsGrid: some View {
        MetricGrid {
            rhrCard
            hrvCard
            avgHRCard
            walkingHRCard
        }
    }

    /// Status text + color for a value vs its personal usual range.
    /// Above the range is good only when higher is better (HRV); below it is
    /// good only when lower is better (resting heart rate).
    private func rangeStatus(value: Double?, range: ClosedRange<Double>?,
                             lowerIsBetter: Bool) -> (String, Color)? {
        guard let value, let range else { return nil }
        if range.contains(value) { return ("Normal", Theme.neutral) }
        let isAbove = value > range.upperBound
        let good = isAbove ? !lowerIsBetter : lowerIsBetter
        return (isAbove ? "Higher than usual" : "Lower than usual",
                good ? Theme.recoveryGreen : Theme.warning)
    }

    private var rhrCard: some View {
        let status = rangeStatus(value: vm.todayMetrics?.restingHeartRate,
                                 range: vm.rhrUsualRange, lowerIsBetter: true)
        return NavigationLink {
            MetricDetailView(content: .restingHeartRate(value: vm.todayMetrics?.restingHeartRate,
                                                        baseline: vm.rhrBaseline, trends: vm.trends))
        } label: {
            MetricMiniCard(title: "Resting HR",
                           value: vm.todayMetrics?.restingHeartRate.map { "\(Int($0))" } ?? "--",
                           unit: "bpm", symbol: "heart.fill", color: Theme.heart,
                           status: status?.0, statusColor: status?.1,
                           baselineText: baselineRangeText(vm.rhrBaseline, vm.rhrUsualRange, unit: "bpm"),
                           trend: vm.trends.compactMap(\.restingHR),
                           trendBaseline: vm.rhrBaseline)
        }
        .buttonStyle(.plain)
    }

    private var hrvCard: some View {
        let status = rangeStatus(value: vm.todayMetrics?.hrv,
                                 range: vm.hrvUsualRange, lowerIsBetter: false)
        return NavigationLink {
            MetricDetailView(content: .hrv(value: vm.todayMetrics?.hrv,
                                           baseline: vm.hrvBaseline, trends: vm.trends))
        } label: {
            MetricMiniCard(title: "HRV (SDNN)",
                           value: vm.todayMetrics?.hrv.map { "\(Int($0))" } ?? "--",
                           unit: "ms", symbol: "waveform.path.ecg", color: Theme.hrv,
                           status: status?.0, statusColor: status?.1,
                           baselineText: baselineRangeText(vm.hrvBaseline, vm.hrvUsualRange, unit: "ms"),
                           trend: vm.trends.compactMap(\.hrv),
                           trendBaseline: vm.hrvBaseline)
        }
        .buttonStyle(.plain)
    }

    private var avgHRCard: some View {
        NavigationLink {
            MetricDetailView(content: .averageHeartRate(value: vm.todayMetrics?.averageHeartRate))
        } label: {
            MetricMiniCard(title: "Average HR",
                           value: vm.todayMetrics?.averageHeartRate.map { "\(Int($0))" } ?? "--",
                           unit: "bpm", symbol: "waveform.path", color: Theme.heart,
                           status: "Across today", statusColor: Theme.neutral,
                           baselineText: trendAverageText(vm.trends.compactMap(\.averageHR), unit: "bpm"),
                           trend: vm.trends.compactMap(\.averageHR))
        }
        .buttonStyle(.plain)
    }

    private var walkingHRCard: some View {
        NavigationLink {
            MetricDetailView(content: .walkingHeartRate(value: vm.todayMetrics?.walkingHeartRateAverage))
        } label: {
            MetricMiniCard(title: "Walking HR",
                           value: vm.todayMetrics?.walkingHeartRateAverage.map { "\(Int($0))" } ?? "--",
                           unit: "bpm", symbol: "figure.walk.circle", color: Theme.activity,
                           status: "While walking", statusColor: Theme.neutral,
                           baselineText: trendAverageText(vm.trends.compactMap(\.walkingHR), unit: "bpm"),
                           trend: vm.trends.compactMap(\.walkingHR))
        }
        .buttonStyle(.plain)
    }

    private func baselineRangeText(_ baseline: Double?,
                                   _ range: ClosedRange<Double>?,
                                   unit: String) -> String? {
        if let baseline, let range {
            return "Baseline \(Int(baseline)) · range \(Int(range.lowerBound))–\(Int(range.upperBound)) \(unit)"
        }
        if let baseline { return "Baseline \(Int(baseline)) \(unit)" }
        return nil
    }

    private func trendAverageText(_ values: [Double], unit: String) -> String? {
        let recent = values.suffix(7)
        guard !recent.isEmpty else { return nil }
        let avg = recent.reduce(0, +) / Double(recent.count)
        return "Usual \(Int(avg)) \(unit)"
    }

    // MARK: - Overnight heart rate

    private var overnightRow: some View {
        HStack(spacing: 12) {
            StatTileView(label: "Overnight low",
                         value: vm.overnightLowHR.map { "\(Int($0))" } ?? "--",
                         unit: vm.overnightLowHR != nil ? "bpm" : "",
                         subtitle: vm.overnightLowHR != nil
                            ? "Lowest heart rate while you slept"
                            : "Appears after a night with Apple Watch")
            StatTileView(label: "vs baseline",
                         value: rhrDeltaText,
                         subtitle: "Resting HR compared with your usual",
                         valueColor: rhrDeltaColor)
        }
    }

    private var rhrDeltaText: String {
        guard let rhr = vm.todayMetrics?.restingHeartRate, let base = vm.rhrBaseline else { return "--" }
        let d = Int((rhr - base).rounded())
        if d == 0 { return "±0 bpm" }
        return d > 0 ? "+\(d) bpm" : "\(d) bpm"
    }

    private var rhrDeltaColor: Color? {
        guard let rhr = vm.todayMetrics?.restingHeartRate, let base = vm.rhrBaseline else { return nil }
        let d = rhr - base
        if d <= -2 { return Theme.recoveryGreen }
        if d >= 5  { return Theme.warning }
        return nil
    }

    // MARK: - Unusual signals

    private var unusualSignalsCard: some View {
        Group {
            switch vm.signalState {
            case .normal:
                CalloutCard(
                    title: "All within your usual range",
                    message: "Resting heart rate and HRV are inside your personal baseline range. This compares your data only with your own history and is not a medical diagnosis.",
                    symbol: "checkmark.circle",
                    color: Theme.recoveryBlue)
            case .outside(let names):
                CalloutCard(
                    title: "Outside your usual baseline",
                    message: "\(names.joined(separator: " and ")) \(names.count == 1 ? "is" : "are") outside your usual range today. That only means today differs from your recent normal — it is not a medical diagnosis. If you feel unwell, consider resting.",
                    symbol: "waveform.path.ecg",
                    color: Theme.warning)
            case .unknown:
                CalloutCard(
                    title: "Not enough data to compare",
                    message: "A few more days of heart data are needed before today can be compared with your usual range.",
                    symbol: "hourglass",
                    color: Theme.neutral)
            }
        }
    }

    // MARK: - Trend charts

    private var rangedTrends: [HeartTrend] {
        Array(vm.trends.suffix(range.days))
    }

    private var hrvTrendChart: some View {
        SelectableTrendCard(
            title: "HRV (SDNN)",
            unit: "ms",
            points: rangedTrends.compactMap { t in
                t.hrv.map { DailyChartPoint(date: t.date, value: $0) }
            },
            style: .line,
            color: Theme.hrv,
            format: .milliseconds,
            baseline: vm.hrvBaseline,
            normalRange: vm.hrvUsualRange,
            emptyMessage: "No HRV in this range. HRV is usually recorded by Apple Watch during sleep.")
    }

    private var rhrTrendChart: some View {
        SelectableTrendCard(
            title: "Resting heart rate",
            unit: "bpm",
            points: rangedTrends.compactMap { t in
                t.restingHR.map { DailyChartPoint(date: t.date, value: $0) }
            },
            style: .line,
            color: Theme.heart,
            format: .bpm,
            baseline: vm.rhrBaseline,
            normalRange: vm.rhrUsualRange,
            emptyMessage: "No resting heart rate in this range. It needs heart data from Apple Watch or another source.")
    }

    private var avgHRTrendChart: some View {
        SelectableTrendCard(
            title: "Average heart rate",
            unit: "bpm",
            points: rangedTrends.compactMap { t in
                t.averageHR.map { DailyChartPoint(date: t.date, value: $0) }
            },
            style: .line,
            color: Color(hex: 0xFF8FA3),
            format: .bpm,
            emptyMessage: "No daily heart rate data in this range.")
    }

    private var walkingHRTrendChart: some View {
        SelectableTrendCard(
            title: "Walking heart rate",
            unit: "bpm",
            points: rangedTrends.compactMap { t in
                t.walkingHR.map { DailyChartPoint(date: t.date, value: $0) }
            },
            style: .line,
            color: Theme.activity,
            format: .bpm,
            emptyMessage: "No walking heart rate in this range. It is measured automatically during walks with Apple Watch.")
    }
}

#Preview {
    HeartView()
        .preferredColorScheme(.dark)
}
