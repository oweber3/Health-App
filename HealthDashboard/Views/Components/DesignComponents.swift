import SwiftUI
import Charts

// MARK: - Shared redesign components
//
// Stage-2 building blocks used by every redesigned screen: trend range
// selection, baseline comparison rows, helped/hurt delta chips, sparklines,
// score bars, stat tiles, callout cards, chart containers, and loading
// placeholders. All of them sit on top of the glass design system in
// DesignSystem.swift so the whole app keeps one visual language.

// MARK: - Trend range

/// The chart history windows offered across the app (7/14/30/90 days).
enum TrendRange: Int, CaseIterable, Identifiable {
    case week     = 7
    case twoWeeks = 14
    case month    = 30
    case quarter  = 90

    var id: Int { rawValue }
    var days: Int { rawValue }

    var shortLabel: String {
        switch self {
        case .week:     return "7D"
        case .twoWeeks: return "14D"
        case .month:    return "30D"
        case .quarter:  return "90D"
        }
    }
}

/// Pill-style segmented control for trend ranges, matching the preview design.
struct RangeSelectorView: View {
    @Binding var selection: TrendRange
    var ranges: [TrendRange] = TrendRange.allCases

    var body: some View {
        HStack(spacing: 6) {
            ForEach(ranges) { range in
                Button {
                    withAnimation(.easeOut(duration: 0.18)) { selection = range }
                } label: {
                    Text(range.shortLabel)
                        .font(.caption.weight(.bold))
                        .foregroundStyle(selection == range ? .primary : .secondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background {
                            if selection == range {
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .fill(.ultraThinMaterial)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                                            .strokeBorder(Theme.cardBorder, lineWidth: 1)
                                    )
                            }
                        }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(4)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color.primary.opacity(0.05))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(Theme.cardBorder, lineWidth: 1)
                )
        )
    }
}

// MARK: - Delta chip

/// A small "Helped +9" / "Hurt -4" / "+10%" chip. `direction` controls color:
/// positive = green (helped / above), negative = red (hurt), neutral = gray.
struct DeltaChip: View {
    enum Direction { case positive, negative, neutral }

    let text: String
    var direction: Direction = .neutral

    private var color: Color {
        switch direction {
        case .positive: return Theme.recoveryGreen
        case .negative: return Theme.bad
        case .neutral:  return Theme.neutral
        }
    }

    var body: some View {
        Text(text)
            .font(.caption2.weight(.bold))
            .foregroundStyle(color)
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(color.opacity(direction == .neutral ? 0.10 : 0.14))
            )
    }
}

/// A small trend arrow + signed text, e.g. "+6 ms vs baseline".
struct TrendIndicator: View {
    let text: String
    /// Whether the change is good for the user (drives the color, since for
    /// some metrics "down" is good — e.g. resting heart rate).
    var isGood: Bool? = nil
    var isUp: Bool = true

    private var color: Color {
        guard let isGood else { return Theme.neutral }
        return isGood ? Theme.recoveryGreen : Theme.bad
    }

    var body: some View {
        HStack(spacing: 3) {
            Image(systemName: isUp ? "arrow.up.right" : "arrow.down.right")
                .font(.caption2.weight(.bold))
            Text(text)
                .font(.caption.weight(.semibold))
        }
        .foregroundStyle(color)
    }
}

// MARK: - Baseline comparison row

/// The shared "driver" row: icon, metric name + impact chip, plain-language
/// detail, and today's value over the baseline value on the right. Used by
/// "Why this score?", "Biggest changes", and baseline lists.
struct BaselineComparisonRow: View {
    let symbol: String
    let color: Color
    let title: String
    let detail: String
    let todayText: String
    let baselineText: String
    var chipText: String? = nil
    var chipDirection: DeltaChip.Direction = .neutral

    var body: some View {
        HStack(spacing: 12) {
            GlowIcon(systemName: symbol, color: color, size: 34)

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(title)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(.primary)
                    if let chipText {
                        DeltaChip(text: chipText, direction: chipDirection)
                    }
                }
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            VStack(alignment: .trailing, spacing: 2) {
                Text(todayText)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.primary)
                    .monospacedDigit()
                Text(baselineText)
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }
}

