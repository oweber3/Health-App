import SwiftUI
import Charts

// MARK: - Reusable Metric Detail System
//
// A single, data-driven detail-screen system used across every tab. Tapping a
// card / tile / chart / insight anywhere in the app pushes a `MetricDetailView`
// built from a `MetricDetailContent`. The static, descriptive copy (what a
// metric means, how to improve it) lives on `HealthMetricType`; the live values
// (today's number, status, trend, source date) are supplied per call site
// through the factory helpers at the bottom of this file.
//
// ── SAFETY NOTE ─────────────────────────────────────────────────────────────
// Nothing here is a medical diagnosis. All copy is intentionally cautious and
// describes personal-trend estimates only.
// ────────────────────────────────────────────────────────────────────────────

// MARK: - Metric type (static descriptive content)

/// Every kind of detail screen the app can show. Carries the title, icon,
/// accent color, plain-language explanation, default interpretation, and
/// practical improvement guidance for that metric.
enum HealthMetricType {
    // Recovery / status
    case recovery, bodyBattery, fatigue, strain, illnessSignal
    // Sleep
    case sleep, sleepScore, sleepConsistency
    case deepSleep, remSleep, coreSleep, awakeTime
    // Heart
    case restingHeartRate, hrv, averageHeartRate, walkingHeartRate
    // Activity
    case steps, activeEnergy, exerciseMinutes, standHours, activityLoad
    case workout
    // Generic readiness insight
    case readinessInsight

    var title: String {
        switch self {
        case .recovery:         return "Recovery"
        case .bodyBattery:      return "Body Battery"
        case .fatigue:          return "Fatigue"
        case .strain:           return "Strain"
        case .illnessSignal:    return "Possible Illness Signal"
        case .sleep:            return "Sleep"
        case .sleepScore:       return "Sleep Score"
        case .sleepConsistency: return "Sleep Consistency"
        case .deepSleep:        return "Deep Sleep"
        case .remSleep:         return "REM Sleep"
        case .coreSleep:        return "Core Sleep"
        case .awakeTime:        return "Awake Time"
        case .restingHeartRate: return "Resting Heart Rate"
        case .hrv:              return "Heart Rate Variability"
        case .averageHeartRate: return "Average Heart Rate"
        case .walkingHeartRate: return "Walking Heart Rate"
        case .steps:            return "Steps"
        case .activeEnergy:     return "Active Energy"
        case .exerciseMinutes:  return "Exercise Minutes"
        case .standHours:       return "Stand Hours"
        case .activityLoad:     return "Activity Load"
        case .workout:          return "Workout"
        case .readinessInsight: return "Readiness Insight"
        }
    }

    var symbolName: String {
        switch self {
        case .recovery:         return "heart.circle.fill"
        case .bodyBattery:      return "bolt.fill"
        case .fatigue:          return "battery.25"
        case .strain:           return "flame.fill"
        case .illnessSignal:    return "waveform.path.ecg"
        case .sleep:            return "bed.double.fill"
        case .sleepScore:       return "moon.stars.fill"
        case .sleepConsistency: return "clock.arrow.circlepath"
        case .deepSleep:        return "zzz"
        case .remSleep:         return "eye.fill"
        case .coreSleep:        return "moon.fill"
        case .awakeTime:        return "sun.max.fill"
        case .restingHeartRate: return "heart.fill"
        case .hrv:              return "waveform.path.ecg"
        case .averageHeartRate: return "waveform.path"
        case .walkingHeartRate: return "figure.walk.circle"
        case .steps:            return "figure.walk"
        case .activeEnergy:     return "flame.fill"
        case .exerciseMinutes:  return "figure.run"
        case .standHours:       return "figure.stand"
        case .activityLoad:     return "gauge.medium"
        case .workout:          return "figure.mixed.cardio"
        case .readinessInsight: return "lightbulb.fill"
        }
    }

    var accent: Color {
        switch self {
        case .recovery:         return .green
        case .bodyBattery:      return .teal
        case .fatigue:          return .orange
        case .strain:           return .orange
        case .illnessSignal:    return .red
        case .sleep:            return .indigo
        case .sleepScore:       return .indigo
        case .sleepConsistency: return .teal
        case .deepSleep:        return .indigo
        case .remSleep:         return .purple
        case .coreSleep:        return .blue
        case .awakeTime:        return .yellow
        case .restingHeartRate: return .pink
        case .hrv:              return .green
        case .averageHeartRate: return .pink
        case .walkingHeartRate: return .teal
        case .steps:            return .orange
        case .activeEnergy:     return .pink
        case .exerciseMinutes:  return .green
        case .standHours:       return .teal
        case .activityLoad:     return .teal
        case .workout:          return .orange
        case .readinessInsight: return .blue
        }
    }

    /// "What this metric means."
    var explanation: String {
        switch self {
        case .recovery:
            return "Recovery is an overall estimate of how recovered and ready your body looks today. It combines your sleep, resting heart rate, HRV, recent activity load, strain, and any possible illness signals into a single 0–100 score, compared against your own personal baseline."
        case .bodyBattery:
            return "Body Battery estimates how much energy you have available right now. It goes up with good sleep and recovery (higher HRV) and goes down with strain and activity. Think of it as a rough fuel gauge for the day."
        case .fatigue:
            return "Fatigue estimates how tired your data looks today. It rises when sleep is short, HRV is low, resting heart rate is elevated, or recent activity load has been high relative to your usual baseline."
        case .strain:
            return "Strain estimates the physical load placed on your body today from activity — steps, active energy, exercise minutes, and workouts — compared with your typical day."
        case .illnessSignal:
            return "A possible illness signal appears when several metrics drift outside your usual baseline at the same time (for example resting heart rate up while HRV is down). It is a wellness signal only — not a diagnosis."
        case .sleep:
            return "Sleep shows how long you actually slept last night, how long you were in bed, your sleep efficiency, and the breakdown of your sleep stages. Consistent, sufficient sleep is the single biggest driver of recovery."
        case .sleepScore:
            return "Sleep Score (0–100) summarizes the quality of last night's sleep. It is based on total sleep duration, bedtime consistency, time spent awake, and the balance of your deep, REM, and core sleep stages."
        case .sleepConsistency:
            return "Sleep consistency compares last night's duration and timing against your recent 7-day average. Going to bed and waking at similar times each day helps stabilize your recovery."
        case .deepSleep:
            return "Deep sleep (slow-wave sleep) is when the body does most of its physical repair — muscle recovery, immune support, and hormone regulation. It usually makes up roughly 13–23% of a night."
        case .remSleep:
            return "REM sleep supports memory, learning, and mood regulation. It usually makes up roughly 20–25% of a night and tends to increase toward morning."
        case .coreSleep:
            return "Core (light) sleep is the largest portion of the night and acts as the bridge between deeper stages. It still plays an important role in recovery and memory."
        case .awakeTime:
            return "Awake time is the time you spent awake after first falling asleep. A small amount is completely normal; a lot of awake time can lower sleep efficiency and your sleep score."
        case .restingHeartRate:
            return "Resting heart rate is your heart rate at complete rest, usually measured overnight. A lower resting heart rate generally reflects good fitness and recovery."
        case .hrv:
            return "Heart rate variability (HRV) measures the small beat-to-beat variation in your heart rhythm. Higher HRV usually suggests better recovery and a relaxed nervous system, while lower HRV can suggest stress or fatigue."
        case .averageHeartRate:
            return "Average heart rate is your mean heart rate across the day, including movement and activity. It naturally rises with exertion, stress, and caffeine."
        case .walkingHeartRate:
            return "Walking heart rate is your average heart rate while walking at a normal pace. Over time, a lower walking heart rate at the same effort can indicate improving fitness."
        case .steps:
            return "Steps count how much you've moved on foot today. Regular steps support cardiovascular health, recovery, and a stable mood."
        case .activeEnergy:
            return "Active energy is the calories you've burned through movement and exercise today, on top of your baseline resting metabolism."
        case .exerciseMinutes:
            return "Exercise minutes count the time spent at a brisk-walk intensity or above. They contribute to your activity load and overall fitness."
        case .standHours:
            return "Stand hours count how many hours today you stood up and moved for at least a minute. Breaking up long sitting periods supports circulation and energy."
        case .activityLoad:
            return "Activity load is a qualitative estimate of how demanding your recent movement has been, drawn from active energy, exercise minutes, and steps. High load is factored into recovery and strain."
        case .workout:
            return "A summary of a single workout — its type, duration, and the active energy burned during the session."
        case .readinessInsight:
            return "Readiness insights highlight the factors most affecting how ready you look today, based on how your recent metrics compare with your personal baseline."
        }
    }

