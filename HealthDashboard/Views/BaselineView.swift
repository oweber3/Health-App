import SwiftUI
import Charts

// MARK: - BaselineView
//
// The Baseline tab (replaces the old Trends tab). Instead of a plain list of
// charts, it explains today against the user's own 14-day baseline:
//
//   1. "Today vs Normal" summary card with a confidence chip
//   2. "Today's Recommendation" — cautious, non-prescriptive guidance
//   3. One baseline card per metric (today / baseline / difference / meaning)
//      with a compact trend chart; tapping opens the full MetricDetailView,
//      which still provides the 7D–90D interactive trend system.

struct BaselineView: View {
    @StateObject private var vm = BaselineViewModel()
    @AppStorage(AppSettingsKey.cardDensity) private var densityRaw = CardDensity.normal.rawValue

    private var density: CardDensity { CardDensity(rawValue: densityRaw) ?? .normal }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: density.isCompact ? 12 : 16) {
                    Text("Today vs normal")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)

                    if vm.isLoading && vm.baselineCards.isEmpty {
                        ProgressView().frame(maxWidth: .infinity, minHeight: 200)
                    } else {
                        summaryCard
                        recommendationCard
                        if vm.baselineCards.isEmpty {
                            HealthEmptyStateView.baseline
                        }
                        ForEach(vm.baselineCards) { card in
                            TappableChartCard(detail: card.detail) {
                                BaselineCardView(card: card)
                            }
                        }
                    }
                }
                .padding()
                .padding(.bottom, Theme.tabBarClearance)
            }
            .scrollIndicators(.hidden)
            .navigationTitle("Trends")
            .toolbarBackground(.hidden, for: .navigationBar)
        }
        .task { await vm.load() }
    }

    // MARK: Today vs Normal

    private var summaryCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Today vs Normal")
                    .font(.headline)
                Spacer(minLength: 0)
                confidenceChip
            }
            Text(vm.summaryText)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Text(vm.confidence.detail)
                .font(.caption)
                .foregroundStyle(.tertiary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface(cornerRadius: 22, padding: 20)
    }

    private var confidenceColor: Color {
        switch vm.confidence {
        case .high:   return .green
        case .medium: return .orange
        case .low:    return .secondary
        }
    }

    private var confidenceChip: some View {
        Text("\(vm.confidence.displayName) confidence")
            .font(.caption.weight(.semibold))
            .foregroundStyle(confidenceColor)
            .padding(.horizontal, 9)
            .padding(.vertical, 4)
            .background(confidenceColor.opacity(0.15), in: Capsule())
    }

    // MARK: Today's Recommendation

    private var recommendationCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 7) {
                Image(systemName: "lightbulb.fill")
                    .font(.caption)
                    .foregroundStyle(.yellow)
                Text("Today's Recommendation")
                    .font(.headline)
            }
            Text(vm.recommendationTitle)
                .font(.title3.weight(.semibold))
            Text(vm.recommendationDetail)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Text(BaselineViewModel.recommendationCaveat)
                .font(.caption2)
                .foregroundStyle(.tertiary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface(cornerRadius: 22, padding: 20)
    }
}

// MARK: - Baseline card

/// A compact "today vs my normal" card: title row with status and a chevron,
/// today / baseline / difference values, a one-line interpretation, and a
/// small trend chart. The full interactive chart lives on the detail screen.
struct BaselineCardView: View {
    let card: BaselineCardModel

    @AppStorage(AppSettingsKey.cardDensity) private var densityRaw = CardDensity.normal.rawValue
    private var density: CardDensity { CardDensity(rawValue: densityRaw) ?? .normal }