/// Stacks `BaselineComparisonRow`s inside one glass card with hairline
/// separators, matching the preview's grouped-list look.
struct ComparisonListCard<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        VStack(spacing: 0) {
            content
        }
        .frame(maxWidth: .infinity)
        .glassCardBackground(cornerRadius: Theme.cardRadius)
    }
}

/// Hairline separator between rows in a `ComparisonListCard`.
struct CardRowDivider: View {
    var body: some View {
        Rectangle()
            .fill(Theme.cardBorder.opacity(0.7))
            .frame(height: 1)
            .padding(.leading, 62)
    }
}

// MARK: - Sparkline

/// A compact 7-day mini trend for metric cards: real values, no axes, with an
/// optional dashed baseline. Bars for cumulative metrics, a line for levels.
struct SparklineView: View {
    enum Style { case bars, line }

    let values: [Double]
    var color: Color = Theme.activity
    var style: Style = .line
    var baseline: Double? = nil
    var height: CGFloat = 24

    private struct Point: Identifiable {
        let id: Int
        let value: Double
    }

    private var points: [Point] {
        values.enumerated().map { Point(id: $0.offset, value: $0.element) }
    }

    var body: some View {
        if values.count >= 2 {
            Chart {
                ForEach(points) { p in
                    switch style {
                    case .bars:
                        BarMark(x: .value("Day", p.id), y: .value("Value", p.value))
                            .foregroundStyle(color.opacity(p.id == points.count - 1 ? 1 : 0.55))
                            .cornerRadius(2)
                    case .line:
                        LineMark(x: .value("Day", p.id), y: .value("Value", p.value))
                            .foregroundStyle(color)
                            .lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round))
                            .interpolationMethod(.catmullRom)
                    }
                }
                if style == .line, let last = points.last {
                    PointMark(x: .value("Day", last.id), y: .value("Value", last.value))
                        .foregroundStyle(color)
                        .symbolSize(22)
                }
                if let baseline {
                    RuleMark(y: .value("Baseline", baseline))
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 3]))
                        .foregroundStyle(color.opacity(0.5))
                }
            }
            .chartXAxis(.hidden)
            .chartYAxis(.hidden)
            .chartYScale(domain: yDomain)
            .frame(height: height)
        } else {
            // Not enough history for a trend; keep the layout height stable.
            RoundedRectangle(cornerRadius: 3)
                .fill(Color.primary.opacity(0.06))
                .frame(height: height)
        }
    }

    private var yDomain: ClosedRange<Double> {
        var lo = values.min() ?? 0
        var hi = values.max() ?? 1
        if let baseline {
            lo = Swift.min(lo, baseline)
            hi = Swift.max(hi, baseline)
        }
        if style == .bars { lo = 0 }
        guard hi > lo else { return (lo - 1)...(hi + 1) }
        let pad = (hi - lo) * 0.12
        return (style == .bars ? 0 : lo - pad)...(hi + pad)
    }
}

// MARK: - Score bar

/// A horizontal labeled gauge ("Body Battery   [▒▒▒▒░░]  74/100") used in the
/// Today hero card and detail screens.
struct ScoreBarView: View {
    let label: String
    let score: Int          // 0–100
    var gradient: [Color] = [Theme.recoveryBlue, Theme.recoveryGreen]

    var body: some View {
        HStack(spacing: 12) {
            Text(label)
                .font(.caption.weight(.bold))
                .foregroundStyle(.secondary)
                .frame(width: 92, alignment: .leading)

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.primary.opacity(0.08))
                    Capsule()
                        .fill(LinearGradient(colors: gradient,
                                             startPoint: .leading, endPoint: .trailing))
                        .frame(width: geo.size.width * CGFloat(min(max(score, 0), 100)) / 100)
                }
            }
            .frame(height: 10)

            HStack(spacing: 0) {
                Text("\(score)")
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(.primary)
                    .monospacedDigit()
                Text("/100")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
        }
    }
}

// MARK: - Stat tile

/// Small stat card: uppercase label, large value with unit, short subtitle.
/// Used for grids like sleep consistency / debt / bedtime / wake time.
struct StatTileView: View {
    let label: String
    let value: String
    var unit: String = ""
    var subtitle: String? = nil
    var valueColor: Color? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(label.uppercased())
                .font(.caption2.weight(.bold))
                .tracking(0.8)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)

            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text(value)
                    .font(.system(.title3, design: .rounded, weight: .bold))
                    .foregroundStyle(valueColor.map(AnyShapeStyle.init) ?? AnyShapeStyle(.primary))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                if !unit.isEmpty {
                    Text(unit)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
            }

            if let subtitle {
                Text(subtitle)
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(cornerRadius: Theme.cardRadius, padding: 14)
    }
}

