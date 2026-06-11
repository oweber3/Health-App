import SwiftUI

struct DashboardView: View {
    @StateObject private var vm = DashboardViewModel()
    @EnvironmentObject private var journal: HealthJournalStore
    @AppStorage(AppSettingsKey.cardDensity) private var densityRaw = CardDensity.normal.rawValue

    private var density: CardDensity { CardDensity(rawValue: densityRaw) ?? .normal }
    private var compact: Bool { density.isCompact }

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
        VStack(alignment: .leading, spacing: density.sectionSpacing) {
            Text("Today")
                .font(.subheadline)
                .foregroundStyle(.secondary)

            // 1. Recovery score   2. Today's Status   3. Main Factors
            if let status = vm.healthStatus {
                RecoveryStatusCard(result: status)
                TodayStatusCard(result: status)
                MainFactorsCard(statusInsights: status.insights,
                                readinessInsights: vm.insights,
                                compact: compact)
            } else if let score = vm.recoveryScore {
                NavigationLink {
                    MetricDetailView(content: .recovery(score: score))
                } label: {
                    RecoveryScoreCard(score: score)
                }
                .buttonStyle(.plain)
                // Even without the full status engine result we can still show
                // the merged readiness factors when present.
                if !vm.insights.isEmpty {
                    MainFactorsCard(statusInsights: [],
                                    readinessInsights: vm.insights,
                                    compact: compact)
                }
            } else {
                HealthEmptyStateView.baseline
            }

            // 4. Metric grid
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

            // 5. Daily check-in + footer
            dailyCheckInCard

            if let msg = vm.errorMessage {
                Text(msg)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 24)
    }

    // MARK: - Daily Check-In

    private var dailyCheckInCard: some View {
        let logged = journal.hasEntry(for: .startOfToday)
        return NavigationLink {
            CheckInView(date: .startOfToday)
        } label: {
            HStack(spacing: 14) {
                Image(systemName: logged ? "checkmark.circle.fill" : "square.and.pencil")
                    .font(.title2)
                    .foregroundStyle(logged ? .green : .indigo)
                VStack(alignment: .leading, spacing: 3) {
                    Text("Daily Check-In")
                        .font(.headline)
                        .foregroundStyle(.primary)
                    Text(logged
                         ? "Logged today"
                         : "Tap to log energy, mood, soreness, stress, and tags")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.leading)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
            .cardSurface()
        }
        .buttonStyle(.plain)
    }

    // MARK: - Metric cards

    private var sleepCard: some View {
        TappableMetricCard(title: "Sleep",
                   value: vm.sleepMetrics?.totalSleepDuration.hoursAndMinutes ?? "--",
                   symbol: "bed.double.fill", color: .indigo,
                   detail: .sleep(vm.sleepMetrics, avgHours: nil, trends: []))
    }

    private var sleepScoreCard: some View {
        TappableMetricCard(title: "Sleep Score",
                   value: vm.sleepMetrics.map { "\($0.score)" } ?? "--",
                   symbol: "moon.stars.fill", color: .indigo,
                   detail: .sleepScore(vm.sleepMetrics))
    }

    private var restingHRCard: some View {
        TappableMetricCard(title: "Resting Heart Rate",
                   value: vm.heartMetrics?.restingHeartRate.map { "\(Int($0))" } ?? "--",
                   unit: "bpm", symbol: "heart.fill", color: .pink,
                   detail: .restingHeartRate(value: vm.heartMetrics?.restingHeartRate, baseline: nil, trends: []))
    }

    private var hrvCard: some View {
        TappableMetricCard(title: "HRV",
                   value: vm.heartMetrics?.hrv.map { "\(Int($0))" } ?? "--",
                   unit: "ms", symbol: "waveform.path.ecg", color: .green,
                   detail: .hrv(value: vm.heartMetrics?.hrv, baseline: nil, trends: []))
    }

    private var stepsCard: some View {
        TappableMetricCard(title: "Steps",
                   value: vm.activityMetrics?.steps.formatted() ?? "--",
                   symbol: "figure.walk", color: .blue,
                   detail: .steps(today: vm.activityMetrics?.steps, avg: nil, trends: []))
    }

    private var activeEnergyCard: some View {
        TappableMetricCard(title: "Active Energy",
                   value: vm.activityMetrics.map { "\(Int($0.activeEnergyBurned))" } ?? "--",
                   unit: "kcal", symbol: "flame.fill", color: .orange,
                   detail: .activeEnergy(today: vm.activityMetrics?.activeEnergyBurned, avg: nil, trends: []))
    }

    private var exerciseCard: some View {
        TappableMetricCard(title: "Exercise Minutes",
                   value: vm.activityMetrics.map { "\($0.exerciseMinutes)" } ?? "--",
                   unit: "min", symbol: "figure.run", color: .green,
                   detail: .exerciseMinutes(today: vm.activityMetrics?.exerciseMinutes))
    }

    private var activityLoadCard: some View {
        TappableMetricCard(title: "Activity Load",
                   value: vm.activityLoadLabel,
                   symbol: "gauge.medium", color: .teal,
                   detail: .activityLoad(label: vm.activityLoadLabel, kcal: vm.activityMetrics?.activeEnergyBurned))
    }
}

#Preview {
    DashboardView()
        .environmentObject(HealthJournalStore(seed: MockHealthData.journalEntries))
        .preferredColorScheme(.dark)
}
