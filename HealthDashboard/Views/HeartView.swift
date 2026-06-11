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
                        rhrTrendChart
                        hrvTrendChart
                    }
                }
                .padding()
            }
            .navigationTitle("Heart")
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

    private var rhrTrendChart: some View {
        VStack(alignment: .leading, spacing: 10) {
            ChartSectionHeader(
                title: "Resting HR — 7 Days",
                detail: .restingHeartRate(value: vm.todayMetrics?.restingHeartRate, baseline: vm.rhrBaseline, trends: vm.trends))
            if vm.trends.filter({ $0.restingHR != nil }).isEmpty {
                NoDataCard(message: "Not enough resting HR data")
            } else {
                InteractiveTrendChart(
                    trend: MetricTrend(
                        points: vm.trends.suffix(7).compactMap { t in
                            t.restingHR.map { .init(date: t.date, value: $0) }
                        },
                        unit: " bpm", style: .line, color: .red, baseline: vm.rhrBaseline,
                        valueKind: .integer, title: "Resting HR Trend", higherIsBetter: false),
                    height: 160)
                .padding(14)
                .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
        }
    }

    // MARK: HRV Trend Chart

    private var hrvTrendChart: some View {
        VStack(alignment: .leading, spacing: 10) {
            ChartSectionHeader(
                title: "HRV — 7 Days",
                detail: .hrv(value: vm.todayMetrics?.hrv, baseline: vm.hrvBaseline, trends: vm.trends))
            if vm.trends.filter({ $0.hrv != nil }).isEmpty {
                NoDataCard(message: "Not enough HRV data")
            } else {
                InteractiveTrendChart(
                    trend: MetricTrend(
                        points: vm.trends.suffix(7).compactMap { t in
                            t.hrv.map { .init(date: t.date, value: $0) }
                        },
                        unit: " ms", style: .area, color: .green, baseline: vm.hrvBaseline,
                        valueKind: .integer, title: "HRV Trend", higherIsBetter: true),
                    height: 160)
                .padding(14)
                .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
        }
    }
}

#Preview {
    HeartView()
}
