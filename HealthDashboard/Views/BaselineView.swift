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

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("Today vs normal")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)

                    if vm.isLoading && vm.baselineCards.isEmpty {
                        ProgressView().frame(maxWidth: .infinity, minHeight: 200)
                    } else {
                        summaryCard
                        recommendationCard
                        ForEach(vm.baselineCards) { card in
                            TappableChartCard(detail: card.detail) {
                                BaselineCardView(card: card)
                            }
                        }
                    }
                }
                .padding()
            }
            .background(Color(.systemBackground))
            .navigationTitle("Baseline")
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

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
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
        .cardSurface(cornerRadius: 18, padding: 16)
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
/// last 14 days plus a dashed personal-baseline line. Tapping the surrounding
/// card opens the full interactive chart on the detail screen.
struct CompactTrendChartView: View {
    let trend: MetricTrend

    private var points: [MetricTrend.Point] { Array(trend.points.suffix(14)) }

    private var yDomain: ClosedRange<Double> {
        var values = points.map(\.value)
        if let b = trend.baseline { values.append(b) }
        guard let lo = values.min(), let hi = values.max() else { return 0...1 }
        if trend.style == .bar { return 0...max(hi * 1.15, 1) }
        let span = max(hi - lo, abs(hi) * 0.1, 1)
        return (max(0, lo - span * 0.2))...(hi + span * 0.2)
    }

    var body: some View {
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
        .chartYAxis(.hidden)
        .frame(height: 56)
        // The sparkline is a preview only — the surrounding card already shows
        // today / baseline / difference as text, and tapping the card opens
        // the fully interactive chart. Give VoiceOver the same summary.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(trend.metricName) trend preview, last \(points.count) days")
        .accessibilityValue(accessibilitySummary)
        .accessibilityHint("Tap the card to open the full interactive chart.")
    }

    private var accessibilitySummary: String {
        guard let latest = points.last else { return "No data." }
        var parts = ["Latest \(trend.valueLabel(latest.value)) on \(latest.date.longDayString)."]
        if let b = trend.baseline {
            parts.append("Baseline \(trend.valueLabel(b)).")
        }
        return parts.joined(separator: " ")
    }
}

#Preview {
    BaselineView()
        .preferredColorScheme(.dark)
}