    /// Default "why today's value may be good/bad/high/low" — overridable per call site.
    var defaultInterpretation: String {
        switch self {
        case .recovery:
            return "Higher recovery means your body looks more ready for strain today. Lower recovery suggests prioritizing rest, easier training, and good sleep tonight."
        case .bodyBattery:
            return "A higher value means more energy available; a lower value suggests pacing yourself and recharging with rest and sleep."
        case .fatigue:
            return "Lower fatigue is better. Higher fatigue suggests your body is carrying load — consider an easier day."
        case .strain:
            return "Moderate strain is healthy. Very high strain repeated day after day without recovery can hold back your progress."
        case .illnessSignal:
            return "A higher signal simply means today's data sits further from your usual baseline. It is not a diagnosis. If you feel unwell, rest and consider speaking with a healthcare professional."
        case .sleep:
            return "Most adults do best with about 7–9 hours. Sleeping well below your own average is a good reason to wind down earlier tonight."
        case .sleepScore:
            return "A higher score reflects longer, more consistent, less interrupted sleep with a healthy stage balance."
        case .sleepConsistency:
            return "Staying close to your average duration and bedtime supports steadier recovery. Large swings can leave you feeling off."
        case .deepSleep, .remSleep, .coreSleep:
            return "Stage amounts vary night to night. Look at the trend over time rather than any single night."
        case .awakeTime:
            return "A little awake time is normal. A lot can mean a disrupted night — caffeine, alcohol, late screens, or a warm room can all contribute."
        case .restingHeartRate:
            return "A resting heart rate elevated above your baseline can reflect poor recovery, stress, illness, alcohol, dehydration, or hard training. Lower than usual is generally a good sign."
        case .hrv:
            return "HRV above your baseline usually reflects good recovery. HRV well below baseline can reflect stress, fatigue, illness, alcohol, or insufficient sleep."
        case .averageHeartRate:
            return "A higher average can reflect a more active or more stressful day. Compare it with how hard you actually worked."
        case .walkingHeartRate:
            return "At a steady pace, a lower walking heart rate over time often signals improving fitness."
        case .steps:
            return "More steps generally support recovery and mood. Very high steps on top of hard training adds to your load."
        case .activeEnergy:
            return "Higher active energy means a more demanding day, which adds to strain and lowers tomorrow's recovery if you don't rest."
        case .exerciseMinutes:
            return "Regular exercise minutes build fitness. Balance hard days with easier ones so you keep recovering."
        case .standHours:
            return "Aim to stand and move most hours of the day. Long unbroken sitting can leave you feeling sluggish."
        case .activityLoad:
            return "Light to moderate load is sustainable. Sustained high load without recovery can lower readiness."
        case .workout:
            return "Use your workouts alongside recovery — stacking hard sessions on low-recovery days increases fatigue."
        case .readinessInsight:
            return "Insights summarize where today sits relative to your baseline so you can decide how hard to push."
        }
    }

    /// Short, practical "how to improve" guidance.
    var improvementTips: [String] {
        switch self {
        case .recovery:
            return ["Protect 7–9 hours of sleep on a consistent schedule.",
                    "Balance hard training days with easier recovery days.",
                    "Limit alcohol and late caffeine; stay hydrated."]
        case .bodyBattery:
            return ["Bank good sleep — it's the biggest recharge.",
                    "Take short breaks and walks instead of long pushes.",
                    "Avoid heavy strain when the battery is already low."]
        case .fatigue:
            return ["Prioritize an early, consistent bedtime.",
                    "Keep an easy or rest day when fatigue is high.",
                    "Manage stress with light movement and downtime."]
        case .strain:
            return ["Follow harder days with lighter ones.",
                    "Fuel and hydrate around demanding sessions.",
                    "Let recovery guide how hard you go."]
        case .illnessSignal:
            return ["Rest and keep activity easy until you feel normal.",
                    "Hydrate, eat well, and sleep extra if you can.",
                    "If symptoms appear, contact a healthcare professional."]
        case .sleep, .sleepScore, .sleepConsistency:
            return ["Keep a consistent bed and wake time, even on weekends.",
                    "Wind down with dim light and no screens before bed.",
                    "Avoid late caffeine, alcohol, and large meals."]
        case .deepSleep:
            return ["Keep the room cool and dark.",
                    "Get daytime movement and sunlight.",
                    "Avoid alcohol, which suppresses deep sleep."]
        case .remSleep:
            return ["Allow enough total sleep — REM is heaviest near morning.",
                    "Keep a steady wake time.",
                    "Limit alcohol, which reduces REM."]
        case .coreSleep:
            return ["Aim for sufficient total time in bed.",
                    "Reduce nighttime disruptions and noise."]
        case .awakeTime:
            return ["Keep the bedroom cool, dark, and quiet.",
                    "Avoid late caffeine and alcohol.",
                    "Get up at a consistent time each morning."]
        case .restingHeartRate:
            return ["Prioritize sleep and hydration.",
                    "Limit alcohol and late caffeine.",
                    "Build easy aerobic fitness over time."]
        case .hrv:
            return ["Protect consistent, sufficient sleep.",
                    "Manage stress with breathing or light movement.",
                    "Limit alcohol and overtraining."]
        case .averageHeartRate:
            return ["Build aerobic base with easy cardio.",
                    "Manage stress and caffeine intake.",
                    "Stay hydrated."]
        case .walkingHeartRate:
            return ["Keep up regular easy-paced walks.",
                    "Build aerobic fitness gradually.",
                    "Stay hydrated and well-rested."]
        case .steps:
            return ["Take short walks through the day.",
                    "Use stairs and walking meetings when you can.",
                    "Set a realistic daily target and build up."]
        case .activeEnergy:
            return ["Add movement you enjoy and can sustain.",
                    "Mix easy and harder days.",
                    "Recover well after demanding days."]
        case .exerciseMinutes:
            return ["Aim for regular brisk activity most days.",
                    "Increase gradually to avoid overload.",
                    "Pair effort with good recovery."]
        case .standHours:
            return ["Stand and move for a minute each hour.",
                    "Take walking breaks during long sitting.",
                    "Set hourly stand reminders."]
        case .activityLoad:
            return ["Alternate higher and lower load days.",
                    "Let recovery scores guide intensity.",
                    "Refuel and hydrate after hard days."]
        case .workout:
            return ["Schedule hard sessions on higher-recovery days.",
                    "Warm up, cool down, and refuel.",
                    "Build volume gradually."]
        case .readinessInsight:
            return ["Use insights to decide how hard to push today.",
                    "Address the biggest factor first — usually sleep."]
        }
    }
}