// MARK: - Callout card

/// A tinted explanation card: icon, short uppercase title, and a body of
/// cautious plain-language text. Used for "Recovery-aware guidance",
/// "How to read this", "Not medical advice", and unusual-signal summaries.
struct CalloutCard: View {
    let title: String
    let message: String
    var symbol: String = "info.circle"
    var color: Color = Theme.recoveryBlue
    var showsChevron: Bool = false

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            GlowIcon(systemName: symbol, color: color, size: 34)
            VStack(alignment: .leading, spacing: 4) {
                Text(title.uppercased())
                    .font(.caption2.weight(.bold))
                    .tracking(0.8)
                    .foregroundStyle(color)
                Text(message)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            if showsChevron {
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(.tertiary)
                    .padding(.top, 8)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous)
                .fill(.ultraThinMaterial)
                .overlay(
                    RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous)
                        .fill(LinearGradient(colors: [color.opacity(0.13), .clear],
                                             startPoint: .leading, endPoint: .trailing))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous)
                        .strokeBorder(color.opacity(0.25), lineWidth: 1)
                )
                .shadow(color: color.opacity(0.14), radius: 14, x: 0, y: 8)
        }
    }
}

// MARK: - Chart container

/// Shared chart card chrome: title + unit header, an optional selected-value
/// line ("Thu Jun 11 · 64 ms · baseline 58"), the chart content, and an
/// optional legend/footnote. Keeps every chart in the app visually identical.
struct ChartCard<Content: View, Footer: View>: View {
    let title: String
    var unit: String = ""
    var selectionText: Text? = nil
    @ViewBuilder let content: Content
    @ViewBuilder let footer: Footer

    init(title: String,
         unit: String = "",
         selectionText: Text? = nil,
         @ViewBuilder content: () -> Content,
         @ViewBuilder footer: () -> Footer) {
        self.title = title
        self.unit = unit
        self.selectionText = selectionText
        self.content = content()
        self.footer = footer()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text(title)
                    .font(.subheadline.weight(.bold))
                Spacer(minLength: 0)
                if !unit.isEmpty {
                    Text(unit)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.tertiary)
                }
            }

            if let selectionText {
                selectionText
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            content

            footer
        }
        .glassCard(cornerRadius: Theme.cardRadius, padding: 16)
    }
}

extension ChartCard where Footer == EmptyView {
    init(title: String,
         unit: String = "",
         selectionText: Text? = nil,
         @ViewBuilder content: () -> Content) {
        self.init(title: title, unit: unit, selectionText: selectionText,
                  content: content, footer: { EmptyView() })
    }
}

/// One legend entry under a chart ("— baseline 58", "▮ usual range").
struct ChartLegendItem: View {
    enum Marker { case line, dashedLine, band }

    let marker: Marker
    let text: String
    var color: Color = Theme.activity

    var body: some View {
        HStack(spacing: 5) {
            switch marker {
            case .line:
                Capsule().fill(color).frame(width: 14, height: 3)
            case .dashedLine:
                HStack(spacing: 2) {
                    ForEach(0..<3, id: \.self) { _ in
                        Capsule().fill(color).frame(width: 4, height: 2)
                    }
                }
            case .band:
                RoundedRectangle(cornerRadius: 2)
                    .fill(color.opacity(0.3))
                    .frame(width: 14, height: 8)
            }
            Text(text)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)
        }
    }
}

// MARK: - Selectable daily trend chart

/// One day's value in a selectable trend chart.
struct DailyChartPoint: Identifiable {
    let id = UUID()
    let date: Date
    let value: Double
}

/// The app's standard interactive trend chart card: labeled axes with units,
/// tap/drag day selection with a selected-day readout, an optional dashed
/// personal-baseline line, an optional "usual range" band, and horizontal
/// scrolling for long histories. Sleep, Heart, Activity, and detail screens
/// all use this so charts read identically everywhere.
struct SelectableTrendCard: View {
    enum Style { case bars, line }

