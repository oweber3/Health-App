import SwiftUI
import Charts

// MARK: - Interactive trend chart (shared)
//
// The single Swift Charts implementation behind every metric chart in the app:
// the detail-page trend card (`MetricTrendChartView`), and the Sleep / Heart /
// Activity tab charts. Given a `MetricTrend` it renders the series with
// labeled, unit-aware axes plus a dashed baseline/average rule, and adds
// tap / drag scrubbing: the nearest point is highlighted with a vertical rule
// and an enlarged marker, a floating tooltip shows the day, metric name, exact
// value, and a comparison against the average, and a persistent selected-value
// row sits under the chart. Selection never crashes on empty data or when the
// chart proxy can't resolve a position — those cases simply do nothing.

// MARK: Formatting helpers shared by tooltips, rows, and axes

extension Date {
    /// "Today" or "Mon, Jun 10" — the day label used in tooltips and the
    /// selected-value row.
    var chartDayLabel: String {
        Calendar.current.isDateInToday(self) ? "Today" : longDayString
    }
}

extension MetricTrend {
    /// "Sleep Trend" → "Sleep". Used in tooltips and accessibility text.
    var metricName: String {
        title.hasSuffix(" Trend") ? String(title.dropLast(" Trend".count)) : title
    }

    /// Unit without the leading display space (" bpm" → "bpm").
    var trimmedUnit: String { unit.trimmingCharacters(in: .whitespaces) }

    /// Compact, unit-aware y-axis tick label ("7h", "56 bpm", "8k").
    func axisLabel(_ v: Double) -> String {
        switch valueKind {
        case .hours:
            return "\(Int(v.rounded()))h"
        case .decimal:
            return String(format: "%.1f", v) + (trimmedUnit.isEmpty ? "" : " \(trimmedUnit)")
        case .score:
            return "\(Int(v.rounded()))"
        case .integer:
            if abs(v) >= 10_000 { return "\(Int((v / 1000).rounded()))k" }
            let n = Int(v.rounded()).formatted()
            return trimmedUnit.isEmpty ? n : "\(n) \(trimmedUnit)"
        }
    }

    /// Plain-language comparison of a value against an average, with the
    /// magnitude in the metric's own units (never color-only meaning).
    func comparisonLabel(of value: Double, toAverage average: Double) -> String {
        let delta = value - average
        if abs(delta) < max(abs(average) * 0.02, 0.001) {
            return "Right at the average of \(valueLabel(average))"
        }
        let magnitude: String
        switch valueKind {
        case .hours:   magnitude = (abs(delta) * 3600).hoursAndMinutes
        case .integer: magnitude = Int(abs(delta).rounded()).formatted() + unit
        case .decimal: magnitude = String(format: "%.1f", abs(delta)) + unit
        case .score:   magnitude = String(Int(abs(delta).rounded())) + unit
        }
        return delta > 0 ? "\(magnitude) above average" : "\(magnitude) below average"
    }
}

// MARK: - Tooltip

/// The floating label shown above the selected point/bar: day, metric name,
/// exact value, and how it compares to the average.
struct ChartTooltipView: View {
    let trend: MetricTrend
    let point: MetricTrend.Point
    let average: Double

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("\(point.date.chartDayLabel) • \(trend.metricName): \(trend.valueLabel(point.value))")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.primary)
            Text(trend.comparisonLabel(of: point.value, toAverage: average))
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Color(.tertiarySystemBackground))
                .shadow(color: .black.opacity(0.25), radius: 4, y: 1)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .strokeBorder(trend.color.opacity(0.4))
        )
    }
}

// MARK: - Selected-value row

/// The persistent row under each chart: shows the selected day and exact
/// value, or an instruction when nothing is selected yet.
struct SelectedChartValueView: View {
    let trend: MetricTrend
    let selection: MetricTrend.Point?
    let average: Double

