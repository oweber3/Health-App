import SwiftUI
import Charts

struct SleepView: View {
    @StateObject private var vm = SleepViewModel()
    @EnvironmentObject private var journal: HealthJournalStore
    @State private var range: TrendRange = .week

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if vm.isLoading && vm.todayMetrics == nil {
                        LoadingCardView(message: "Reading sleep data", height: 220)
                    } else {
                        TappableChartCard(detail: .sleep(vm.todayMetrics, avgHours: vm.averageDurationHours, trends: vm.trends)) {
                            sleepHeroCard
                        }
                        recoveryImpactCallout
                        sleepStagesCard

                        SectionHeaderView("Quality & consistency")
                            .padding(.top, 4)
                        qualityTiles

                        SectionHeaderView("Trends")
                            .padding(.top, 4)
                        RangeSelectorView(selection: $range)
                        durationTrendChart
                        scoreTrendChart

                        lastNightTagsCard
                    }
                }
                .padding()
                .padding(.bottom, Theme.tabBarClearance)
            }
            .scrollIndicators(.hidden)
            .navigationTitle("Sleep")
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

    // MARK: Last Night hero

    /// Sleep duration relative to the personal 7-day average, used by the
    /// status pill and the recovery-impact callout.
    private var sleepDelta: (text: String, helped: Bool)? {
        guard let s = vm.todayMetrics, let avg = vm.averageDurationHours else { return nil }
        let deltaMin = Int(((s.totalSleepDuration / 3600 - avg) * 60).rounded())
        if abs(deltaMin) <= 20 { return ("close to your usual", true) }
        return deltaMin > 0
            ? ("\(deltaMin) min above your usual", true)
            : ("\(abs(deltaMin)) min below your usual", false)
    }

    private var sleepHeroCard: some View {
        Group {
            if let s = vm.todayMetrics {
                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        Text("LAST NIGHT")
                            .font(.caption.weight(.bold))
                            .tracking(1.4)
                            .foregroundStyle(.secondary)
                        Spacer()
                        if let delta = sleepDelta {
                            StatusPill(text: delta.helped ? "Above baseline" : "Below baseline",
                                       color: delta.helped ? Theme.recoveryGreen : Theme.warning)
                        }
                    }

                    HStack(alignment: .center, spacing: 14) {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(s.totalSleepDuration.hoursAndMinutes)
                                .font(.system(size: 40, weight: .bold, design: .rounded))
                                .monospacedDigit()
                                .minimumScaleFactor(0.7)
                            if s.timeInBed > 0 {
                                Text("of \(s.timeInBed.hoursAndMinutes) in bed · \(efficiencyText(s))")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }
                            if let start = s.sleepStart, let end = s.sleepEnd {
                                HStack(spacing: 12) {
                                    Label(start.timeString, systemImage: "bed.double")
                                    Label(end.timeString, systemImage: "sunrise")
                                }
                                .font(.caption.weight(.medium))
                                .foregroundStyle(.secondary)
                            }
                        }
                        Spacer(minLength: 0)
                        RecoveryRingView(score: s.score,
                                         accent: Theme.sleep,
                                         lineWidth: 11,
                                         diameter: 108,
                                         animated: true,
                                         solidTint: Theme.sleep,
                                         caption: "SCORE")
                    }
                }
                .padding(18)
                .glassCardBackground(cornerRadius: Theme.heroRadius)
            } else {
                HealthEmptyStateView.sleep
            }
        }
    }

    private func efficiencyText(_ s: SleepMetrics) -> String {
        guard s.timeInBed > 0 else { return "" }
        return "\(Int((s.totalSleepDuration / s.timeInBed) * 100))% efficiency"
    }

    // MARK: Recovery impact

    private var recoveryImpactCallout: some View {
        Group {
            if let delta = sleepDelta {
                CalloutCard(
                    title: delta.helped ? "Sleep helped recovery today" : "Sleep lowered recovery today",
                    message: "Last night was \(delta.text) sleep. "
                        + (delta.helped
                           ? "That supports your recovery score today."
                           : "Recovery may be lower today — an earlier night can help."),
                    symbol: delta.helped ? "checkmark.circle" : "moon.zzz",
                    color: delta.helped ? Theme.recoveryGreen : Theme.warning)
            }
        }
    }

    // MARK: Quality & consistency tiles

    private var qualityTiles: some View {
        VStack(spacing: 12) {
            HStack(spacing: 12) {
                consistencyTile
                debtTile
            }
            HStack(spacing: 12) {
                bedtimeTile
                wakeTile
            }
        }
    }

    private var consistencyTile: some View {
        NavigationLink {
            MetricDetailView(content: .sleepConsistency(avgHours: vm.averageDurationHours,
                                                        today: vm.todayMetrics))
        } label: {
            if let c = vm.consistencySummary, c.status != .insufficientData,
               let score = c.consistencyScore {
                StatTileView(label: "Consistency", value: "\(score)", unit: "/100",
                             subtitle: "\(c.status.displayTitle) · last \(c.availableDays) nights",
                             valueColor: score >= 70 ? Theme.recoveryGreen : Theme.warning)
            } else {
                StatTileView(label: "Consistency", value: "--",
                             subtitle: "Needs 5 nights with times")
            }
        }
        .buttonStyle(.plain)
    }

    private var debtTile: some View {
        Group {
            if let debt = vm.sleepDebtSummary, debt.hasEnoughData {
                StatTileView(label: "Sleep debt",
                             value: debt.debt7DayHours < 0.1 ? "0h" : Self.debtText(debt.debt7DayHours),
                             subtitle: "7-day vs your \(String(format: "%.1f", debt.normalSleepHours))h need",
                             valueColor: debt.debt7DayHours < 1 ? Theme.recoveryGreen : Theme.warning)
            } else {
                StatTileView(label: "Sleep debt", value: "--",
                             subtitle: "Needs 3 nights of data")
            }
        }
    }

    private var bedtimeTile: some View {
        let c = vm.consistencySummary
        return StatTileView(label: "Bedtime",
                            value: Self.clock(c?.averageBedtimeMinutes),
                            subtitle: c?.bedtimeDeviationMinutes.map { "Usually within ±\($0) min" }
                                ?? "Not enough timing data")
    }

    private var wakeTile: some View {
        let c = vm.consistencySummary
        return StatTileView(label: "Wake time",
                            value: Self.clock(c?.averageWakeTimeMinutes),
                            subtitle: c?.wakeTimeDeviationMinutes.map { "Usually within ±\($0) min" }
                                ?? "Not enough timing data")
    }

    // MARK: Sleep Stages

    private var sleepStagesCard: some View {
        Group {
            if let stages = vm.todayMetrics?.stages {
                VStack(alignment: .leading, spacing: 12) {
                    SectionHeader(title: "Sleep Stages")
                    SleepStageBar(stages: stages)
                    MetricGrid {
                        TappableMetricCard(title: "Deep", value: stages.deep.hoursAndMinutes,
                                   symbol: "zzz", color: .indigo,
                                   detail: .sleepStage(.deepSleep, duration: stages.deep, total: stages.total, date: vm.todayMetrics?.date))
                        TappableMetricCard(title: "REM", value: stages.rem.hoursAndMinutes,
                                   symbol: "eye.fill", color: .purple,
                                   detail: .sleepStage(.remSleep, duration: stages.rem, total: stages.total, date: vm.todayMetrics?.date))
                        TappableMetricCard(title: "Core", value: stages.core.hoursAndMinutes,
                                   symbol: "moon.fill", color: .blue,
                                   detail: .sleepStage(.coreSleep, duration: stages.core, total: stages.total, date: vm.todayMetrics?.date))
                        TappableMetricCard(title: "Awake", value: stages.awake.hoursAndMinutes,
                                   symbol: "sun.max.fill", color: .yellow,
                                   detail: .sleepStage(.awakeTime, duration: stages.awake, total: stages.total, date: vm.todayMetrics?.date))
                    }
                }
            }
        }
    }

    // MARK: Trend charts

    private var rangedTrends: [SleepTrend] {
        Array(vm.trends.suffix(range.days))
    }

    private var durationTrendChart: some View {
        SelectableTrendCard(
            title: "Sleep duration",
            unit: "hours",
            points: rangedTrends.map { DailyChartPoint(date: $0.date, value: $0.durationHours) },
            style: .bars,
            color: Theme.sleep,
            format: .hours,
            baseline: vm.averageDurationHours,
            baselineLabel: vm.averageDurationHours.map { "7-day average \($0.hoursMinutesFromHours)" },
            emptyMessage: "No sleep recorded in this range. Sleep usually needs Apple Watch worn overnight.")
    }

    private var scoreTrendChart: some View {
        SelectableTrendCard(
            title: "Sleep score",
            unit: "0–100",
            points: rangedTrends.compactMap { t in
                t.score.map { DailyChartPoint(date: t.date, value: Double($0)) }
            },
            style: .line,
            color: Color(hex: 0xB07CFF),
            format: .generic(unit: "", decimals: 0),
            emptyMessage: "Scores appear once nights include sleep stage data.")
    }

    /// Formats hours as "3h 20m" / "45m" / "2h".
    private static func debtText(_ hours: Double) -> String {
        let totalMinutes = Int((hours * 60).rounded())
        let h = totalMinutes / 60
        let m = totalMinutes % 60
        if h == 0 { return "\(m)m" }
        if m == 0 { return "\(h)h" }
        return "\(h)h \(m)m"
    }

    private static func clock(_ minutesAfterNoon: Int?) -> String {
        guard let m = minutesAfterNoon else { return "--" }
        return SleepAnalysisService.clockString(fromMinutesAfterNoon: m)
    }

    // MARK: Last Night Tags

    /// The calendar day the most recent sleep belongs to (else today).
    private var sleepTagDate: Date {
        vm.todayMetrics?.date ?? .startOfToday
    }

    private var lastNightTagsCard: some View {
        let entry = journal.entry(for: sleepTagDate)
        let tags = entry.tags.sorted { $0.title < $1.title }
        return VStack(alignment: .leading, spacing: 12) {
            Label("Last Night Tags", systemImage: "tag.fill")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.secondary)
            if tags.isEmpty {
                Text("No tags logged")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else {
                FlowTags(tags: tags)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .glassCardBackground(cornerRadius: 20)
    }

}

// MARK: - Sleep stage segmented bar

/// A polished proportional bar showing the night's stage breakdown
/// (Deep · Core · REM · Awake) with a small legend.
struct SleepStageBar: View {
    let stages: SleepStages

    private struct Segment: Identifiable {
        let id = UUID()
        let label: String
        let value: TimeInterval
        let color: Color
    }

    private var segments: [Segment] {
        [
            Segment(label: "Deep",  value: stages.deep,  color: Theme.sleep),
            Segment(label: "Core",  value: stages.core,  color: Theme.activity),
            Segment(label: "REM",   value: stages.rem,   color: Color(hex: 0xB07CFF)),
            Segment(label: "Awake", value: stages.awake, color: Theme.warning),
        ]
    }

    private var total: TimeInterval { max(stages.total, 1) }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            GeometryReader { geo in
                HStack(spacing: 2) {
                    ForEach(segments) { seg in
                        Capsule()
                            .fill(seg.color)
                            .frame(width: max(2, geo.size.width * CGFloat(seg.value / total)))
                    }
                }
            }
            .frame(height: 14)

            HStack(spacing: 14) {
                ForEach(segments) { seg in
                    HStack(spacing: 5) {
                        Circle().fill(seg.color).frame(width: 7, height: 7)
                        Text(seg.label)
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer(minLength: 0)
            }
        }
        .glassCard(cornerRadius: Theme.smallRadius, padding: 14)
    }
}

// MARK: - Tag chips with wrapping layout

struct FlowTags: View {
    let tags: [LifestyleTag]

    var body: some View {
        FlowLayout(spacing: 8) {
            ForEach(tags) { tag in
                HStack(spacing: 6) {
                    Image(systemName: tag.symbolName)
                        .font(.caption2.weight(.semibold))
                    Text(tag.title)
                        .font(.caption.weight(.medium))
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(Color.indigo.opacity(0.18), in: Capsule())
                .foregroundStyle(.indigo)
            }
        }
    }
}

/// Minimal wrapping layout (left-to-right, top-to-bottom) for tag chips.
struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var rowWidth: CGFloat = 0
        var totalHeight: CGFloat = 0
        var rowHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if rowWidth + size.width > maxWidth && rowWidth > 0 {
                totalHeight += rowHeight + spacing
                rowWidth = 0
                rowHeight = 0
            }
            rowWidth += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
        totalHeight += rowHeight
        return CGSize(width: maxWidth == .infinity ? rowWidth : maxWidth, height: totalHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let maxWidth = bounds.width
        var x = bounds.minX
        var y = bounds.minY
        var rowHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x + size.width > bounds.minX + maxWidth && x > bounds.minX {
                x = bounds.minX
                y += rowHeight + spacing
                rowHeight = 0
            }
            subview.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}

#Preview {
    SleepView()
        .environmentObject(HealthJournalStore(seed: MockHealthData.journalEntries))
        .preferredColorScheme(.dark)
}