// MARK: - Trend data

/// A trend series for the detail screen's trend card. Each point carries a real
/// `date` (used for day labels and date math), a numeric `value`, and an
/// optional per-day `status`. The card renders this through `MetricTrendChartView`,
/// which adds a range selector, horizontal scrolling, selection, and summary
/// stats. An empty / too-short `points` array renders the "not enough data"
/// message instead of a chart.
struct MetricTrend {
    enum Style { case bar, line, area }

    /// How a raw value should be rendered as display text (and which units apply).
    enum ValueKind {
        case hours      // value is a number of hours → "7h 22m"
        case integer    // "8,241"
        case decimal    // "44.2"
        case score      // "78"
    }

    struct Point: Identifiable {
        let id = UUID()
        let date: Date
        let value: Double
        var status: String? = nil
    }

    var points: [Point]
    var unit: String
    var style: Style
    var color: Color
    var baseline: Double?
    var valueKind: ValueKind
    /// Title shown above the chart, e.g. "Sleep Trend".
    var title: String
    /// Direction for the plain-language interpretation: `true` higher-is-better
    /// (HRV, sleep), `false` lower-is-better (resting HR), `nil` neutral (steps).
    var higherIsBetter: Bool?

    init(points: [Point], unit: String = "", style: Style = .bar,
         color: Color = .blue, baseline: Double? = nil,
         valueKind: ValueKind = .integer, title: String = "Trend",
         higherIsBetter: Bool? = nil) {
        self.points = points
        self.unit = unit
        self.style = style
        self.color = color
        self.baseline = baseline
        self.valueKind = valueKind
        self.title = title
        self.higherIsBetter = higherIsBetter
    }

    /// Minimum points before we draw a chart rather than the empty-state copy.
    static let minPointsForChart = 3

    static let notEnoughData = "Not enough trend data yet. Keep wearing your device so the app can build a longer history."

    /// Formats a raw value as a short, unit-aware string (e.g. "7h 22m", "56 bpm").
    func valueLabel(_ v: Double) -> String {
        switch valueKind {
        case .hours:   return (v * 3600).hoursAndMinutes
        case .integer: return Int(v.rounded()).formatted() + unit
        case .decimal: return String(format: "%.1f", v) + unit
        case .score:   return String(Int(v.rounded())) + unit
        }
    }

    /// Very short, unit-light label for y-axis reference marks (e.g. "7h", "58", "8.4k").
    func axisLabel(_ v: Double) -> String {
        switch valueKind {
        case .hours:   return "\(Int(v.rounded()))h"
        case .score:   return "\(Int(v.rounded()))"
        case .decimal: return String(format: "%.0f", v)
        case .integer:
            if abs(v) >= 1000 {
                let s = String(format: "%.1f", v / 1000)
                return (s.hasSuffix(".0") ? String(s.dropLast(2)) : s) + "k"
            }
            return "\(Int(v.rounded()))"
        }
    }
}

// MARK: - Detail content (resolved, per-screen model)

/// The fully resolved content for one detail screen. Static copy comes from
/// `type`; everything else is provided by the call-site factories below.
struct MetricDetailContent {
    let type: HealthMetricType
    var value: String
    var unit: String = ""
    var status: String? = nil
    var statusColor: Color = .secondary
    /// Overrides `type.defaultInterpretation` when non-nil.
    var interpretation: String? = nil
    /// Extra header rows shown under the value (e.g. "In bed — 7h 48m").
    var detailRows: [DetailRow] = []
    var trend: MetricTrend? = nil
    var sourceName: String? = nil
    var sourceDate: Date? = nil

    struct DetailRow: Identifiable {
        let id = UUID()
        let label: String
        let value: String
    }

    var resolvedInterpretation: String { interpretation ?? type.defaultInterpretation }
}

// MARK: - Detail screen

