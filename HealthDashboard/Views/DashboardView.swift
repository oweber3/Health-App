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

            // 1. Recovery hero ("Today" card)
            if let status = vm.healthStatus {
                RecoveryHeroCard(result: status, lastUpdated: vm.lastUpdated)

                // 2. Why this score?
                if !status.drivers.isEmpty {
                    SectionHeaderView("Why this score?")
                        .padding(.top, 4)
                    ComparisonListCard {
                        ForEach(Array(status.drivers.enumerated()), id: \.element.id) { index, driver in
                            if index > 0 { CardRowDivider() }
                            driverRow(driver, status: status)
                        }
                    }
                }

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

            // 3. Today at a glance
            SectionHeaderView(title: "Today at a Glance") {
                Button {
                    router.selection = .baseline
                } label: {
                    HStack(spacing: 3) {
                        Text("Baseline")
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
                sleepScoreCard
                hrvCard
                restingHRCard
                stepsCard
                activeEnergyCard
                exerciseCard
                bodyBatteryCard
                strainCard
                fatigueCard
            }

            // 4. Insight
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

            // 5. Daily check-in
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

    // MARK: - Why this score?

    /// One driver row, wrapped in a NavigationLink to the relevant detail view.
    private func driverRow(_ driver: ScoreDriver, status: HealthStatusResult) -> some View {
        NavigationLink {
            MetricDetailView(content: driverDestination(driver, status: status))
        } label: {
            BaselineComparisonRow(
                symbol: driver.symbolName,
                color: driverColor(driver),
                title: driver.title,
                detail: driver.detail,
                todayText: driver.todayText,
                baselineText: driver.baselineText,
                chipText: driver.impact.chipText,
                chipDirection: chipDirection(driver.impact))
        }
        .buttonStyle(.plain)
    }

    private func chipDirection(_ impact: ScoreDriver.Impact) -> DeltaChip.Direction {
        switch impact {
        case .helped:           return .positive
        case .hurt:             return .negative
        case .neutral, .unknown: return .neutral
        }
    }

    private func driverColor(_ driver: ScoreDriver) -> Color {
        switch driver.kind {
        case .sleepDuration:    return Theme.sleep
        case .hrv:              return Theme.hrv
        case .restingHeartRate: return Theme.heart
        default:                return Theme.energy   // strain
        }
    }

    private func driverDestination(_ driver: ScoreDriver,
                                   status: HealthStatusResult) -> MetricDetailContent {
        switch driver.kind {
        case .sleepDuration:
            return .sleep(vm.sleepMetrics, avgHours: vm.sleepAvgHours, trends: vm.sleepTrends)
        case .hrv:
            return .hrv(value: vm.heartMetrics?.hrv, baseline: vm.hrvBaseline, trends: vm.heartTrends)
        case .restingHeartRate:
            return .restingHeartRate(value: vm.heartMetrics?.restingHeartRate,
                                     baseline: vm.rhrBaseline, trends: vm.heartTrends)
        default:
            return .strain(status)
        }
    }

    // MARK: - Baseline status text

    /// "Above baseline" / "Below baseline" / "Normal" for a higher-is-better metric.
    private func comparisonStatus(value: Double?, baseline: Double?,
                                  tolerance: Double,
                                  higherIsBetter: Bool) -> (String, Color)? {
        guard let value, let baseline else { return nil }
        let delta = value - baseline
        if abs(delta) <= tolerance { return ("Normal", Theme.neutral) }
        let isAbove = delta > 0
        let isGood = isAbove == higherIsBetter
        return (isAbove ? "Higher than usual" : "Lower than usual",
                isGood ? Theme.recoveryGreen : Theme.warning)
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

    private var sleepHours: Double? {
        vm.sleepMetrics.map { $0.totalSleepDuration / 3600 }
    }

    private var sleepCard: some View {
        let status = comparisonStatus(value: sleepHours, baseline: vm.sleepAvgHours,
                                      tolerance: 0.4, higherIsBetter: true)
        return NavigationLink {
            MetricDetailView(content: .sleep(vm.sleepMetrics, avgHours: vm.sleepAvgHours,
                                             trends: vm.sleepTrends))
        } label: {
            MetricMiniCard(title: "Sleep",
                           value: vm.sleepMetrics?.totalSleepDuration.hoursAndMinutes ?? "--",
                           symbol: "bed.double.fill", color: Theme.sleep,
                           status: status?.0, statusColor: status?.1,
                           baselineText: vm.sleepAvgHours.map { "Baseline \($0.hoursMinutesFromHours)" },
                           trend: vm.sleepTrends.map(\.durationHours),
                           trendStyle: .bars,
                           trendBaseline: vm.sleepAvgHours)
        }
        .buttonStyle(.plain)
    }

    private var sleepScoreCard: some View {
        NavigationLink {
            MetricDetailView(content: .sleepScore(vm.sleepMetrics))
        } label: {
            MetricMiniCard(title: "Sleep Score",
                           value: vm.sleepMetrics.map { "\($0.score)" } ?? "--",
                           unit: "/100", symbol: "moon.stars.fill", color: Theme.sleep,
                           status: vm.sleepMetrics.map { sleepScoreLabel($0.score) },
                           baselineText: "Duration, stages, and awake time")
        }
        .buttonStyle(.plain)
    }

    private var hrvCard: some View {
        let status = comparisonStatus(value: vm.heartMetrics?.hrv, baseline: vm.hrvBaseline,
                                      tolerance: 4, higherIsBetter: true)
        return NavigationLink {
            MetricDetailView(content: .hrv(value: vm.heartMetrics?.hrv,
                                           baseline: vm.hrvBaseline, trends: vm.heartTrends))
        } label: {
            MetricMiniCard(title: "HRV",
                           value: vm.heartMetrics?.hrv.map { "\(Int($0))" } ?? "--",
                           unit: "ms", symbol: "waveform.path.ecg", color: Theme.hrv,
                           status: status?.0, statusColor: status?.1,
                           baselineText: vm.hrvBaseline.map { "Baseline \(Int($0)) ms" },
                           trend: vm.heartTrends.compactMap(\.hrv),
                           trendBaseline: vm.hrvBaseline)
        }
        .buttonStyle(.plain)
    }

    private var restingHRCard: some View {
        let status = comparisonStatus(value: vm.heartMetrics?.restingHeartRate,
                                      baseline: vm.rhrBaseline,
                                      tolerance: 3, higherIsBetter: false)
        return NavigationLink {
            MetricDetailView(content: .restingHeartRate(value: vm.heartMetrics?.restingHeartRate,
                                                        baseline: vm.rhrBaseline, trends: vm.heartTrends))
        } label: {
            MetricMiniCard(title: "Resting HR",
                           value: vm.heartMetrics?.restingHeartRate.map { "\(Int($0))" } ?? "--",
                           unit: "bpm", symbol: "heart.fill", color: Theme.heart,
                           status: status?.0, statusColor: status?.1,
                           baselineText: vm.rhrBaseline.map { "Baseline \(Int($0)) bpm" },
                           trend: vm.heartTrends.compactMap(\.restingHR),
                           trendBaseline: vm.rhrBaseline)
        }
        .buttonStyle(.plain)
    }

    private var stepsAverage: Double? {
        let values = vm.activityTrends.map { Double($0.steps) }.filter { $0 > 0 }
        guard !values.isEmpty else { return nil }
        return values.reduce(0, +) / Double(values.count)
    }

    private var energyAverage: Double? {
        let values = vm.activityTrends.map(\.activeEnergy).filter { $0 > 0 }
        guard !values.isEmpty else { return nil }
        return values.reduce(0, +) / Double(values.count)
    }

    private var stepsCard: some View {
        NavigationLink {
            MetricDetailView(content: .steps(today: vm.activityMetrics?.steps,
                                             avg: stepsAverage, trends: vm.activityTrends))
        } label: {
            MetricMiniCard(title: "Steps",
                           value: vm.activityMetrics?.steps.formatted() ?? "--",
                           symbol: "figure.walk", color: Theme.steps,
                           status: "So far today", statusColor: Theme.neutral,
                           baselineText: stepsAverage.map { "Usual \(Int($0).formatted()) / day" },
                           trend: vm.activityTrends.map { Double($0.steps) },
                           trendStyle: .bars)
        }
        .buttonStyle(.plain)
    }

    private var activeEnergyCard: some View {
        NavigationLink {
            MetricDetailView(content: .activeEnergy(today: vm.activityMetrics?.activeEnergyBurned,
                                                    avg: energyAverage, trends: vm.activityTrends))
        } label: {
            MetricMiniCard(title: "Active Energy",
                           value: vm.activityMetrics.map { "\(Int($0.activeEnergyBurned))" } ?? "--",
                           unit: "kcal", symbol: "flame.fill", color: Theme.energy,
                           status: vm.activityLoadLabel == "--" ? nil : "\(vm.activityLoadLabel) load",
                           baselineText: energyAverage.map { "Usual \(Int($0)) kcal / day" },
                           trend: vm.activityTrends.map(\.activeEnergy),
                           trendStyle: .bars)
        }
        .buttonStyle(.plain)
    }

    private var exerciseCard: some View {
        NavigationLink {
            MetricDetailView(content: .exerciseMinutes(today: vm.activityMetrics?.exerciseMinutes))
        } label: {
            MetricMiniCard(title: "Exercise",
                           value: vm.activityMetrics.map { "\($0.exerciseMinutes)" } ?? "--",
                           unit: "min", symbol: "figure.run", color: Theme.activity,
                           status: exerciseStatus, statusColor: Theme.activity,
                           baselineText: "Goal 30 min")
        }
        .buttonStyle(.plain)
    }

    private var exerciseStatus: String? {
        guard let minutes = vm.activityMetrics?.exerciseMinutes else { return nil }
        return minutes >= 30 ? "Goal met" : "\(30 - minutes) min to goal"
    }

    private var bodyBatteryCard: some View {
        Group {
            if let status = vm.healthStatus {
                NavigationLink {
                    MetricDetailView(content: .bodyBattery(status))
                } label: {
                    let s = MetricStatus.score(status.bodyBattery)
                    MetricMiniCard(title: "Body Battery",
                                   value: "\(status.bodyBattery)",
                                   unit: "/100", symbol: "bolt.fill", color: Theme.recoveryBlue,
                                   status: s.0, statusColor: s.1,
                                   baselineText: "Charged by rest, drained by strain")
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var strainCard: some View {
        Group {
            if let status = vm.healthStatus {
                NavigationLink {
                    MetricDetailView(content: .strain(status))
                } label: {
                    MetricMiniCard(title: "Strain",
                                   value: "\(status.strainScore)",
                                   unit: "/100", symbol: "gauge.medium", color: Theme.warning,
                                   status: RecoveryHeroCard.loadLabel(status.strainScore),
                                   statusColor: RecoveryHeroCard.loadTint(status.strainScore),
                                   baselineText: "Activity load vs your usual")
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var fatigueCard: some View {
        Group {
            if let status = vm.healthStatus {
                NavigationLink {
                    MetricDetailView(content: .fatigue(status))
                } label: {
                    MetricMiniCard(title: "Fatigue",
                                   value: "\(status.fatigueScore)",
                                   unit: "/100", symbol: "battery.25", color: Theme.energy,
                                   status: RecoveryHeroCard.loadLabel(status.fatigueScore),
                                   statusColor: RecoveryHeroCard.loadTint(status.fatigueScore),
                                   baselineText: "Short sleep and load build fatigue")
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func sleepScoreLabel(_ score: Int) -> String {
        switch score {
        case 80...100: return "Excellent"
        case 60..<80:  return "Good"
        case 40..<60:  return "Fair"
        default:       return "Poor"
        }
    }
}

#Preview {
    DashboardView()
        .environmentObject(HealthJournalStore(seed: MockHealthData.journalEntries))
        .environmentObject(TabSelection())
        .preferredColorScheme(.dark)
}