    let title: String
    var unit: String = ""
    let points: [DailyChartPoint]
    var style: Style = .line
    var color: Color = Theme.activity
    var format: TrendValueFormat = .generic(unit: "", decimals: 0)
    var baseline: Double? = nil
    var baselineLabel: String? = nil
    var normalRange: ClosedRange<Double>? = nil
    var normalRangeLabel: String? = nil
    var emptyMessage: String = "No data recorded for this range."
    var height: CGFloat = 180

    @State private var selection: Date?

    private var selectedPoint: DailyChartPoint? {
        guard let selection else { return nil }
        let calendar = Calendar.current
        return points.first { calendar.isDate($0.date, inSameDayAs: selection) }
            ?? points.min { abs($0.date.timeIntervalSince(selection)) < abs($1.date.timeIntervalSince(selection)) }
    }

    /// Long ranges scroll horizontally; about a month stays visible at once.
    private var isScrollable: Bool { points.count > 35 }

    var body: some View {
        ChartCard(title: title, unit: unit, selectionText: selectionLine) {
            if points.isEmpty {
                Text(emptyMessage)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, minHeight: 80, alignment: .center)
            } else {
                chart
            }
        } footer: {
            if !points.isEmpty && (baseline != nil || normalRange != nil) {
                HStack(spacing: 12) {
                    if let baseline {
                        ChartLegendItem(marker: .dashedLine,
                                        text: baselineLabel ?? "Baseline \(format.axis(baseline))",
                                        color: color)
                    }
                    if normalRange != nil {
                        ChartLegendItem(marker: .band,
                                        text: normalRangeLabel ?? "Usual range",
                                        color: color)
                    }
                    Spacer(minLength: 0)
                }
            }
        }
    }

    private var selectionLine: Text? {
        guard let p = selectedPoint ?? points.last else { return nil }
        let day = p.date.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day())
        var text = Text("\(day) · ").foregroundColor(.secondary)
            + Text(format.display(p.value)).bold().foregroundColor(.primary)
        if let baseline {
            text = text + Text(" · baseline \(format.axis(baseline))").foregroundColor(.secondary)
        }
        return text
    }

    @ViewBuilder
    private var chart: some View {
        let base = Chart {
            if let normalRange {
                RectangleMark(yStart: .value("Range low", normalRange.lowerBound),
                              yEnd: .value("Range high", normalRange.upperBound))
                    .foregroundStyle(color.opacity(0.09))
            }

            ForEach(points) { p in
                switch style {
                case .bars:
                    BarMark(x: .value("Day", p.date, unit: .day),
                            y: .value("Value", p.value))
                        .foregroundStyle(color.opacity(isSelected(p) ? 1 : 0.65))
                        .cornerRadius(3)
                case .line:
                    LineMark(x: .value("Day", p.date, unit: .day),
                             y: .value("Value", p.value))
                        .foregroundStyle(color)
                        .lineStyle(StrokeStyle(lineWidth: 2.2, lineCap: .round))
                        .interpolationMethod(.catmullRom)
                }
            }

            if style == .line, let p = selectedPoint ?? points.last {
                PointMark(x: .value("Day", p.date, unit: .day),
                          y: .value("Value", p.value))
                    .foregroundStyle(color)
                    .symbolSize(50)
            }

            if let baseline {
                RuleMark(y: .value("Baseline", baseline))
                    .lineStyle(StrokeStyle(lineWidth: 1.2, dash: [5, 4]))
                    .foregroundStyle(color.opacity(0.55))
            }

            if let p = selectedPoint {
                RuleMark(x: .value("Selected", p.date, unit: .day))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 3]))
                    .foregroundStyle(.secondary.opacity(0.4))
            }
        }
        .chartXSelection(value: $selection)
        .chartYScale(domain: yDomain)
        .chartYAxis {
            AxisMarks(position: .trailing, values: .automatic(desiredCount: 4)) { value in
                AxisGridLine().foregroundStyle(.secondary.opacity(0.15))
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
            AxisMarks(values: .automatic(desiredCount: 5)) { _ in
                AxisGridLine().foregroundStyle(.secondary.opacity(0.08))
                AxisValueLabel(format: .dateTime.month(.abbreviated).day())
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(height: height)

        if isScrollable {
            base
                .chartScrollableAxes(.horizontal)
                .chartXVisibleDomain(length: 30 * 24 * 3600)
        } else {
            base
        }
    }

    private func isSelected(_ p: DailyChartPoint) -> Bool {
        guard let s = selectedPoint else { return p.id == points.last?.id }
        return p.id == s.id
    }

    private var yDomain: ClosedRange<Double> {
        var lo = points.map(\.value).min() ?? 0
        var hi = points.map(\.value).max() ?? 1
        if let baseline {
            lo = Swift.min(lo, baseline)
            hi = Swift.max(hi, baseline)
        }
        if let normalRange {
            lo = Swift.min(lo, normalRange.lowerBound)
            hi = Swift.max(hi, normalRange.upperBound)
        }
        if style == .bars { lo = 0 }
        guard hi > lo else { return (lo - 1)...(hi + 1) }
        let pad = (hi - lo) * 0.15
        return (style == .bars ? 0 : lo - pad)...(hi + pad)
    }
}

// MARK: - Loading state

/// A glass placeholder card shown while HealthKit queries are in flight.
struct LoadingCardView: View {
    var message: String = "Reading Apple Health data"
    var height: CGFloat = 120

    var body: some View {
        VStack(spacing: 10) {
            ProgressView()
            Text(message)
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, minHeight: height)
        .glassCardBackground(cornerRadius: Theme.cardRadius)
    }
}

// MARK: - Last updated stamp

/// "Updated today at 9:41 AM" footer line used by hero cards.
struct LastUpdatedLabel: View {
    let date: Date?

    var body: some View {
        if let date {
            HStack(spacing: 5) {
                Image(systemName: "clock")
                    .font(.caption2)
                Text("Updated \(relativeText(for: date))")
                    .font(.caption2.weight(.medium))
            }
            .foregroundStyle(.tertiary)
        }
    }

    private func relativeText(for date: Date) -> String {
        let f = DateFormatter()
        if Calendar.current.isDateInToday(date) {
            f.dateFormat = "'today at' h:mm a"
        } else {
            f.dateFormat = "MMM d, h:mm a"
        }
        return f.string(from: date)
    }
}

// MARK: - Preview

#Preview {
    struct Demo: View {
        @State private var range: TrendRange = .week
        var body: some View {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    RangeSelectorView(selection: $range)

                    ComparisonListCard {
                        BaselineComparisonRow(
                            symbol: "bed.double.fill", color: Theme.sleep,
                            title: "Sleep", detail: "18 min above your baseline of 7h 06m",
                            todayText: "7h 24m", baselineText: "Baseline 7h 06m",
                            chipText: "Helped +9", chipDirection: .positive)
                        CardRowDivider()
                        BaselineComparisonRow(
                            symbol: "flame.fill", color: Theme.energy,
                            title: "Strain", detail: "Yesterday's activity was above your usual load",
                            todayText: "642 kcal", baselineText: "Baseline 560 kcal",
                            chipText: "Hurt -4", chipDirection: .negative)
                    }

                    ScoreBarView(label: "Body Battery", score: 74)
                        .glassCard()

                    HStack(spacing: 12) {
                        StatTileView(label: "Consistency", value: "86", unit: "/100",
                                     subtitle: "Regular schedule this week")
                        StatTileView(label: "Sleep debt", value: "0.6", unit: "h",
                                     subtitle: "vs your 7-day need")
                    }

                    ChartCard(title: "HRV (SDNN)", unit: "ms",
                              selectionText: Text("Thu Jun 11 · 64 ms · baseline 58")) {
                        SparklineView(values: [52, 58, 49, 60, 55, 62, 64],
                                      color: Theme.hrv, baseline: 58, height: 90)
                    } footer: {
                        HStack(spacing: 12) {
                            ChartLegendItem(marker: .dashedLine, text: "Baseline 58", color: Theme.hrv)
                            ChartLegendItem(marker: .band, text: "Usual range", color: Theme.hrv)
                        }
                    }

                    CalloutCard(title: "Not medical advice",
                                message: "This app compares your data with your personal baseline, not medical thresholds.",
                                symbol: "exclamationmark.triangle", color: Theme.warning)

                    LoadingCardView()
                }
                .padding()
            }
            .background(ScreenBackground())
        }
    }
    return Demo().preferredColorScheme(.dark)
}