struct MetricDetailView: View {
    let content: MetricDetailContent

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                headerCard
                explanationCard
                trendCard
                interpretationCard
                improveCard
                if content.sourceName != nil || content.sourceDate != nil {
                    sourceCard
                }
            }
            .padding()
        }
        .background(Color(.systemBackground))
        .navigationTitle(content.type.title)
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: Header

    private var headerCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                Image(systemName: content.type.symbolName)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(content.type.accent)
                    .frame(width: 38, height: 38)
                    .background(content.type.accent.opacity(0.15), in: Circle())
                Text(content.type.title)
                    .font(.headline)
                Spacer(minLength: 0)
                if let status = content.status {
                    Text(status)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(content.statusColor)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(content.statusColor.opacity(0.15), in: Capsule())
                }
            }

            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(content.value)
                    .font(.system(size: 40, weight: .bold, design: .rounded))
                if !content.unit.isEmpty {
                    Text(content.unit)
                        .font(.title3)
                        .foregroundStyle(.secondary)
                }
            }

            if !content.detailRows.isEmpty {
                Divider()
                VStack(spacing: 8) {
                    ForEach(content.detailRows) { row in
                        HStack {
                            Text(row.label)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                            Spacer()
                            Text(row.value)
                                .font(.subheadline.weight(.medium))
                        }
                    }
                }
            }
        }
        .cardSurface(cornerRadius: 22, padding: 20)
    }

    // MARK: Explanation

    private var explanationCard: some View {
        DetailSection(title: "What it means") {
            Text(content.type.explanation)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: Trend

    @ViewBuilder
    private var trendCard: some View {
        if let trend = content.trend, trend.points.count >= MetricTrend.minPointsForChart {
            // The whole improved trend card (title, range selector, scrollable
            // chart, selected day, summary, interpretation) lives in the reusable
            // MetricTrendChartView so every detail page shares one implementation.
            MetricTrendChartView(trend: trend)
        } else {
            DetailSection(title: "Trend") {
                Text(MetricTrend.notEnoughData)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    // MARK: Interpretation

    private var interpretationCard: some View {
        DetailSection(title: "Why this reading") {
            Text(content.resolvedInterpretation)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: Improve

    private var improveCard: some View {
        DetailSection(title: "How to improve") {
            VStack(alignment: .leading, spacing: 10) {
                ForEach(Array(content.type.improvementTips.enumerated()), id: \.offset) { _, tip in
                    HStack(alignment: .top, spacing: 8) {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.caption)
                            .foregroundStyle(content.type.accent)
                            .padding(.top, 2)
                        Text(tip)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
    }

    // MARK: Source

    private var sourceCard: some View {
        DetailSection(title: "Source") {
            VStack(alignment: .leading, spacing: 6) {
                if let name = content.sourceName {
                    HStack {
                        Text("From")
                            .font(.subheadline).foregroundStyle(.secondary)
                        Spacer()
                        Text(name).font(.subheadline.weight(.medium))
                    }
                }
                if let date = content.sourceDate {
                    HStack {
                        Text("Updated")
                            .font(.subheadline).foregroundStyle(.secondary)
                        Spacer()
                        Text(date.shortDayString).font(.subheadline.weight(.medium))
                    }
                }
            }
        }
    }
}

/// Standard titled section card used throughout the detail screen.
private struct DetailSection<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
            content
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .cardSurface(cornerRadius: 18, padding: 18)
    }
}

// MARK: - Reusable trend chart card
//
// The improved Trend section used on every metric detail page. Given a
// `MetricTrend` (a dated value series) it renders, in order:
//   1. Trend title + the selected range
//   2. A segmented range selector (7D / 14D / 30D / 90D, only those the data supports)
//   3. A horizontally scrollable, tappable chart (bars or line/area + dots)
//   4. Selected-day details (date, value, comparison to the average)
//   5. A summary stats grid (average, best, lowest, change vs previous, days)
//   6. A short, plain-language trend interpretation
// A text summary is always present for accessibility / VoiceOver, so the card
// is useful even when the chart itself can't be inspected visually.

/// A simple horizontal line, used for the dashed average/baseline overlay.
private struct HLine: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: 0, y: rect.midY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        return p
    }
}

struct MetricTrendChartView: View {
    let trend: MetricTrend

    @State private var rangeDays: Int
    @State private var selectedID: UUID?

    init(trend: MetricTrend) {
        self.trend = trend
        _rangeDays = State(initialValue: 7)
    }

    // Layout constants (kept consistent with the app's calm, spaced cards).
    private let colWidth:   CGFloat = 48
    private let plotHeight: CGFloat = 150
    private let labelZone:  CGFloat = 20

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            header
            rangeSelector
            chartScroller
            Divider()
            selectedDetail
            summaryGrid
            interpretation
        }
        .cardSurface(cornerRadius: 18, padding: 18)
    }

    // MARK: Derived data

    private var visiblePoints: [MetricTrend.Point] {
        Array(trend.points.suffix(rangeDays))
    }

    /// Ranges offered as buttons, limited to what the underlying data supports.
    private var availableRanges: [Int] {
        let n = trend.points.count
        var r = [7]
        if n >= 10 { r.append(14) }
        if n >= 16 { r.append(30) }
        if n >= 45 { r.append(90) }
        return r
    }

    private var selectedPoint: MetricTrend.Point? {
        if let id = selectedID, let p = visiblePoints.first(where: { $0.id == id }) { return p }
        return visiblePoints.last
    }

    private var average: Double {
        let v = visiblePoints.map(\.value)
        return v.isEmpty ? 0 : v.reduce(0, +) / Double(v.count)
    }

    private var best:  Double { visiblePoints.map(\.value).max() ?? 0 }
    private var lowest: Double { visiblePoints.map(\.value).min() ?? 0 }

    /// Average of the equal-length window immediately before the visible one.
    private var previousAverage: Double? {
        let count = visiblePoints.count
        let prior = trend.points.dropLast(count).suffix(count)
        guard prior.count == count, count > 0 else { return nil }
        return prior.map(\.value).reduce(0, +) / Double(count)
    }

    private func domain(_ pts: [MetricTrend.Point]) -> (lo: Double, hi: Double) {
        let values = pts.map(\.value)
        var lo = values.min() ?? 0
        var hi = values.max() ?? 1
        switch trend.style {
        case .bar:
            lo = 0
            hi = max(hi * 1.18, 1)
        case .line, .area:
            let span = max(hi - lo, abs(hi) * 0.1, 1)
            lo = max(0, lo - span * 0.25)
            hi = hi + span * 0.25
        }
        if hi <= lo { hi = lo + 1 }
        return (lo, hi)
    }

    private func frac(_ v: Double, _ dom: (lo: Double, hi: Double)) -> CGFloat {
        CGFloat((v - dom.lo) / (dom.hi - dom.lo))
    }

    // MARK: Header

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            HStack(spacing: 7) {
                Circle().fill(trend.color).frame(width: 8, height: 8)
                Text(trend.title)
                    .font(.subheadline.weight(.semibold))
            }
            Spacer(minLength: 0)
            Text("\(rangeDays)D")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
        }
    }

    // MARK: Range selector

    private var rangeSelector: some View {
        HStack(spacing: 6) {
            ForEach(availableRanges, id: \.self) { r in
                let on = r == rangeDays
                Button {
                    rangeDays = r
                    selectedID = nil   // re-anchor selection to the latest visible day
                } label: {
                    Text("\(r)D")
                        .font(.caption.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 7)
                        .background(
                            on ? trend.color.opacity(0.22) : Color(.tertiarySystemBackground),
                            in: Capsule()
                        )
                        .foregroundStyle(on ? trend.color : .secondary)
                }
                .buttonStyle(.plain)
            }
        }
    }

    // MARK: Chart

    private var chartScroller: some View {
        let pts = visiblePoints
        let dom = domain(pts)
        let contentWidth = CGFloat(pts.count) * colWidth
        return ScrollView(.horizontal, showsIndicators: false) {
            VStack(spacing: 6) {
                plot(pts, dom: dom)
                    .frame(width: contentWidth, height: plotHeight + labelZone, alignment: .bottomLeading)
                labelsRow(pts)
                    .frame(width: contentWidth, alignment: .leading)
            }
            .padding(.vertical, 4)
        }
        .defaultScrollAnchor(.trailing)   // start on the most recent days
        // One VoiceOver element summarizing the series, so the chart is usable
        // without inspecting it visually.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilitySummary)
    }

    @ViewBuilder
    private func plot(_ pts: [MetricTrend.Point], dom: (lo: Double, hi: Double)) -> some View {
        ZStack(alignment: .bottomLeading) {
            // Average dashed line — drawn at the visible window's average so it
            // always matches the "Average" summary stat and the selected-day delta.
            if !pts.isEmpty {
                ZStack(alignment: .leading) {
                    HLine()
                        .stroke(style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                        .foregroundStyle(.secondary.opacity(0.5))
                        .frame(width: CGFloat(pts.count) * colWidth, height: 1)
                    Text("Avg")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 3)
                        .background(Color(.secondarySystemBackground))
                }
                .frame(width: CGFloat(pts.count) * colWidth, height: 1)
                .offset(y: -frac(average, dom) * plotHeight)
            }

            // Connecting line / area for line-style metrics.
            if trend.style != .bar {
                lineLayer(pts, dom: dom)
            }

            // Tappable columns (bars or dots).
            HStack(spacing: 0) {
                ForEach(pts) { p in column(p, dom: dom) }
            }
        }
    }

    private func lineLayer(_ pts: [MetricTrend.Point], dom: (lo: Double, hi: Double)) -> some View {
        Canvas { ctx, size in
            guard pts.count > 1 else { return }
            func point(_ i: Int) -> CGPoint {
                let x = CGFloat(i) * colWidth + colWidth / 2
                let y = size.height - frac(pts[i].value, dom) * plotHeight
                return CGPoint(x: x, y: y)
            }
            var line = Path()
            line.move(to: point(0))
            for i in 1..<pts.count { line.addLine(to: point(i)) }

            if trend.style == .area {
                var fill = line
                fill.addLine(to: CGPoint(x: point(pts.count - 1).x, y: size.height))
                fill.addLine(to: CGPoint(x: point(0).x, y: size.height))
                fill.closeSubpath()
                ctx.fill(fill, with: .color(trend.color.opacity(0.15)))
            }
            ctx.stroke(line, with: .color(trend.color),
                       style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
        }
        .frame(width: CGFloat(pts.count) * colWidth, height: plotHeight + labelZone)
        .allowsHitTesting(false)
    }

    @ViewBuilder
    private func column(_ p: MetricTrend.Point, dom: (lo: Double, hi: Double)) -> some View {
        let isSelected = p.id == selectedPoint?.id
        let h = max(frac(p.value, dom) * plotHeight, 3)
        let showValue = visiblePoints.count <= 10 || isSelected

        Button {
            selectedID = p.id
        } label: {
            ZStack(alignment: .bottom) {
                // Selection highlight column.
                if isSelected {
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(trend.color.opacity(0.10))
                        .frame(width: colWidth - 6, height: plotHeight + labelZone)
                }

                // Bar or dot.
                Group {
                    if trend.style == .bar {
                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .fill(trend.color.gradient)
                            .frame(width: colWidth - 18, height: h)
                            .opacity(isSelected ? 1 : 0.85)
                    } else {
                        Circle()
                            .fill(trend.color)
                            .frame(width: isSelected ? 11 : 7, height: isSelected ? 11 : 7)
                            .offset(y: -(h - (isSelected ? 5.5 : 3.5)))
                    }
                }

                // Optional value label above the mark.
                if showValue {
                    Text(trend.valueLabel(p.value))
                        .font(.system(size: 9, weight: isSelected ? .bold : .regular))
                        .foregroundStyle(isSelected ? trend.color : .secondary)
                        .fixedSize()
                        .offset(y: -(h + 6))
                }
            }
            .frame(width: colWidth, height: plotHeight + labelZone, alignment: .bottom)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func labelsRow(_ pts: [MetricTrend.Point]) -> some View {
        HStack(spacing: 0) {
            ForEach(pts) { p in
                let isSelected = p.id == selectedPoint?.id
                VStack(spacing: 1) {
                    Text(p.date.monthDayString)
                        .font(.system(size: 10, weight: isSelected ? .semibold : .regular))
                        .foregroundStyle(isSelected ? .primary : .secondary)
                    Text(p.date.weekdayAbbreviation)
                        .font(.system(size: 9))
                        .foregroundStyle(.secondary.opacity(0.7))
                }
                .frame(width: colWidth)
            }
        }
    }

    // MARK: Selected day detail

    @ViewBuilder
    private var selectedDetail: some View {
        if let p = selectedPoint {
            let delta = p.value - average
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(p.date.longDayString)
                        .font(.subheadline.weight(.semibold))
                    Spacer()
                    Text(trend.valueLabel(p.value))
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(trend.color)
                }
                Text(comparisonText(delta))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func comparisonText(_ delta: Double) -> String {
        let avgLabel = trend.valueLabel(average)
        if abs(delta) < average * 0.02 || abs(delta) < 0.001 {
            return "Right around your \(rangeDays)-day average of \(avgLabel)."
        }
        let dir = delta > 0 ? "above" : "below"
        return "\(magnitudeLabel(abs(delta))) \(dir) your \(rangeDays)-day average of \(avgLabel)."
    }

    /// Formats an absolute difference with the metric's units.
    private func magnitudeLabel(_ v: Double) -> String {
        switch trend.valueKind {
        case .hours:   return (v * 3600).hoursAndMinutes
        case .integer: return Int(v.rounded()).formatted() + trend.unit
        case .decimal: return String(format: "%.1f", v) + trend.unit
        case .score:   return String(Int(v.rounded())) + trend.unit
        }
    }

    // MARK: Summary stats

    private var summaryGrid: some View {
        let cols = [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())]
        return LazyVGrid(columns: cols, alignment: .leading, spacing: 12) {
            stat("Average", trend.valueLabel(average))
            stat("Best", trend.valueLabel(best))
            stat("Lowest", trend.valueLabel(lowest))
            stat("Days", "\(visiblePoints.count)")
            if let change = changeText { stat("vs previous", change.0, color: change.1) }
        }
    }

    private func stat(_ label: String, _ value: String, color: Color = .primary) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(color)
        }
    }

    /// Percentage change of the visible window vs the previous equal window.
    private var changePercent: Double? {
        guard let prev = previousAverage, prev != 0 else { return nil }
        return (average - prev) / abs(prev) * 100
    }

    private var changeText: (String, Color)? {
        guard let pct = changePercent else { return nil }
        let rounded = Int(pct.rounded())
        if rounded == 0 { return ("flat", .secondary) }
        let arrow = rounded > 0 ? "↑" : "↓"
        let good = trend.higherIsBetter.map { ($0 && rounded > 0) || (!$0 && rounded < 0) }
        let color: Color = good == nil ? .secondary : (good! ? .green : .orange)
        return ("\(arrow) \(abs(rounded))%", color)
    }

    // MARK: Interpretation

    private var interpretation: some View {
        Text(interpretationText)
            .font(.caption)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var interpretationText: String {
        guard let pct = changePercent, abs(pct) >= 1 else {
            return "Your \(trend.title.lowercased()) has held steady over the last \(rangeDays) days, near \(trend.valueLabel(average))."
        }
        let rounded = abs(Int(pct.rounded()))
        let movedUp = pct > 0
        let dirWord = movedUp ? "up" : "down"
        let phrase = "Trend: \(dirWord) \(rounded)% vs the previous \(rangeDays) days."
        guard let higher = trend.higherIsBetter else {
            return phrase + " \(trend.valueLabel(best)) high, \(trend.valueLabel(lowest)) low across the window."
        }
        let improving = (higher && movedUp) || (!higher && !movedUp)
        let verdict = improving
            ? "That's a move in the right direction — keep it up."
            : "That's worth a closer look; small consistent habits help most."
        return phrase + " " + verdict
    }

    // MARK: Accessibility

    private var accessibilitySummary: String {
        guard !visiblePoints.isEmpty else { return "\(trend.title). No data." }
        var parts = ["\(trend.title) over \(rangeDays) days.",
                     "Average \(trend.valueLabel(average)).",
                     "Highest \(trend.valueLabel(best)).",
                     "Lowest \(trend.valueLabel(lowest))."]
        if let p = selectedPoint {
            parts.append("Selected \(p.date.longDayString): \(trend.valueLabel(p.value)).")
        }
        if let pct = changePercent, abs(pct) >= 1 {
            parts.append("\(pct > 0 ? "Up" : "Down") \(abs(Int(pct.rounded()))) percent versus the previous period.")
        }
        return parts.joined(separator: " ")
    }
}

// MARK: - Tappable wrappers

/// A `MetricCard` that pushes a detail screen when tapped. Visually identical
/// to `MetricCard` — no link styling.
struct TappableMetricCard: View {
    let title: String
    let value: String
    var unit: String = ""
    let symbol: String
    var color: Color = .blue
    var subtitle: String? = nil
    let detail: MetricDetailContent

    var body: some View {
        NavigationLink {
            MetricDetailView(content: detail)
        } label: {
            MetricCard(title: title, value: value, unit: unit,
                       symbol: symbol, color: color, subtitle: subtitle)
        }
        .buttonStyle(.plain)
    }
}

/// Wraps any card/section content in a navigation link to a detail screen
/// while preserving the plain (non-link) appearance.
struct TappableChartCard<Label: View>: View {
    let detail: MetricDetailContent
    @ViewBuilder let label: Label

    var body: some View {
        NavigationLink {
            MetricDetailView(content: detail)
        } label: {
            label
        }
        .buttonStyle(.plain)
    }
}

/// A tappable insight row that opens a related detail screen.
struct TappableInsightCard<Label: View>: View {
    let detail: MetricDetailContent
    @ViewBuilder let label: Label

    var body: some View {
        NavigationLink {
            MetricDetailView(content: detail)
        } label: {
            label
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Status helpers

enum MetricStatus {
    /// Compares a value to a baseline where *higher is better* (e.g. HRV).
    static func higherIsBetter(_ value: Double?, baseline: Double?) -> (String?, Color) {
        guard let v = value else { return ("Low confidence", .secondary) }
        guard let b = baseline, b > 0 else { return (nil, .secondary) }
        let ratio = v / b
        if ratio >= 1.08 { return ("High", .green) }
        if ratio <= 0.85 { return ("Low", .orange) }
        return ("Normal", .blue)
    }

    /// Compares a value to a baseline where *lower is better* (e.g. resting HR).
    static func lowerIsBetter(_ value: Double?, baseline: Double?) -> (String?, Color) {
        guard let v = value else { return ("Low confidence", .secondary) }
        guard let b = baseline, b > 0 else { return (nil, .secondary) }
        let delta = v - b
        if delta >= 5 { return ("High", .orange) }
        if delta <= -3 { return ("Low", .green) }
        return ("Normal", .blue)
    }

    /// For 0–100 scores where higher is better (recovery / body battery).
    static func score(_ value: Int) -> (String, Color) {
        switch value {
        case 70...100: return ("Good", .green)
        case 50..<70:  return ("Moderate", .teal)
        case 30..<50:  return ("Low", .orange)
        default:       return ("Very low", .red)
        }
    }

    /// For 0–100 load-style scores where lower is better (fatigue / strain / illness).
    static func load(_ value: Int) -> (String, Color) {
        switch value {
        case ..<34:   return ("Low", .green)
        case 34..<67: return ("Moderate", .orange)
        default:      return ("High", .red)
        }
    }
}

// MARK: - Content factories
//
// Centralized builders so each call site stays a one-liner and all detail copy
// lives in one place.

extension MetricDetailContent {

    // ── Recovery / status (built from the engine result) ──

    static func recovery(_ r: HealthStatusResult) -> MetricDetailContent {
        let s = MetricStatus.score(r.recoveryScore)
        return MetricDetailContent(
            type: .recovery,
            value: "\(r.recoveryScore)",
            unit: "of 100",
            status: r.statusLabel,
            statusColor: Color(statusColorName: r.status.colorName),
            interpretation: r.summary + " " + HealthMetricType.recovery.defaultInterpretation,
            detailRows: [
                .init(label: "Status", value: r.statusLabel),
                .init(label: "Confidence", value: r.confidence.displayName),
                .init(label: "Readiness", value: s.0),
            ],
            sourceName: "Apple Health"
        )
    }

    static func recovery(score: RecoveryScore) -> MetricDetailContent {
        let s = MetricStatus.score(score.value)
        return MetricDetailContent(
            type: .recovery, value: "\(score.value)", unit: "of 100",
            status: score.label.rawValue, statusColor: Color(statusColorName: score.label.color),
            detailRows: [.init(label: "Readiness", value: s.0)],
            sourceName: "Apple Health", sourceDate: score.date)
    }

    static func bodyBattery(_ r: HealthStatusResult) -> MetricDetailContent {
        let s = MetricStatus.score(r.bodyBattery)
        return MetricDetailContent(
            type: .bodyBattery,
            value: "\(r.bodyBattery)",
            unit: "of 100",
            status: s.0,
            statusColor: s.1,
            detailRows: [.init(label: "Confidence", value: r.confidence.displayName)],
            sourceName: "Apple Health"
        )
    }

    static func fatigue(_ r: HealthStatusResult) -> MetricDetailContent {
        let s = MetricStatus.load(r.fatigueScore)
        return MetricDetailContent(type: .fatigue, value: "\(r.fatigueScore)", unit: "of 100",
                                   status: s.0, statusColor: s.1)
    }

    static func strain(_ r: HealthStatusResult) -> MetricDetailContent {
        let s = MetricStatus.load(r.strainScore)
        return MetricDetailContent(type: .strain, value: "\(r.strainScore)", unit: "of 100",
                                   status: s.0, statusColor: s.1)
    }

    static func illnessSignal(_ r: HealthStatusResult) -> MetricDetailContent {
        let s = MetricStatus.load(r.illnessSignalScore)
        return MetricDetailContent(type: .illnessSignal, value: "\(r.illnessSignalScore)", unit: "of 100",
                                   status: s.0, statusColor: s.1,
                                   detailRows: [.init(label: "Confidence", value: r.confidence.displayName)])
    }

    // ── Sleep ──

    static func sleep(_ s: SleepMetrics?, avgHours: Double?, trends: [SleepTrend]) -> MetricDetailContent {
        guard let s else {
            return MetricDetailContent(type: .sleep, value: "--",
                                       status: "Low confidence", statusColor: .secondary)
        }
        let hours = s.totalSleepDuration / 3600
        let efficiency = s.timeInBed > 0 ? Int((s.totalSleepDuration / s.timeInBed) * 100) : nil
        var rows: [DetailRow] = []
        if s.timeInBed > 0 { rows.append(.init(label: "Time in bed", value: s.timeInBed.hoursAndMinutes)) }
        if let eff = efficiency { rows.append(.init(label: "Efficiency", value: "\(eff)%")) }
        if let start = s.sleepStart { rows.append(.init(label: "Bedtime", value: start.timeString)) }
        if let end = s.sleepEnd { rows.append(.init(label: "Wake", value: end.timeString)) }
        rows.append(.init(label: "Sleep score", value: "\(s.score)"))

        let status: (String, Color)
        if let avg = avgHours {
            if hours >= avg - 0.5 { status = ("Normal", .blue) }
            else if hours >= avg - 1.5 { status = ("Below average", .orange) }
            else { status = ("Low", .red) }
        } else { status = ("Logged", .indigo) }

        let trend = MetricTrend(
            points: trends.map { .init(date: $0.date, value: $0.durationHours) },
            unit: "", style: .bar, color: .indigo, baseline: avgHours,
            valueKind: .hours, title: "Sleep Trend", higherIsBetter: true)

        return MetricDetailContent(
            type: .sleep, value: hours.hoursMinutesFromHours, status: status.0, statusColor: status.1,
            detailRows: rows, trend: trend, sourceName: "Apple Health", sourceDate: s.date)
    }

    static func sleepScore(_ s: SleepMetrics?) -> MetricDetailContent {
        guard let s else {
            return MetricDetailContent(type: .sleepScore, value: "--",
                                       status: "Low confidence", statusColor: .secondary)
        }
        let status: (String, Color)
        switch s.score {
        case 80...100: status = ("Excellent", .green)
        case 60..<80:  status = ("Good", .blue)
        case 40..<60:  status = ("Fair", .orange)
        default:       status = ("Poor", .red)
        }
        var rows: [DetailRow] = [.init(label: "Sleep duration", value: s.totalSleepDuration.hoursAndMinutes)]
        if let st = s.stages {
            rows.append(.init(label: "Awake", value: st.awake.hoursAndMinutes))
        }
        return MetricDetailContent(type: .sleepScore, value: "\(s.score)", unit: "of 100",
                                   status: status.0, statusColor: status.1,
                                   detailRows: rows, sourceName: "Apple Health", sourceDate: s.date)
    }

    static func sleepStage(_ type: HealthMetricType, duration: TimeInterval, total: TimeInterval,
                           date: Date?) -> MetricDetailContent {
        let percent = total > 0 ? Int((duration / total) * 100) : nil
        var rows: [DetailRow] = []
        if let p = percent { rows.append(.init(label: "Percent of sleep", value: "\(p)%")) }
        let interp = percent.map {
            "Last night this stage was \(duration.hoursAndMinutes), about \($0)% of your total sleep. " + type.defaultInterpretation
        }
        return MetricDetailContent(type: type, value: duration.hoursAndMinutes,
                                   status: percent.map { "\($0)% of night" }, statusColor: type.accent,
                                   interpretation: interp, detailRows: rows,
                                   sourceName: "Apple Health", sourceDate: date)
    }

    static func sleepConsistency(avgHours: Double?, today: SleepMetrics?) -> MetricDetailContent {
        guard let avg = avgHours else {
            return MetricDetailContent(type: .sleepConsistency, value: "--",
                                       status: "Low confidence", statusColor: .secondary)
        }
        var rows: [DetailRow] = []
        var status: (String, Color) = ("Normal", .blue)
        if let t = today {
            let diff = t.totalSleepDuration / 3600 - avg
            let diffText = diff >= 0 ? "+\(String(format: "%.1f", diff))h" : "\(String(format: "%.1f", diff))h"
            rows.append(.init(label: "Last night", value: t.totalSleepDuration.hoursAndMinutes))
            rows.append(.init(label: "vs 7-day avg", value: diffText))
            status = abs(diff) <= 0.75 ? ("Consistent", .green) : ("Variable", .orange)
        }
        return MetricDetailContent(type: .sleepConsistency, value: "\(String(format: "%.1f", avg))h",
                                   unit: "avg", status: status.0, statusColor: status.1, detailRows: rows)
    }

    // ── Heart ──

    static func restingHeartRate(value: Double?, baseline: Double?, trends: [HeartTrend]) -> MetricDetailContent {
        let s = MetricStatus.lowerIsBetter(value, baseline: baseline)
        var rows: [DetailRow] = []
        if let b = baseline { rows.append(.init(label: "7-day baseline", value: "\(Int(b)) bpm")) }
        let trend = MetricTrend(
            points: trends.compactMap { t in t.restingHR.map { .init(date: t.date, value: $0) } },
            unit: " bpm", style: .line, color: .pink, baseline: baseline,
            valueKind: .integer, title: "Resting HR Trend", higherIsBetter: false)
        return MetricDetailContent(type: .restingHeartRate,
                                   value: value.map { "\(Int($0))" } ?? "--", unit: "bpm",
                                   status: s.0, statusColor: s.1, detailRows: rows,
                                   trend: trend, sourceName: "Apple Health", sourceDate: .startOfToday)
    }

    static func hrv(value: Double?, baseline: Double?, trends: [HeartTrend]) -> MetricDetailContent {
        let s = MetricStatus.higherIsBetter(value, baseline: baseline)
        var rows: [DetailRow] = []
        if let b = baseline { rows.append(.init(label: "7-day baseline", value: "\(Int(b)) ms")) }
        let trend = MetricTrend(
            points: trends.compactMap { t in t.hrv.map { .init(date: t.date, value: $0) } },
            unit: " ms", style: .area, color: .green, baseline: baseline,
            valueKind: .integer, title: "HRV Trend", higherIsBetter: true)
        return MetricDetailContent(type: .hrv,
                                   value: value.map { "\(Int($0))" } ?? "--", unit: "ms",
                                   status: s.0, statusColor: s.1, detailRows: rows,
                                   trend: trend, sourceName: "Apple Health", sourceDate: .startOfToday)
    }

    static func averageHeartRate(value: Double?) -> MetricDetailContent {
        MetricDetailContent(type: .averageHeartRate, value: value.map { "\(Int($0))" } ?? "--", unit: "bpm",
                            status: value == nil ? "Low confidence" : nil,
                            statusColor: .secondary, sourceName: "Apple Health", sourceDate: .startOfToday)
    }

    static func walkingHeartRate(value: Double?) -> MetricDetailContent {
        MetricDetailContent(type: .walkingHeartRate, value: value.map { "\(Int($0))" } ?? "--", unit: "bpm",
                            status: value == nil ? "Low confidence" : nil,
                            statusColor: .secondary, sourceName: "Apple Health", sourceDate: .startOfToday)
    }

    // ── Activity ──

    private static func goalRows(_ value: Double, goal: Double?, unit: String) -> [DetailRow] {
        guard let goal else { return [] }
        let pct = goal > 0 ? Int((value / goal) * 100) : 0
        return [.init(label: "vs 7-day avg", value: "\(pct)%")]
    }

    static func steps(today: Int?, avg: Double?, trends: [ActivityTrend]) -> MetricDetailContent {
        let value = Double(today ?? 0)
        var rows = goalRows(value, goal: avg, unit: "")
        if let a = avg { rows.insert(.init(label: "7-day avg", value: "\(Int(a))"), at: 0) }
        let status: (String, Color) = (today ?? 0) >= 8000 ? ("On track", .green)
            : (today ?? 0) >= 4000 ? ("Moderate", .blue) : ("Low", .orange)
        let trend = MetricTrend(
            points: trends.map { .init(date: $0.date, value: Double($0.steps)) },
            unit: "", style: .bar, color: .orange, baseline: avg,
            valueKind: .integer, title: "Steps Trend", higherIsBetter: true)
        return MetricDetailContent(type: .steps, value: (today ?? 0).formatted(),
                                   status: today == nil ? "Low confidence" : status.0,
                                   statusColor: today == nil ? .secondary : status.1,
                                   detailRows: rows, trend: trend,
                                   sourceName: "Apple Health", sourceDate: .startOfToday)
    }

    static func activeEnergy(today: Double?, avg: Double?, trends: [ActivityTrend]) -> MetricDetailContent {
        let value = today ?? 0
        var rows = goalRows(value, goal: avg, unit: "kcal")
        if let a = avg { rows.insert(.init(label: "7-day avg", value: "\(Int(a)) kcal"), at: 0) }
        let trend = MetricTrend(
            points: trends.map { .init(date: $0.date, value: $0.activeEnergy) },
            unit: " kcal", style: .bar, color: .pink, baseline: avg,
            valueKind: .integer, title: "Active Energy Trend")
        return MetricDetailContent(type: .activeEnergy, value: "\(Int(value))", unit: "kcal",
                                   status: today == nil ? "Low confidence" : nil, statusColor: .secondary,
                                   detailRows: rows, trend: trend,
                                   sourceName: "Apple Health", sourceDate: .startOfToday)
    }

    static func exerciseMinutes(today: Int?) -> MetricDetailContent {
        let status: (String, Color) = (today ?? 0) >= 30 ? ("On track", .green)
            : (today ?? 0) >= 15 ? ("Moderate", .blue) : ("Low", .orange)
        return MetricDetailContent(type: .exerciseMinutes, value: "\(today ?? 0)", unit: "min",
                                   status: today == nil ? "Low confidence" : status.0,
                                   statusColor: today == nil ? .secondary : status.1,
                                   sourceName: "Apple Health", sourceDate: .startOfToday)
    }

    static func standHours(today: Int?) -> MetricDetailContent {
        let status: (String, Color) = (today ?? 0) >= 10 ? ("On track", .green) : ("Below goal", .orange)
        return MetricDetailContent(type: .standHours, value: "\(today ?? 0)", unit: "hrs",
                                   status: today == nil ? "Low confidence" : status.0,
                                   statusColor: today == nil ? .secondary : status.1,
                                   sourceName: "Apple Health", sourceDate: .startOfToday)
    }

    static func activityLoad(label: String, kcal: Double?) -> MetricDetailContent {
        let color: Color = label == "High" ? .orange : label == "Moderate" ? .teal : .green
        var rows: [DetailRow] = []
        if let k = kcal { rows.append(.init(label: "Active energy today", value: "\(Int(k)) kcal")) }
        return MetricDetailContent(type: .activityLoad, value: label,
                                   status: label == "--" ? "Low confidence" : label,
                                   statusColor: label == "--" ? .secondary : color, detailRows: rows)
    }

    static func workout(_ w: WorkoutSummary) -> MetricDetailContent {
        MetricDetailContent(
            type: .workout, value: w.activityName,
            status: w.duration.hoursAndMinutes, statusColor: .orange,
            interpretation: "\(w.activityName) for \(w.duration.hoursAndMinutes), burning about \(Int(w.energyBurned)) kcal. " + HealthMetricType.workout.defaultInterpretation,
            detailRows: [
                .init(label: "Duration", value: w.duration.hoursAndMinutes),
                .init(label: "Active energy", value: "\(Int(w.energyBurned)) kcal"),
                .init(label: "Started", value: w.startDate.timeString),
            ],
            sourceName: "Apple Health", sourceDate: w.startDate)
    }

    // ── Trends page (chart-led details) ──

    static func recoveryTrend(dates: [Date], scores: [Int]) -> MetricDetailContent {
        let avg = scores.isEmpty ? nil : Double(scores.reduce(0, +)) / Double(scores.count)
        let trend = MetricTrend(
            points: zip(dates, scores).map { .init(date: $0.0, value: Double($0.1)) },
            unit: "", style: .area, color: .blue, baseline: avg,
            valueKind: .score, title: "Recovery Trend", higherIsBetter: true)
        let latest = scores.last
        let s = latest.map { MetricStatus.score($0) }
        return MetricDetailContent(type: .recovery, value: latest.map { "\($0)" } ?? "--", unit: "of 100",
                                   status: s?.0, statusColor: s?.1 ?? .secondary,
                                   trend: trend.points.isEmpty ? nil : trend, sourceName: "Apple Health")
    }

    static func sleepTrend(_ trends: [SleepTrend]) -> MetricDetailContent {
        let avg = trends.isEmpty ? nil : trends.map(\.durationHours).reduce(0, +) / Double(trends.count)
        let trend = MetricTrend(points: trends.map { .init(date: $0.date, value: $0.durationHours) },
                                unit: "", style: .bar, color: .indigo, baseline: avg,
                                valueKind: .hours, title: "Sleep Trend", higherIsBetter: true)
        return MetricDetailContent(type: .sleep, value: avg.map { (($0 * 3600)).hoursAndMinutes } ?? "--", unit: "avg",
                                   trend: trend.points.isEmpty ? nil : trend, sourceName: "Apple Health")
    }

    static func rhrTrend(_ trends: [HeartTrend]) -> MetricDetailContent {
        let vals = trends.compactMap(\.restingHR)
        let avg = vals.isEmpty ? nil : vals.reduce(0, +) / Double(vals.count)
        let trend = MetricTrend(points: trends.compactMap { t in t.restingHR.map { .init(date: t.date, value: $0) } },
                                unit: " bpm", style: .line, color: .pink, baseline: avg,
                                valueKind: .integer, title: "Resting HR Trend", higherIsBetter: false)
        return MetricDetailContent(type: .restingHeartRate, value: avg.map { "\(Int($0))" } ?? "--", unit: "avg bpm",
                                   trend: trend.points.isEmpty ? nil : trend, sourceName: "Apple Health")
    }

    static func hrvTrend(_ trends: [HeartTrend]) -> MetricDetailContent {
        let vals = trends.compactMap(\.hrv)
        let avg = vals.isEmpty ? nil : vals.reduce(0, +) / Double(vals.count)
        let trend = MetricTrend(points: trends.compactMap { t in t.hrv.map { .init(date: t.date, value: $0) } },
                                unit: " ms", style: .area, color: .green, baseline: avg,
                                valueKind: .integer, title: "HRV Trend", higherIsBetter: true)
        return MetricDetailContent(type: .hrv, value: avg.map { "\(Int($0))" } ?? "--", unit: "avg ms",
                                   trend: trend.points.isEmpty ? nil : trend, sourceName: "Apple Health")
    }

    static func stepsTrend(_ trends: [ActivityTrend]) -> MetricDetailContent {
        let avg = trends.isEmpty ? nil : trends.map { Double($0.steps) }.reduce(0, +) / Double(trends.count)
        let trend = MetricTrend(points: trends.map { .init(date: $0.date, value: Double($0.steps)) },
                                unit: "", style: .bar, color: .orange, baseline: avg,
                                valueKind: .integer, title: "Steps Trend", higherIsBetter: true)
        return MetricDetailContent(type: .steps, value: avg.map { Int($0).formatted() } ?? "--", unit: "avg",
                                   trend: trend.points.isEmpty ? nil : trend, sourceName: "Apple Health")
    }

    static func energyTrend(_ trends: [ActivityTrend]) -> MetricDetailContent {
        let avg = trends.isEmpty ? nil : trends.map { $0.activeEnergy }.reduce(0, +) / Double(trends.count)
        let trend = MetricTrend(points: trends.map { .init(date: $0.date, value: $0.activeEnergy) },
                                unit: " kcal", style: .bar, color: .pink, baseline: avg,
                                valueKind: .integer, title: "Active Energy Trend")
        return MetricDetailContent(type: .activeEnergy, value: avg.map { "\(Int($0))" } ?? "--", unit: "avg kcal",
                                   trend: trend.points.isEmpty ? nil : trend, sourceName: "Apple Health")
    }

    // ── Insights ──

    static func insight(_ insight: HealthInsight) -> MetricDetailContent {
        let type: HealthMetricType
        switch insight.category {
        case .sleep:    type = .sleep
        case .heart:    type = .hrv
        case .activity: type = .activityLoad
        case .recovery: type = .recovery
        }
        return MetricDetailContent(type: .readinessInsight, value: insight.message,
                                   interpretation: insight.message + "\n\n" + type.explanation)
    }

    static func statusInsight(_ insight: HealthStatusInsight) -> MetricDetailContent {
        let type = insight.relatedMetric.map(Self.metricType(for:)) ?? .readinessInsight
        return MetricDetailContent(type: type, value: insight.title,
                                   status: insight.severity == .warning ? "Outside baseline" : nil,
                                   statusColor: Color(statusColorName: insight.severity.colorName),
                                   interpretation: insight.detail + "\n\n" + type.explanation)
    }

    private static func metricType(for kind: HealthMetricKind) -> HealthMetricType {
        switch kind {
        case .restingHeartRate: return .restingHeartRate
        case .hrv:              return .hrv
        case .sleepDuration:    return .sleep
        case .sleepConsistency: return .sleepConsistency
        case .activeEnergy:     return .activeEnergy
        case .exerciseMinutes:  return .exerciseMinutes
        case .steps:            return .steps
        case .respiratoryRate, .wristTemperature: return .readinessInsight
        }
    }
}

// MARK: - Formatting helper

private extension Double {
    /// Treats the receiver as a number of hours and renders "7h 22m".
    var hoursMinutesFromHours: String { (self * 3600).hoursAndMinutes }
}

#Preview("Detail — no trend") {
    NavigationStack {
        MetricDetailView(content: .recovery(MockHealthData.healthStatusResult))
    }
    .preferredColorScheme(.dark)
}

#Preview("Detail — sleep trend") {
    NavigationStack {
        MetricDetailView(content: .sleep(MockHealthData.sleepMetrics,
                                         avgHours: MockHealthData.sleepAverageHours,
                                         trends: MockHealthData.sleepTrends(days: 30)))
    }
    .preferredColorScheme(.dark)
}

#Preview("Detail — HRV trend (line)") {
    NavigationStack {
        MetricDetailView(content: .hrv(value: 44, baseline: 41,
                                       trends: MockHealthData.heartTrends(days: 30)))
    }
    .preferredColorScheme(.dark)
}
