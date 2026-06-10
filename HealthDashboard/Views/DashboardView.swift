import SwiftUI

struct DashboardView: View {
    @StateObject private var vm = DashboardViewModel()

    var body: some View {
        NavigationStack {
            ScrollView {
                if vm.isLoading && vm.recoveryScore == nil {
                    ProgressView()
                        .frame(maxWidth: .infinity, minHeight: 320)
                } else {
                    content
                }
            }
            .background(Color(.systemBackground))
            .navigationTitle("Dashboard")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        Task { await vm.loadAll() }
                    } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                    .disabled(vm.isLoading)
                }
            }
        }
        .task { await vm.requestPermissionsAndLoad() }
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("Today")
                .font(.subheadline)
                .foregroundStyle(.secondary)

            if let status = vm.healthStatus {
                RecoveryStatusCard(result: status)
                TodayStatusCard(result: status)
                WhyFactorsCard(insights: status.insights)
            } else if let score = vm.recoveryScore {
                RecoveryScoreCard(score: score)
            } else {
                NoDataCard(message: "Recovery score unavailable")
            }

            MetricGrid {
                sleepCard
                sleepScoreCard
                restingHRCard
                hrvCard
                stepsCard
                activeEnergyCard
                exerciseCard
                activityLoadCard
            }

            if !vm.insights.isEmpty {
                InsightsCard(insights: vm.insights)
            }

            if let msg = vm.errorMessage {
                Text(msg)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 24)
    }

    // MARK: - Metric cards

    private var sleepCard: some View {
        MetricCard(title: "Sleep",
                   value: vm.sleepMetrics?.totalSleepDuration.hoursAndMinutes ?? "--",
                   symbol: "bed.double.fill", color: .indigo)
    }

    private var sleepScoreCard: some View {
        MetricCard(title: "Sleep Score",
                   value: vm.sleepMetrics.map { "\($0.score)" } ?? "--",
                   symbol: "moon.stars.fill", color: .indigo)
    }

    private var restingHRCard: some View {
        MetricCard(title: "Resting Heart Rate",
                   value: vm.heartMetrics?.restingHeartRate.map { "\(Int($0))" } ?? "--",
                   unit: "bpm", symbol: "heart.fill", color: .pink)
    }

    private var hrvCard: some View {
        MetricCard(title: "HRV",
                   value: vm.heartMetrics?.hrv.map { "\(Int($0))" } ?? "--",
                   unit: "ms", symbol: "waveform.path.ecg", color: .green)
    }

    private var stepsCard: some View {
        MetricCard(title: "Steps",
                   value: vm.activityMetrics?.steps.formatted() ?? "--",
                   symbol: "figure.walk", color: .blue)
    }

    private var activeEnergyCard: some View {
        MetricCard(title: "Active Energy",
                   value: vm.activityMetrics.map { "\(Int($0.activeEnergyBurned))" } ?? "--",
                   unit: "kcal", symbol: "flame.fill", color: .orange)
    }

    private var exerciseCard: some View {
        MetricCard(title: "Exercise Minutes",
                   value: vm.activityMetrics.map { "\($0.exerciseMinutes)" } ?? "--",
                   unit: "min", symbol: "figure.run", color: .green)
    }

    private var activityLoadCard: some View {
        MetricCard(title: "Activity Load",
                   value: vm.activityLoadLabel,
                   symbol: "gauge.medium", color: .teal)
    }
}

#Preview {
    DashboardView()
        .preferredColorScheme(.dark)
}