    var body: some View {
        VStack(alignment: .leading, spacing: density.isCompact ? 8 : 12) {
            header
            valuesRow
            Text(card.interpretation)
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            if let trend = card.trend, trend.points.count >= MetricTrend.minPointsForChart {
                CompactTrendChartView(trend: trend)
            } else {
                Text(MetricTrend.notEnoughData)
                    .font(.caption)
                    .foregroundStyle(.tertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            footer
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface(cornerRadius: 18, padding: density.cardPadding)
    }

    private var header: some View {
        HStack(spacing: 8) {
            Image(systemName: card.symbol)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(card.color)
                .frame(width: 28, height: 28)
                .background(card.color.opacity(0.15), in: Circle())
            Text(card.title)
                .font(.subheadline.weight(.semibold))
            Spacer(minLength: 0)
            Text(card.statusText)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(card.statusColor)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(card.statusColor.opacity(0.15), in: Capsule())
            Image(systemName: "chevron.right")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.tertiary)
        }
    }

    private var valuesRow: some View {
        HStack(alignment: .top, spacing: 12) {
            stat("Today", card.todayValue, emphasized: true)
            stat("Baseline", card.baselineValue)
            VStack(alignment: .leading, spacing: 2) {
                Text("Difference")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                Text(card.deltaText)
                    .font(.footnote.weight(.semibold))
                    .fixedSize(horizontal: false, vertical: true)
                if let pct = card.percentText {
                    Text(pct)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func stat(_ label: String, _ value: String, emphasized: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(emphasized ? card.color : .primary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var footer: some View {
        HStack {
            Text(card.confidenceText)
                .font(.caption2)
                .foregroundStyle(.tertiary)
            Spacer(minLength: 0)
            Text("View details")
                .font(.caption2.weight(.medium))
                .foregroundStyle(.tertiary)
        }
    }
}

// MARK: - Compact trend chart

/// A small, non-interactive chart for baseline cards. It reuses the same
/// `MetricTrend` model as the full `MetricTrendChartView` but renders only the
/// last 14 days plus a dashed personal-baseline line, light grid lines, and
/// right-aligned y-axis reference labels. A compact Avg / Range line underneath
/// keeps the numbers readable without tapping. Tapping the surrounding card
/// opens the full interactive chart on the detail screen.
struct CompactTrendChartView: View {
    let trend: MetricTrend

    private var points: [MetricTrend.Point] { Array(trend.points.suffix(14)) }

    private var values: [Double] { points.map(\.value) }
    private var minValue: Double? { values.min() }
    private var maxValue: Double? { values.max() }
    private var average: Double? {
        values.isEmpty ? nil : values.reduce(0, +) / Double(values.count)
    }

    private var yDomain: ClosedRange<Double> {
        var vals = values
        if let b = trend.baseline { vals.append(b) }
        guard let lo = vals.min(), let hi = vals.max() else { return 0...1 }
        if trend.style == .bar { return 0...max(hi * 1.15, 1) }
        let span = max(hi - lo, abs(hi) * 0.1, 1)
        return (max(0, lo - span * 0.2))...(hi + span * 0.2)
    }

    /// Three reference labels: min / midpoint / max (0 / mid / max for bars).
    private var yAxisValues: [Double] {
        guard let lo = minValue, let hi = maxValue else { return [] }
        if trend.style == .bar {
            let top = max(hi, 1)
            return [0, top / 2, top]
        }
        if lo == hi {
            let pad = max(abs(lo) * 0.1, 1)
            return [lo - pad, lo, lo + pad]
        }
        return [lo, (lo + hi) / 2, hi]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Chart {
                ForEach(points) { p in
                    if trend.style == .bar {
                        BarMark(
                            x: .value("Day", p.date, unit: .day),
                            y: .value("Value", p.value)
                        )
                        .foregroundStyle(trend.color.gradient)
                        .cornerRadius(2)
                    } else {
                        if trend.style == .area {
                            AreaMark(
                                x: .value("Day", p.date, unit: .day),
                                y: .value("Value", p.value)
                            )
                            .foregroundStyle(trend.color.opacity(0.15))
                            .interpolationMethod(.catmullRom)
                        }
                        LineMark(
                            x: .value("Day", p.date, unit: .day),
                            y: .value("Value", p.value)
                        )
                        .foregroundStyle(trend.color)
                        .interpolationMethod(.catmullRom)
                    }
                }
                if let baseline = trend.baseline {
                    RuleMark(y: .value("Baseline", baseline))
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 3]))
                        .foregroundStyle(.secondary.opacity(0.5))
                }
            }
            .chartYScale(domain: yDomain)
            .chartXAxis(.hidden)
            .chartYAxis {
                AxisMarks(position: .trailing, values: yAxisValues) { value in
                    AxisGridLine().foregroundStyle(.secondary.opacity(0.18))
                    AxisValueLabel {
                        if let v = value.as(Double.self) {
                            Text(trend.axisLabel(v))
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
            .frame(height: 64)
            .accessibilityLabel("\(trend.title), last \(points.count) days")

            if let avg = average, let lo = minValue, let hi = maxValue, points.count >= 2 {
                Text("Avg \(trend.valueLabel(avg))  ·  Range \(trend.valueLabel(lo))–\(trend.valueLabel(hi))")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
        }
    }
}

#Preview {
    BaselineView()
        .preferredColorScheme(.dark)
}
