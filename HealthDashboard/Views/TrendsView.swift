import SwiftUI
import Charts

struct TrendsView: View {
    @StateObject private var vm = TrendsViewModel()

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    Picker("Range", selection: $vm.selectedRange) {
                        ForEach(TrendsViewModel.Range.allCases, id: \.self) {
                            Text($0.rawValue).tag($0)
                        }
                    }
                    .pickerStyle(.segmented)

                    if vm.isLoading {
                        ProgressView().frame(maxWidth: .infinity, minHeight: 200)
                    } else {
                        TappableChartCard(detail: .recoveryTrend(
                            labels: vm.recoverySeries.map { $0.date.weekdayAbbreviation },
                            scores: vm.recoverySeries.map { $0.score })) {
                            recoveryChart
                        }
                        TappableChartCard(detail: .sleepTrend(vm.sleepTrends)) {
                            sleepChart
                        }
                        TappableChartCard(detail: .rhrTrend(vm.heartTrends)) {
                            rhrChart
                        }
                        TappableChartCard(detail: .hrvTrend(vm.heartTrends)) {
                            hrvChart
                        }
                        TappableChartCard(detail: .stepsTrend(vm.activityTrends)) {
                            stepsChart
                        }
                        TappableChartCard(detail: .energyTrend(vm.activityTrends)) {
                            energyChart
                        }
                    }
                }
                .padding()
            }
            .navigationTitle("Trends")
        }
        .task { await vm.load() }
        .onChange(of: vm.selectedRange) { _, _ in
            Task { await vm.load() }
        }
    }

    // MARK: Charts

    private var recoveryChart: some View {
        TrendChart(title: "Recovery", color: .blue) {
            if vm.recoverySeries.isEmpty {
                NoDataCard(message: "No recovery data")
            } else {
                Chart(vm.recoverySeries) { point in
                    AreaMark(
                        x: .value("Day",   point.date.weekdayAbbreviation),
                        y: .value("Score", point.score)
                    )
                    .foregroundStyle(.blue.opacity(0.15))
                    LineMark(
                        x: .value("Day",   point.date.weekdayAbbreviation),
                        y: .value("Score", point.score)
                    )
                    .foregroundStyle(.blue)
                    .interpolationMethod(.catmullRom)
                    PointMark(
                        x: .value("Day",   point.date.weekdayAbbreviation),
                        y: .value("Score", point.score)
                    )
                    .foregroundStyle(.blue)
                }
                .chartYScale(domain: 0...100)
                .frame(height: 160)
            }
        }
    }

    private var sleepChart: some View {
        TrendChart(title: "Sleep Duration (hrs)", color: .indigo) {
            if vm.sleepTrends.isEmpty {
                NoDataCard(message: "No sleep data")
            } else {
                Chart(vm.sleepTrends, id: \.date) { point in
                    BarMark(
                        x: .value("Day",   point.date.weekdayAbbreviation),
                        y: .value("Hours", point.durationHours)
                    )
                    .foregroundStyle(.indigo.gradient)
                    .cornerRadius(4)
                }
                .frame(height: 160)
            }
        }
    }

    private var rhrChart: some View {
        TrendChart(title: "Resting Heart Rate (bpm)", color: .red) {
            let data = vm.heartTrends.filter { $0.restingHR != nil }
            if data.isEmpty {
                NoDataCard(message: "No resting HR data")
            } else {
                Chart(data, id: \.date) { point in
                    LineMark(
                        x: .value("Day", point.date.weekdayAbbreviation),
                        y: .value("BPM", point.restingHR!)
                    )
                    .foregroundStyle(.red)
                    .interpolationMethod(.catmullRom)
                    PointMark(
                        x: .value("Day", point.date.weekdayAbbreviation),
                        y: .value("BPM", point.restingHR!)
                    )
                    .foregroundStyle(.red)
                }
                .frame(height: 160)
            }
        }
    }

    private var hrvChart: some View {
        TrendChart(title: "HRV (ms)", color: .green) {
            let data = vm.heartTrends.filter { $0.hrv != nil }
            if data.isEmpty {
                NoDataCard(message: "No HRV data")
            } else {
                Chart(data, id: \.date) { point in
                    AreaMark(
                        x: .value("Day", point.date.weekdayAbbreviation),
                        y: .value("ms",  point.hrv!)
                    )
                    .foregroundStyle(.green.opacity(0.15))
                    .interpolationMethod(.catmullRom)
                    LineMark(
                        x: .value("Day", point.date.weekdayAbbreviation),
                        y: .value("ms",  point.hrv!)
                    )
                    .foregroundStyle(.green)
                    .interpolationMethod(.catmullRom)
                }
                .frame(height: 160)
            }
        }
    }

    private var stepsChart: some View {
        TrendChart(title: "Steps", color: .orange) {
            if vm.activityTrends.isEmpty {
                NoDataCard(message: "No step data")
            } else {
                Chart(vm.activityTrends, id: \.date) { point in
                    BarMark(
                        x: .value("Day",   point.date.weekdayAbbreviation),
                        y: .value("Steps", point.steps)
                    )
                    .foregroundStyle(.orange.gradient)
                    .cornerRadius(4)
                }
                .frame(height: 160)
            }
        }
    }

    private var energyChart: some View {
        TrendChart(title: "Active Calories (kcal)", color: .pink) {
            if vm.activityTrends.isEmpty {
                NoDataCard(message: "No energy data")
            } else {
                Chart(vm.activityTrends, id: \.date) { point in
                    BarMark(
                        x: .value("Day",  point.date.weekdayAbbreviation),
                        y: .value("kcal", point.activeEnergy)
                    )
                    .foregroundStyle(.pink.gradient)
                    .cornerRadius(4)
                }
                .frame(height: 160)
            }
        }
    }
}

// MARK: - TrendChart wrapper

private struct TrendChart<Content: View>: View {
    let title: String
    let color: Color
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Circle().fill(color).frame(width: 8, height: 8)
                Text(title).font(.subheadline.weight(.semibold))
            }
            content
                .padding(14)
                .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
    }
}

#Preview {
    TrendsView()
}
