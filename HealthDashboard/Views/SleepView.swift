import SwiftUI
import Charts

struct SleepView: View {
    @StateObject private var vm = SleepViewModel()
    @EnvironmentObject private var journal: HealthJournalStore

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    if vm.isLoading && vm.todayMetrics == nil {
                        ProgressView().frame(maxWidth: .infinity, minHeight: 200)
                    } else {
                        TappableChartCard(detail: .sleep(vm.todayMetrics, avgHours: vm.averageDurationHours, trends: vm.trends)) {
                            lastNightCard
                        }
                        sleepDebtCard
                        lastNightTagsCard
                        sleepStagesCard
                        TappableChartCard(detail: .sleep(vm.todayMetrics, avgHours: vm.averageDurationHours, trends: vm.trends)) {
                            sleepTrendChart
                        }
                        sleepConsistencyCard
                        consistencyCard
                    }
                }
                .padding()
            }
            .navigationTitle("Sleep")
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

    // MARK: Last Night Summary

    private var lastNightCard: some View {
        Group {
            if let s = vm.todayMetrics {
                VStack(spacing: 0) {
                    HStack {
                        Label("Last Night", systemImage: "moon.stars.fill")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text("Score \(s.score)")
                            .font(.callout.weight(.semibold))
                            .foregroundStyle(.indigo)
                    }

                    Spacer().frame(height: 16)

                    HStack {
                        VStack(alignment: .leading) {
                            Text(s.totalSleepDuration.hoursAndMinutes)
                                .font(.system(.largeTitle, design: .rounded, weight: .bold))
                            Text("of sleep")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        if s.timeInBed > 0 {
                            VStack(alignment: .trailing) {
                                Text(s.timeInBed.hoursAndMinutes)
                                    .font(.system(.title2, design: .rounded, weight: .semibold))
                                    .foregroundStyle(.secondary)
                                Text("in bed")
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }

                    if let start = s.sleepStart, let end = s.sleepEnd {
                        Divider().padding(.vertical, 10)
                        HStack {
                            Label(start.timeString, systemImage: "bed.double")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                            Spacer()
                            Label(end.timeString, systemImage: "sunrise")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .padding(18)
                .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            } else {
                NoDataCard(message: "No sleep data for last night")
            }
        }
    }

    // MARK: Sleep Stages

    private var sleepStagesCard: some View {
        Group {
            if let stages = vm.todayMetrics?.stages {
                VStack(alignment: .leading, spacing: 12) {
                    SectionHeader(title: "Sleep Stages")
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

    // MARK: 7-Day Chart

    private var sleepTrendChart: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "7-Day Sleep")
            if vm.trends.isEmpty {
                NoDataCard(message: "Not enough sleep history")
            } else {
                Chart(vm.trends.suffix(7), id: \.date) { trend in
                    BarMark(
                        x: .value("Day",   trend.date.weekdayAbbreviation),
                        y: .value("Hours", trend.durationHours)
                    )
                    .foregroundStyle(.indigo.gradient)
                    .cornerRadius(4)

                    if let avg = vm.averageDurationHours {
                        RuleMark(y: .value("Avg", avg))
                            .foregroundStyle(.secondary.opacity(0.5))
                            .lineStyle(StrokeStyle(lineWidth: 1, dash: [4]))
                            .annotation(position: .top, alignment: .trailing) {
                                Text("Avg \(String(format: "%.1f", avg))h")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                    }
                }
                .chartYAxis {
                    AxisMarks(values: .stride(by: 1)) { value in
                        AxisValueLabel { Text("\(value.as(Int.self) ?? 0)h") }
                        AxisGridLine()
                    }
                }
                .frame(height: 180)
                .padding(14)
                .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
        }
    }

    // MARK: Sleep Debt

    private var sleepDebtCard: some View {
        Group {
            if let debt = vm.sleepDebtSummary, debt.hasEnoughData {
                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        Label("Sleep Debt", systemImage: "bed.double.fill")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(.secondary)
                        Spacer()
                    }

                    Text(debt.debt7DayHours < 0.1
                         ? "No debt"
                         : "\(Self.debtText(debt.debt7DayHours)) debt")
                        .font(.system(.largeTitle, design: .rounded, weight: .bold))
                        .foregroundStyle(debt.debt7DayHours < 0.1 ? .green : .orange)

                    Text("Compared with your normal \(String(format: "%.1f", debt.normalSleepHours))h sleep need")
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    HStack(spacing: 10) {
                        debtChip(label: "3D", hours: debt.debt3DayHours)
                        debtChip(label: "7D", hours: debt.debt7DayHours)
                        debtChip(label: "14D", hours: debt.debt14DayHours)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(18)
                .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    Label("Sleep Debt", systemImage: "bed.double.fill")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.secondary)
                    Text("Not enough sleep history")
                        .font(.headline)
                    Text("Wear Apple Watch during sleep for at least 3 nights.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(18)
                .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            }
        }
    }

    private func debtChip(label: String, hours: Double) -> some View {
        VStack(spacing: 4) {
            Text(label)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)
            Text(hours < 0.1 ? "0h" : Self.debtText(hours))
                .font(.callout.weight(.semibold))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(Color(.tertiarySystemBackground), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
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

    // MARK: Sleep Consistency (timing-based)

    private var sleepConsistencyCard: some View {
        Group {
            if let c = vm.consistencySummary, c.status != .insufficientData,
               let score = c.consistencyScore {
                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        Label("Sleep Consistency", systemImage: "calendar.badge.clock")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text(c.status.displayTitle)
                            .font(.callout.weight(.semibold))
                            .foregroundStyle(.teal)
                    }

                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text("\(score)")
                            .font(.system(.largeTitle, design: .rounded, weight: .bold))
                        Text("/ 100")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }

                    Divider()

                    HStack {
                        consistencyMetric(title: "Avg bedtime",
                                          value: Self.clock(c.averageBedtimeMinutes),
                                          symbol: "bed.double")
                        Spacer()
                        consistencyMetric(title: "Avg wake",
                                          value: Self.clock(c.averageWakeTimeMinutes),
                                          symbol: "sunrise")
                    }
                    HStack {
                        consistencyMetric(title: "Bedtime range",
                                          value: Self.deviation(c.bedtimeDeviationMinutes),
                                          symbol: "arrow.left.and.right")
                        Spacer()
                        consistencyMetric(title: "Wake range",
                                          value: Self.deviation(c.wakeTimeDeviationMinutes),
                                          symbol: "arrow.left.and.right")
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(18)
                .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    Label("Sleep Consistency", systemImage: "calendar.badge.clock")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.secondary)
                    Text("Not enough timing data")
                        .font(.headline)
                    Text("Need at least 5 nights with sleep start and wake time.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(18)
                .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            }
        }
    }

    private func consistencyMetric(title: String, value: String, symbol: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Label(title, systemImage: symbol)
                .font(.caption2)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.callout.weight(.semibold))
        }
    }

    private static func clock(_ minutesAfterNoon: Int?) -> String {
        guard let m = minutesAfterNoon else { return "--" }
        return SleepAnalysisService.clockString(fromMinutesAfterNoon: m)
    }

    private static func deviation(_ minutes: Int?) -> String {
        guard let m = minutes else { return "--" }
        return "±\(m) min"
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
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    // MARK: Consistency

    private var consistencyCard: some View {
        Group {
            if let avg = vm.averageDurationHours, let today = vm.todayMetrics {
                let diff = today.totalSleepDuration / 3600 - avg
                let diffText = diff >= 0
                    ? "+\(String(format: "%.1f", diff))h vs. avg"
                    : "\(String(format: "%.1f", diff))h vs. avg"
                TappableMetricCard(title: "7-Day Average", value: "\(String(format: "%.1f", avg))h",
                           unit: "sleep", symbol: "chart.xyaxis.line", color: .teal,
                           subtitle: diffText,
                           detail: .sleepConsistency(avgHours: avg, today: today))
            }
        }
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
