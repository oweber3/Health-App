import SwiftUI
import Charts

// MARK: - Trend summary model
//
// A small, reusable summary of a numeric trend series. All statistics ignore
// missing values — callers pass only the valid (non-nil) points. `change` and
// the min/max range are only meaningful with at least two points, so they are
// `nil` for shorter series and the UI hides them.

struct TrendSummary {
    let latest: Double?
    let average: Double?
    let min: Double?
    let max: Double?
    let change: Double?
    let count: Int

    /// Builds a summary from already-validated values in chronological order.
    init(values: [Double]) {
        count = values.count
        latest = values.last
        guard !values.isEmpty else {
            average = nil; min = nil; max = nil; change = nil
            return
        }
        average = values.reduce(0, +) / Double(values.count)
        min = values.min()
        max = values.max()
        change = values.count >= 2 ? (values.last! - values.first!) : nil
    }
}

// MARK: - Value formatting

/// Unit-aware formatting for trend numbers. Each metric has three flavours:
/// `display` (full value with unit, e.g. "56 bpm"), `axis` (short label for the
/// y-axis, e.g. "56" or "8.4k"), `change` (signed, e.g. "-3 bpm"), and a range
/// helper ("54–62", "6h 12m–8h 05m").
enum TrendValueFormat {
    case bpm
    case milliseconds
    case hours          // value is a number of hours
    case minutes        // value is a number of minutes
    case steps
    case calories
    case percent
    case temperatureF
    case respiratoryRate
    case generic(unit: String, decimals: Int)

    // Full value with unit — used in the stats row.
    func display(_ v: Double) -> String {
        switch self {
        case .bpm:             return "\(intStr(v)) bpm"
        case .milliseconds:    return "\(intStr(v)) ms"
        case .hours:           return hm(v)
        case .minutes:         return "\(intStr(v)) min"
        case .steps:           return grouped(v)
        case .calories:        return "\(intStr(v)) kcal"
        case .percent:         return "\(intStr(v))%"
        case .temperatureF:    return String(format: "%.1f°F", v)
        case .respiratoryRate: return String(format: "%.1f br/min", v)
        case .generic(let unit, let d):
            let n = String(format: "%.\(d)f", v)
            return unit.isEmpty ? n : "\(n) \(unit)"
        }
    }

    // Short label for the y-axis (no — or minimal — unit text).
    func axis(_ v: Double) -> String {
        switch self {
        case .bpm, .milliseconds, .minutes, .calories, .percent, .respiratoryRate:
            return intStr(v)
        case .hours:        return "\(intStr(v))h"
        case .steps:        return shortK(v)
        case .temperatureF: return String(format: "%.1f", v)
        case .generic(_, let d): return String(format: "%.\(d)f", v)
        }
    }

    // Signed change value with unit.
    func change(_ v: Double) -> String {
        let sign = v > 0 ? "+" : (v < 0 ? "-" : "")
        let a = abs(v)
        switch self {
        case .bpm:             return "\(sign)\(intStr(a)) bpm"
        case .milliseconds:    return "\(sign)\(intStr(a)) ms"
        case .minutes:         return "\(sign)\(intStr(a)) min"
        case .steps:           return "\(sign)\(grouped(a))"
        case .calories:        return "\(sign)\(intStr(a)) kcal"
        case .percent:         return "\(sign)\(intStr(a))%"
        case .temperatureF:    return "\(sign)\(String(format: "%.1f", a))°F"
        case .respiratoryRate: return "\(sign)\(String(format: "%.1f", a)) br/min"
        case .hours:
            let m = Int((a * 60).rounded())
            if m < 60 { return "\(sign)\(m)m" }
            let h = m / 60, mm = m % 60
            return mm == 0 ? "\(sign)\(h)h" : "\(sign)\(h)h \(mm)m"
        case .generic(let unit, let d):
            let n = String(format: "%.\(d)f", a)
            return unit.isEmpty ? "\(sign)\(n)" : "\(sign)\(n) \(unit)"
        }
    }

    // Compact "min–max" range string for the stats row.
    func range(_ lo: Double, _ hi: Double) -> String {
        "\(rangeComponent(lo))–\(rangeComponent(hi))"
    }

    private func rangeComponent(_ v: Double) -> String {
        switch self {
        case .bpm, .milliseconds, .minutes, .calories, .percent:
            return intStr(v)
        case .steps:           return grouped(v)
        case .hours:           return hmPadded(v)
        case .temperatureF, .respiratoryRate:
            return String(format: "%.1f", v)
        case .generic(_, let d): return String(format: "%.\(d)f", v)
        }
    }

