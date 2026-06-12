import SwiftUI

struct DashboardView: View {
    @StateObject private var vm = DashboardViewModel()
    @EnvironmentObject private var journal: HealthJournalStore
    @EnvironmentObject private var router: TabSelection
    @AppStorage(AppSettingsKey.cardDensity) private var densityRaw = CardDensity.normal.rawValue

    private var density: CardDensity { CardDensity(rawValue: densityRaw) ?? .normal }
    private var compact: Bool { density.isCompact }

    var body: some View {
        NavigationStack {
            ScrollView {
                if vm.isLoading && vm.recoveryScore == nil {
                    ProgressView()
                        .frame(maxWidth: .infinity, minHeight: 360)
                } else {
                    content
                }
            }
            .scrollIndicators(.hidden)
            .toolbar(.hidden, for: .navigationBar)
        }
        .task { await vm.requestPermissionsAndLoad() }
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: density.sectionSpacing) {
            DashboardHeaderView(isLoading: vm.isLoading) {
                Task { await vm.loadAll() }
            }

            // 1. Recovery hero
            if let status = vm.healthStatus {
                RecoveryHeroCard(result: status)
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
                if !vm.insights.isEmpty {
                    MainFactorsCard(statusInsights: [],
                                    readinessInsights: vm.insights,
                                    compact: compact)
                }
            } else {
                HealthEmptyStateView.baseline
            }

            // 2. Today at a glance
            SectionHeaderView(title: "Today at a Glance") {
                Button {
                    router.selection = .baseline
                } label: {
                    HStack(spacing: 3) {
                        Text("View Trends")
                        Image(systemName: "chevron.right")
                    }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.activity)
                }
                .buttonStyle(.plain)
            }
            .padding(.top, 4)

            MetricGrid {
                sleepCard
                restingHRCard
                hrvCard
                stepsCard
                activeEnergyCard
                exerciseCard
            }

            // 3. Insight
            if let insight = topInsight {
                NavigationLink {
                    MetricDetailView(content: .insight(insight))
                } label: {
                    InsightCardView(message: insight.message,
                                    symbol: insight.severity.symbolName,
                                    color: insightColor(insight))
                }
                .buttonStyle(.plain)
            }

            // 4. Daily check-in
            dailyCheckInCard

            if let msg = vm.errorMessage {
                Text(msg)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, Theme.screenPadding)
        .padding(.top, 8)
        .padding(.bottom, Theme.tabBarClearance)
    }

    // MARK: - Insight selection

    /// The most relevant insight: prefer a warning, then a positive note.
    private var topInsight: HealthInsight? {
        vm.insights.first { $0.severity == .warning }
            ?? vm.insights.first { $0.severity == .positive }
            ?? vm.insights.first
    }

    private func insightColor(_ insight: HealthInsight) -> Color {
        switch insight.severity {
        case .warning:  return Theme.warning
        case .positive: return Theme.recoveryGreen
        case .info:     return Theme.hrv
        }
    }

    // MARK: - Daily Check-In

    private var dailyCheckInCard: some View {
        let logged = journal.hasEntry(for: .startOfToday)
        return NavigationLink {
            CheckInView(date: .startOfToday)
        } label: {
            HStack(spacing: 14) {
                GlowIcon(systemName: logged ? "checkmark.circle.fill" : "square.and.pencil",
                         color: logged ? Theme.recoveryGreen : Theme.sleep, size: 44)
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
        NavigationLink {
            MetricDetailView(content: .sleep(vm.sleepMetrics, avgHours: nil, trends: []))
        } label: {
            MetricMiniCard(title: "Sleep",
                           value: vm.sleepMetrics?.totalSleepDuration.hoursAndMinutes ?? "--",
                           symbol: "bed.double.fill", color: Theme.sleep,
                           status: vm.sleepMetrics.map { "Score \($0.score)" })
        }
        .buttonStyle(.plain)
    }

    private var restingHRCard: some View {
        NavigationLink {
            MetricDetailView(content: .restingHeartRate(value: vm.heartMetrics?.restingHeartRate, baseline: nil, trends: []))
        } label: {
            MetricMiniCard(title: "Resting HR",
                           value: vm.heartMetrics?.restingHeartRate.map { "\(Int($0))" } ?? "--",
                           unit: "bpm", symbol: "heart.fill", color: Theme.heart)
        }
        .buttonStyle(.plain)
    }

    private var hrvCard: some View {
        NavigationLink {
            MetricDetailView(content: .hrv(value: vm.heartMetrics?.hrv, baseline: nil, trends: []))
        } label: {
            MetricMiniCard(title: "HRV",
                           value: vm.heartMetrics?.hrv.map { "\(Int($0))" } ?? "--",
                           unit: "ms", symbol: "waveform.path.ecg", color: Theme.hrv)
        }
        .buttonStyle(.plain)
    }

    private var stepsCard: some View {
        NavigationLink {
            MetricDetailView(content: .steps(today: vm.activityMetrics?.steps, avg: nil, trends: []))
        } label: {
            MetricMiniCard(title: "Steps",
                           value: vm.activityMetrics?.steps.formatted() ?? "--",
                           symbol: "figure.walk", color: Theme.steps)
        }
        .buttonStyle(.plain)
    }

    private var activeEnergyCard: some View {
        NavigationLink {
            MetricDetailView(content: .activeEnergy(today: vm.activityMetrics?.activeEnergyBurned, avg: nil, trends: []))
        } label: {
            MetricMiniCard(title: "Active Energy",
                           value: vm.activityMetrics.map { "\(Int($0.activeEnergyBurned))" } ?? "--",
                           unit: "kcal", symbol: "flame.fill", color: Theme.energy,
                           status: vm.activityLoadLabel == "--" ? nil : vm.activityLoadLabel)
        }
        .buttonStyle(.plain)
    }

    private var exerciseCard: some View {
        NavigationLink {
            MetricDetailView(content: .exerciseMinutes(today: vm.activityMetrics?.exerciseMinutes))
        } label: {
            MetricMiniCard(title: "Exercise",
                           value: vm.activityMetrics.map { "\($0.exerciseMinutes)" } ?? "--",
                           unit: "min", symbol: "figure.run", color: Theme.activity)
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    DashboardView()
        .environmentObject(HealthJournalStore(seed: MockHealthData.journalEntries))
        .environmentObject(TabSelection())
        .preferredColorScheme(.dark)
}