    var body: some View {
        Group {
            if let p = selection {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Selected: \(p.date.chartDayLabel) — \(trend.metricName): \(trend.valueLabel(p.value))")
                        .font(.footnote.weight(.semibold))
                    Text(trend.comparisonLabel(of: p.value, toAverage: average))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            } else {
                Text("Tap or drag on the chart to inspect exact values.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Chart section header (tab pages)

/// A section header that navigates to the metric's detail page. The tab-page
/// charts put navigation here (with a chevron affordance) so taps and drags
/// inside the plot scrub values instead of leaving the screen.
struct ChartSectionHeader: View {
    let title: String
    let detail: MetricDetailContent

    var body: some View {
        NavigationLink {
            MetricDetailView(content: detail)
        } label: {
            HStack(spacing: 6) {
                SectionHeader(title: title)
                Image(systemName: "chevron.right")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
        }
        .buttonStyle(.plain)
        .accessibilityHint("Opens the \(title) details.")
    }
}

// MARK: - Interactive chart

struct InteractiveTrendChart: View {
    let trend: MetricTrend
    var height: CGFloat = 180
    /// When the series has more points than this, the chart scrolls
    /// horizontally (anchored on the most recent days) instead of squeezing
    /// everything into one screen.
    var maxVisiblePoints: Int = 16

    @State private var selection: MetricTrend.Point?
    /// Raw date driven by `.chartXSelection` in the scrollable configuration.
    @State private var scrubbedDate: Date?

    private var points: [MetricTrend.Point] { trend.points }
    private var isScrollable: Bool { points.count > maxVisiblePoints }

    /// The selection re-resolved against the current points by day, so a data
    /// refresh (which re-creates `Point` values) can't leave a stale tooltip.
    private var selectedPoint: MetricTrend.Point? {
        guard let sel = selection else { return nil }
        return points.first { Calendar.current.isDate($0.date, inSameDayAs: sel.date) }
    }

    private var average: Double {
        let v = points.map(\.value)
        return v.isEmpty ? 0 : v.reduce(0, +) / Double(v.count)
    }

    /// Dashed reference rule: the supplied baseline when available, otherwise
    /// the visible average — so the rule always matches the comparison text.
    private var ruleValue: Double? {
        if let b = trend.baseline { return b }
        return points.isEmpty ? nil : average
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if points.isEmpty {
                Text(MetricTrend.notEnoughData)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                chart
                    .frame(height: height)
                    // One VoiceOver element with a meaningful summary, so the
                    // chart is useful without inspecting it visually.
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(trend.metricName) trend chart")
                    .accessibilityValue(accessibilitySummary)
                    .accessibilityHint("Tap or drag across the chart to inspect individual days.")
                SelectedChartValueView(trend: trend, selection: selectedPoint, average: average)
            }
        }
    }

    // MARK: Chart assembly

    @ViewBuilder
    private var chart: some View {
        if isScrollable {
            styledChart
                .chartScrollableAxes(.horizontal)
                .chartXVisibleDomain(length: 86_400 * maxVisiblePoints)
                .chartScrollPosition(initialX: initialScrollDate)
                // In the scrollable configuration Swift Charts' built-in
                // selection handles tap/drag without fighting the scroll
                // gesture; we keep the last non-nil value as the selection.
                .chartXSelection(value: $scrubbedDate)
                .onChange(of: scrubbedDate) { _, newValue in
                    if let date = newValue, let nearest = nearestPoint(to: date) {
                        selection = nearest
                    }
                }
        } else {
            styledChart
                .chartOverlay { proxy in
                    GeometryReader { geo in
                        Rectangle()
                            .fill(Color.clear)
                            .contentShape(Rectangle())
                            .gesture(
                                DragGesture(minimumDistance: 0)
                                    .onChanged { drag in
                                        updateSelection(at: drag.location, proxy: proxy, geo: geo)
                                    }
                            )
                    }
                }
        }
    }

    private var styledChart: some View {
        Chart {
            ForEach(points) { p in
                seriesMarks(p)
            }

            if let rule = ruleValue {
                RuleMark(y: .value("Average", rule))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 3]))
                    .foregroundStyle(.secondary.opacity(0.6))
                    .annotation(position: .top, alignment: .trailing) {
                        Text("\(trend.baseline != nil ? "Baseline" : "Avg") \(trend.valueLabel(rule))")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
            }

            if let sel = selectedPoint {
                RuleMark(x: .value("Selected", sel.date, unit: .day))
                    .foregroundStyle(selectionRuleStyle)
                    .lineStyle(StrokeStyle(lineWidth: 1.5))
                    .annotation(
                        position: .top, spacing: 6,
                        overflowResolution: .init(x: .fit(to: .chart), y: .disabled)
                    ) {
                        ChartTooltipView(trend: trend, point: sel, average: average)
                    }
                if trend.style != .bar {
                    PointMark(
                        x: .value("Day", sel.date, unit: .day),
                        y: .value(trend.metricName, sel.value)
                    )
                    .foregroundStyle(trend.color)
                    .symbolSize(190)
                }
            }
        }
        .chartXAxis {
            AxisMarks(values: .stride(by: .day, count: xAxisStride)) { _ in
                AxisGridLine()
                AxisValueLabel(format: xAxisFormat, centered: trend.style == .bar)
                    .font(.caption2)
            }
        }
        .chartYAxis {
            AxisMarks(position: .trailing, values: .automatic(desiredCount: 4)) { value in
                AxisGridLine()
                AxisValueLabel {
                    if let v = value.as(Double.self) {
                        Text(trend.axisLabel(v))
                            .font(.caption2)
                    }
                }
            }
        }
        .chartYScale(domain: yDomain)
    }

    @ChartContentBuilder
    private func seriesMarks(_ p: MetricTrend.Point) -> some ChartContent {
        let isSelected = selectedPoint?.id == p.id
        switch trend.style {
        case .bar:
            BarMark(
                x: .value("Day", p.date, unit: .day),
                y: .value(trend.metricName, p.value)
            )
            .foregroundStyle(trend.color.gradient)
            .cornerRadius(4)
            // Dim unselected bars while one is selected — the highlight is
            // never the only cue, the tooltip and row carry the exact value.
            .opacity(selectedPoint == nil || isSelected ? 1 : 0.4)
        case .line, .area:
            if trend.style == .area {
                AreaMark(
                    x: .value("Day", p.date, unit: .day),
                    y: .value(trend.metricName, p.value)
                )
                .foregroundStyle(trend.color.opacity(0.15))
                .interpolationMethod(.catmullRom)
            }
            LineMark(
                x: .value("Day", p.date, unit: .day),
                y: .value(trend.metricName, p.value)
            )
            .foregroundStyle(trend.color)
            .interpolationMethod(.catmullRom)
            .lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
            PointMark(
                x: .value("Day", p.date, unit: .day),
                y: .value(trend.metricName, p.value)
            )
            .foregroundStyle(trend.color)
            .symbolSize(36)
        }
    }

    // MARK: Axis / domain helpers

    /// Day labels for short ranges (Mon, Tue…), short dates for long ranges
    /// (Jun 1, Jun 15) — never unlabeled gridlines.
    private var xAxisFormat: Date.FormatStyle {
        points.count <= 14 ? .dateTime.weekday(.abbreviated)
                           : .dateTime.month(.abbreviated).day()
    }

    private var xAxisStride: Int {
        let n = points.count
        if n <= 8 { return 1 }
        if n <= 16 { return 2 }
        if n <= 31 { return 7 }
        return 14
    }

    private var yDomain: ClosedRange<Double> {
        var values = points.map(\.value)
        if let rule = ruleValue { values.append(rule) }
        guard let lo = values.min(), let hi = values.max() else { return 0...1 }
        if trend.style == .bar { return 0...max(hi * 1.18, 1) }
        let span = max(hi - lo, abs(hi) * 0.1, 1)
        let bottom = max(0, lo - span * 0.25)
        let top = hi + span * 0.25
        return bottom...(top > bottom ? top : bottom + 1)
    }

    private var selectionRuleStyle: AnyShapeStyle {
        // For bars the bar highlight + tooltip carry the selection; a rule
        // through the bar would just add noise.
        trend.style == .bar ? AnyShapeStyle(.clear)
                            : AnyShapeStyle(.secondary.opacity(0.5))
    }

    private var initialScrollDate: Date {
        guard let last = points.last?.date else { return Date() }
        return last.addingTimeInterval(-Double(maxVisiblePoints - 1) * 86_400)
    }

    // MARK: Selection

    private func updateSelection(at location: CGPoint, proxy: ChartProxy, geo: GeometryProxy) {
        guard let plotFrame = proxy.plotFrame else { return }
        let xInPlot = location.x - geo[plotFrame].origin.x
        guard let date: Date = proxy.value(atX: xInPlot) else { return }
        if let nearest = nearestPoint(to: date) {
            selection = nearest
        }
    }

    private func nearestPoint(to date: Date) -> MetricTrend.Point? {
        points.min(by: {
            abs($0.date.timeIntervalSince(date)) < abs($1.date.timeIntervalSince(date))
        })
    }

    // MARK: Accessibility

    private var accessibilitySummary: String {
        guard let latest = points.last else { return "No data." }
        var parts = [
            "\(points.count) days.",
            "Average \(trend.valueLabel(average)).",
            "Latest value \(trend.valueLabel(latest.value)) on \(latest.date.longDayString).",
        ]
        if let hi = points.map(\.value).max(), let lo = points.map(\.value).min() {
            parts.append("Highest \(trend.valueLabel(hi)), lowest \(trend.valueLabel(lo)).")
        }
        if let sel = selectedPoint {
            parts.append("Selected \(sel.date.chartDayLabel): \(trend.valueLabel(sel.value)).")
        }
        return parts.joined(separator: " ")
    }
}

#Preview("Bar (sleep, 7d)") {
    InteractiveTrendChart(
        trend: MetricTrend(
            points: MockHealthData.sleepTrends(days: 7).map { .init(date: $0.date, value: $0.durationHours) },
            style: .bar, color: .indigo, baseline: 7.3,
            valueKind: .hours, title: "Sleep Trend", higherIsBetter: true)
    )
    .padding()
    .preferredColorScheme(.dark)
}

#Preview("Area (HRV, 30d scrollable)") {
    InteractiveTrendChart(
        trend: MetricTrend(
            points: MockHealthData.heartTrends(days: 30).compactMap { t in
                t.hrv.map { .init(date: t.date, value: $0) }
            },
            unit: " ms", style: .area, color: .green, baseline: 43,
            valueKind: .integer, title: "HRV Trend", higherIsBetter: true)
    )
    .padding()
    .preferredColorScheme(.dark)
}
