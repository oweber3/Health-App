import SwiftUI
import Charts

struct HeartView: View {
    @StateObject private var vm = HeartViewModel()

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    if vm.isLoading && vm.todayMetrics == nil {
                        ProgressView().frame(maxWidth: .infinity, minHeight: 200)
                    } else {
                        todayMetricsGrid
                        if vm.todayMetrics?.restingHeartRate == nil {
                            HealthEmptyStateView.restingHR
                        }
                        if vm.todayMetrics?.hrv == nil {
                            HealthEmptyStateView.hrv
                        }
                        TappableChartCard(detail: .restingHeartRate(value: vm.todayMetrics?.restingHeartRate, baseline: vm.rhrBaseline, trends: vm.trends)) {
                            rhrTrendChart
                        }
                        TappableChartCard(detail: .hrv(value: vm.todayMetrics?.hrv, baseline: vm.hrvBaseline, trends: vm.trends)) {
                            hrvTrendChart
                        }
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

    // MARK: Today Metrics

    private var todayMetricsGrid: some View {
        MetricGrid {
            TappableChartCard(detail: .restingHeartRate(value: vm.todayMetrics?.restingHeartRate, baseline: vm.rhrBaseline, trends: vm.trends)) {
                rhrCard
            }
            TappableChartCard(detail: .hrv(value: vm.todayMetrics?.hrv, baseline: vm.hrvBaseline, trends: vm.trends)) {
                hrvCard
            }
            TappableChartCard(detail: .averageHeartRate(value: vm.todayMetrics?.averageHeartRate)) {
                avgHRCard
            }
            TappableChartCard(detail: .walkingHeartRate(value: vm.todayMetrics?.walkingHeartRateAverage)) {
                walkingHRCard
            }
        }
    }

    private var rhrCard: some View {
        Group {
            if let rhr = vm.todayMetrics?.restingHeartRate {
                let subtitle = vm.rhrBaseline.map { base in
                    let d = rhr - base
                    return d > 0 ? "+\(Int(d)) bpm vs avg" : "\(Int(d)) bpm vs avg"
                }
                MetricCard(title: "Resting HR", value: "\(Int(rhr))", unit: "bpm",
                           symbol: "heart.fill", color: .red, subtitle: subtitle)
            } else {
                MetricCard(title: "Resting HR", value: "--", unit: "bpm",
                           symbol: "heart.fill", color: .red)
            }
        }
    }

    private var hrvCard: some View {
        Group {
            if let hrv = vm.todayMetrics?.hrv {
                let subtitle = vm.hrvBaseline.map { base in
                    let d = hrv - base
                    return d >= 0 ? "+\(Int(d)) ms vs avg" : "\(Int(d)) ms vs avg"
                }
                MetricCard(title: "HRV", value: "\(Int(hrv))", unit: "ms",
                           symbol: "waveform.path.ecg", color: .green, subtitle: subtitle)
            } else {
                MetricCard(title: "HRV", value: "--", unit: "ms",
                           symbol: "waveform.path.ecg", color: .green)
            }
        }
    }

    private var avgHRCard: some View {
        Group {
            if let avg = vm.todayMetrics?.averageHeartRate {
                MetricCard(title: "Avg HR", value: "\(Int(avg))", unit: "bpm",
                           symbol: "waveform.path", color: .pink)
            } else {
                MetricCard(title: "Avg HR", value: "--", unit: "bpm",
                           symbol: "waveform.path", color: .pink)
            }
        }
    }

    private var walkingHRCard: some View {
        Group {
            if let w = vm.todayMetrics?.walkingHeartRateAverage {
                MetricCard(title: "Walking HR", value: "\(Int(w))", unit: "bpm",
                           symbol: "figure.walk.circle", color: .teal)
            } else {
                MetricCard(title: "Walking HR", value: "--", unit: "bpm",
                           symbol: "figure.walk.circle", color: .teal)
            }
        }
    }

    // MARK: RHR Trend Chart

    private var rhrPoints: [CompactTrendPoint] {
        vm.trends.suffix(7).compactMap { t in
            t.restingHR.map { CompactTrendPoint(date: t.date, value: $0) }
        }
    }

    private var rhrTrendChart: some View {
        CompactTrendCard(title: "Resting HR — 7 Days",
                         systemImage: "heart.fill", color: .red,
                         points: rhrPoints, format: .bpm, style: .line,
                         noDataMessage: "Not enough resting HR data")
    }

    // MARK: HRV Trend Chart

    private var hrvPoints: [CompactTrendPoint] {
        vm.trends.suffix(7).compactMap { t in
            t.hrv.map { CompactTrendPoint(date: t.date, value: $0) }
        }
    }

    private var hrvTrendChart: some View {
        CompactTrendCard(title: "HRV — 7 Days",
                         systemImage: "waveform.path.ecg", color: .green,
                         points: hrvPoints, format: .milliseconds, style: .area,
                         noDataMessage: "Not enough HRV data")
    }
}

#Preview {
    HeartView()
}