    // MARK: number helpers

    private func intStr(_ v: Double) -> String { "\(Int(v.rounded()))" }

    private func grouped(_ v: Double) -> String { Int(v.rounded()).formatted() }

    private func shortK(_ v: Double) -> String {
        guard abs(v) >= 1000 else { return "\(Int(v.rounded()))" }
        let k = v / 1000
        let s = String(format: "%.1f", k)
        return (s.hasSuffix(".0") ? String(s.dropLast(2)) : s) + "k"
    }

    private func hm(_ hours: Double) -> String {
        let total = Int((hours * 60).rounded())
        let h = total / 60, m = total % 60
        return h == 0 ? "\(m)m" : "\(h)h \(m)m"
    }

    private func hmPadded(_ hours: Double) -> String {
        let total = Int((hours * 60).rounded())
        let h = total / 60, m = total % 60
        return h == 0 ? "\(m)m" : "\(h)h \(String(format: "%02d", m))m"
    }
}

// MARK: - Trend point

struct CompactTrendPoint: Identifiable {
    let id = UUID()
    let date: Date
    let value: Double
}

// MARK: - Compact trend card
//
// A self-contained dark card that makes a 7-day (or similar) trend readable at a
// glance — without tapping into the detail screen. It shows a prominent latest
// value, a 7-day average, the displayed min–max range, a small line/area/bar
// chart with light grid lines, right-aligned y-axis reference labels, a dashed
// average line, and a start-to-end change footer.
//
// Missing data is handled cleanly: an empty series shows "Not enough data" and
// range/change are hidden when there are fewer than two valid points. Wrap this
// in `TappableChartCard` to keep tap-to-detail behaviour.

struct CompactTrendCard: View {
    enum Style { case line, area, bar }

    let title: String
    var systemImage: String? = nil
    var color: Color = .accentColor
    let points: [CompactTrendPoint]
    var format: TrendValueFormat = .generic(unit: "", decimals: 0)
    var style: Style = .line
    var showsChange: Bool = true
    var noDataMessage: String = "Not enough data"
    var chartHeight: CGFloat = 150

    private var values: [Double] { points.map(\.value) }
    private var summary: TrendSummary { TrendSummary(values: values) }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            titleRow

