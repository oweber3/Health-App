import SwiftUI

struct DashboardView: View {
    @StateObject private var vm = DashboardViewModel()

    var body: some View {
        NavigationStack {
            Group {
                if vm.isLoading && vm.recoveryScore == nil {
                    ProgressView("Loading health data…")
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    content
                }
            }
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
        ScrollView {
            VStack(spacing: 16) {
                if let score = vm.recoveryScore {
                    RecoveryScoreCard(score: score)
                } else {
                    NoDataCard(message: "Recovery score unavailable")
                }

                // Quick metrics row
                MetricGrid {
                    sleepCard
                    heartCard
                    stepsCard
                    energyCard
                }

                // Insights
                if !vm.insights.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        SectionHeader(title: "Readiness Insights")
                        ForEach(vm.insights) { InsightRow(insight: $0) }
                    }
                }

                if let msg = vm.errorMessage {
                    Text(msg)
                        .font(.caption)
                        .foregroundStyle(.red)
                        .padding()
                }
            }
            .padding()
        }
    }

    // MARK: Quick metric cards

    private var sleepCard: some View {
        Group {
            if let s = vm.sleepMetrics {
                MetricCard(title: "Sleep", value: s.totalSleepDuration.hoursAndMinutes,
                           unit: "", symbol: "moon.fill", color: .indigo,
                           subtitle: s.score > 0 ? "Score \(s.score)" : nil)
            } else {
                MetricCard(title: "Sleep", value: "--", unit: "",
                           symbol: "moon.fill", color: .indigo)
            }
        }
    }

    private var heartCard: some View {
        Group {
            if let rhr = vm.heartMetrics?.restingHeartRate {
                MetricCard(title: "Resting HR", value: "\(Int(rhr))", unit: "bpm",
                           symbol: "heart.fill", color: .red)
            } else {
                MetricCard(title: "Resting HR", value: "--", unit: "bpm",
                           symbol: "heart.fill", color: .red)
            }
        }
    }

    private var stepsCard: some View {
        Group {
            if let act = vm.activityMetrics {
                MetricCard(title: "Steps", value: act.steps.formatted(), unit: "",
                           symbol: "figure.walk", color: .orange)
            } else {
                MetricCard(title: "Steps", value: "--", unit: "",
                           symbol: "figure.walk", color: .orange)
            }
        }
    }

    private var energyCard: some View {
        Group {
            if let act = vm.activityMetrics {
                MetricCard(title: "Active Cal", value: "\(Int(act.activeEnergyBurned))", unit: "kcal",
                           symbol: "flame.fill", color: .pink)
            } else {
                MetricCard(title: "Active Cal", value: "--", unit: "kcal",
                           symbol: "flame.fill", color: .pink)
            }
        }
    }
}

#Preview {
    DashboardView()
}