            if points.isEmpty {
                emptyState
            } else {
                statsRow
                if points.count >= 2 {
                    chart
                    if showsChange, let change = summary.change {
                        changeFooter(change)
                    }
                } else {
                    Text("Add another day to see a trend.")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                }
            }
        }
        .cardSurface(cornerRadius: 18, padding: 16)
    }

    // MARK: Title

    private var titleRow: some View {
        HStack(spacing: 8) {
            if let systemImage {
                Image(systemName: systemImage)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(color)
            } else {
                Circle().fill(color).frame(width: 8, height: 8)
            }
            Text(title)
                .font(.subheadline.weight(.semibold))
            Spacer(minLength: 0)
        }
    }

    // MARK: Stats

    private var statsRow: some View {
        HStack(alignment: .top, spacing: 12) {
            if let latest = summary.latest {
                stat("Latest", format.display(latest), emphasized: true)
            }
            if let avg = summary.average {
                stat("Avg", format.display(avg))
            }
            if summary.count >= 2, let lo = summary.min, let hi = summary.max {
                stat("Range", format.range(lo, hi))
            }
        }
    }

    private func stat(_ label: String, _ value: String, emphasized: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
            Text(value)
                .font(emphasized
                      ? .system(.title3, design: .rounded, weight: .semibold)
                      : .subheadline.weight(.medium))
                .foregroundStyle(emphasized ? .primary : .secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: Chart

    private var chart: some View {
        Chart {
            ForEach(points) { p in
                switch style {
                case .bar:
                    BarMark(
                        x: .value("Day", p.date, unit: .day),
                        y: .value("Value", p.value)
                    )
                    .foregroundStyle(color.gradient)
                    .cornerRadius(3)
                case .area:
                    AreaMark(
                        x: .value("Day", p.date, unit: .day),
                        y: .value("Value", p.value)
                    )
                    .foregroundStyle(color.opacity(0.15))
                    .interpolationMethod(.catmullRom)
                    LineMark(
                        x: .value("Day", p.date, unit: .day),
                        y: .value("Value", p.value)
                    )
                    .foregroundStyle(color)
                    .interpolationMethod(.catmullRom)
                case .line:
                    LineMark(
                        x: .value("Day", p.date, unit: .day),
                        y: .value("Value", p.value)
                    )
                    .foregroundStyle(color)
                    .interpolationMethod(.catmullRom)
                    PointMark(
                        x: .value("Day", p.date, unit: .day),
                        y: .value("Value", p.value)
                    )
                    .foregroundStyle(color)
                    .symbolSize(14)
                }
            }

            // Dashed average line — matches the "Avg" stat above.
            if let avg = summary.average {
                RuleMark(y: .value("Average", avg))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 3]))
                    .foregroundStyle(.secondary.opacity(0.45))
            }

            // Small floating label on the latest point (line/area only — bars
            // would crowd the right edge against the y-axis labels).
            if style != .bar, let last = points.last {
                PointMark(
                    x: .value("Day", last.date, unit: .day),
                    y: .value("Value", last.value)
                )
                .foregroundStyle(color)
                .symbolSize(36)
                .annotation(position: .top, spacing: 2) {
                    Text(format.axis(last.value))
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(color)
                }
            }
        }
        .chartYScale(domain: yDomain)
        .chartYAxis {
            AxisMarks(position: .trailing, values: yAxisValues) { value in
                AxisGridLine().foregroundStyle(.secondary.opacity(0.18))
                AxisValueLabel {
                    if let v = value.as(Double.self) {
                        Text(format.axis(v))
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .chartXAxis {
            AxisMarks(values: .automatic(desiredCount: min(points.count, 7))) { value in
                AxisValueLabel(format: .dateTime.weekday(.narrow))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(height: chartHeight)
    }

    // MARK: Change footer

    private func changeFooter(_ change: Double) -> some View {
        Text("Change \(format.change(change)) over \(points.count) days")
            .font(.caption)
            .foregroundStyle(.secondary)
    }

    // MARK: Empty state

    private var emptyState: some View {
        HStack(spacing: 8) {
            Image(systemName: "minus.circle")
                .foregroundStyle(.secondary)
            Text(noDataMessage)
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Spacer(minLength: 0)
        }
    }

    // MARK: Axis math

    /// Visible y-range, padded so the line/bars never sit on a boundary and the
    /// reference labels stay inside the plot. Bars always start at zero.
    private var yDomain: ClosedRange<Double> {
        guard let lo = summary.min, let hi = summary.max else { return 0...1 }
        switch style {
        case .bar:
            return 0...Swift.max(hi * 1.15, 1)
        case .line, .area:
            if lo == hi {
                let pad = Swift.max(abs(lo) * 0.1, 2)
                return (lo - pad * 1.3)...(hi + pad * 1.3)
            }
            let span = hi - lo
            return (lo - span * 0.3)...(hi + span * 0.3)
        }
    }

    /// Three reference labels: min, midpoint, max (or 0 / mid / max for bars).
    /// If the series is flat, the range is expanded so labels differ.
    private var yAxisValues: [Double] {
        guard let lo = summary.min, let hi = summary.max else { return [] }
        switch style {
        case .bar:
            let top = Swift.max(hi, 1)
            return [0, top / 2, top]
        case .line, .area:
            if lo == hi {
                let pad = Swift.max(abs(lo) * 0.1, 2)
                return [lo - pad, lo, lo + pad]
            }
            return [lo, (lo + hi) / 2, hi]
        }
    }
}

// MARK: - Preview

#Preview {
    let today = Date.startOfToday
    func series(_ vals: [Double]) -> [CompactTrendPoint] {
        vals.enumerated().map { i, v in
            CompactTrendPoint(date: Calendar.current.date(byAdding: .day, value: i - vals.count + 1, to: today)!, value: v)
        }
    }
    return ScrollView {
        VStack(spacing: 16) {
            CompactTrendCard(title: "Resting HR — 7 Days", systemImage: "heart.fill", color: .red,
                             points: series([60, 59, 62, 58, 57, 56, 56]),
                             format: .bpm, style: .line)
            CompactTrendCard(title: "HRV — 7 Days", systemImage: "waveform.path.ecg", color: .green,
                             points: series([35, 38, 36, 40, 42, 41, 44]),
                             format: .milliseconds, style: .area)
            CompactTrendCard(title: "Steps — 7 Days", color: .orange,
                             points: series([4900, 7200, 6100, 9400, 7350, 11200, 8420]),
                             format: .steps, style: .bar)
            CompactTrendCard(title: "7-Day Sleep", systemImage: "bed.double.fill", color: .indigo,
                             points: series([6.2, 7.1, 6.8, 8.05, 7.0, 7.6, 7.7]),
                             format: .hours, style: .bar)
            CompactTrendCard(title: "Empty", color: .gray, points: [],
                             noDataMessage: "Not enough data")
        }
        .padding()
    }
    .background(Color(.systemBackground))
    .preferredColorScheme(.dark)
}
