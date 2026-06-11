import SwiftUI

// MARK: - Main Factors
//
// One combined section that replaces the old separate "Why?" (status insights)
// and "Readiness Insights" cards. It merges both sources into a single,
// scannable list of the factors most affecting today's recovery / readiness:
// negatives first (most actionable), then positives, then neutral notes.
//
// Wording stays cautious — these are personal-trend factors, not medical claims.

/// A unified factor row built from either a `HealthStatusInsight` (baseline
/// "Why?" factor) or a `HealthInsight` (readiness insight). Keeps a reference to
/// its source so tapping still opens the correct detail screen.
struct MainFactor: Identifiable {
    let id = UUID()
    let title: String
    let detail: String?
    let symbolName: String
    let polarity: Polarity
    let source: Source

    enum Polarity: Int {
        case negativeStrong = 0   // clearly outside baseline (warning)
        case negativeMild   = 1   // mildly outside baseline (notice)
        case positive       = 2   // a good sign
        case neutral        = 3   // informational

        var tint: Color {
            switch self {
            case .negativeStrong: return .red
            case .negativeMild:   return .orange
            case .positive:       return .green
            case .neutral:        return .secondary
            }
        }
    }

    enum Source {
        case status(HealthStatusInsight)
        case readiness(HealthInsight)

        /// Broad topic used to de-duplicate overlapping factors across sources.
        var topic: String {
            switch self {
            case .status(let i):
                return i.relatedMetric.map(MainFactor.topic(for:)) ?? "status"
            case .readiness(let i):
                switch i.category {
                case .sleep:    return "sleep"
                case .heart:    return "heart"
                case .activity: return "activity"
                case .recovery: return "recovery"
                }
            }
        }
    }

    /// Maps a metric kind to the same broad topic buckets as readiness categories.
    static func topic(for metric: HealthMetricKind) -> String {
        switch metric {
        case .restingHeartRate, .hrv, .respiratoryRate, .wristTemperature: return "heart"
        case .sleepDuration, .sleepConsistency:                            return "sleep"
        case .activeEnergy, .exerciseMinutes, .steps:                      return "activity"
        }
    }
}

// MARK: - Builder

enum MainFactorsBuilder {

    /// Merges status + readiness insights into a single ordered factor list.
    /// Status insights take priority; readiness insights only fill in topics the
    /// status factors didn't already cover, so the same point isn't repeated.
    static func build(statusInsights: [HealthStatusInsight],
                      readinessInsights: [HealthInsight]) -> [MainFactor] {
        var factors: [MainFactor] = []
        var coveredTopics: Set<String> = []

        for insight in statusInsights {
            let factor = MainFactor(
                title: insight.title,
                detail: insight.detail,
                symbolName: insight.symbolName,
                polarity: polarity(for: insight.severity),
                source: .status(insight))
            factors.append(factor)
            coveredTopics.insert(factor.source.topic)
        }

        for insight in readinessInsights {
            let factor = MainFactor(
                title: insight.message,
                detail: nil,
                symbolName: insight.severity.symbolName,
                polarity: polarity(for: insight.severity),
                source: .readiness(insight))
            // Skip topics already explained by a status factor.
            guard !coveredTopics.contains(factor.source.topic) else { continue }
            factors.append(factor)
            coveredTopics.insert(factor.source.topic)
        }

        // Most significant first: strong negatives, mild negatives, positives, notes.
        return factors.sorted { $0.polarity.rawValue < $1.polarity.rawValue }
    }

    private static func polarity(for severity: HealthStatusInsight.Severity) -> MainFactor.Polarity {
        switch severity {
        case .warning: return .negativeStrong
        case .notice:  return .negativeMild
        case .normal:  return .positive   // engine uses .normal for good signs
        }
    }

    private static func polarity(for severity: HealthInsight.InsightSeverity) -> MainFactor.Polarity {
        switch severity {
        case .warning:  return .negativeMild
        case .positive: return .positive
        case .info:     return .neutral
        }
    }
}

// MARK: - Card

struct MainFactorsCard: View {
    let statusInsights: [HealthStatusInsight]
    let readinessInsights: [HealthInsight]
    var compact: Bool = false

    @State private var expanded = false

    private var factors: [MainFactor] {
        MainFactorsBuilder.build(statusInsights: statusInsights,
                                 readinessInsights: readinessInsights)
    }

    private var defaultCount: Int { compact ? 3 : 5 }

    private var visibleFactors: [MainFactor] {
        guard !expanded else { return factors }
        return Array(factors.prefix(defaultCount))
    }

    private var canExpand: Bool { factors.count > defaultCount }

    var body: some View {
        VStack(alignment: .leading, spacing: compact ? 10 : 14) {
            Text("Main Factors")
                .font(.headline)
                .accessibilityAddTraits(.isHeader)

            if factors.isEmpty {
                Text("No notable factors today — your signals look close to your usual baseline.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                VStack(spacing: compact ? 10 : 12) {
                    ForEach(Array(visibleFactors.enumerated()), id: \.element.id) { index, factor in
                        factorRow(factor, showsDivider: index < visibleFactors.count - 1)
                    }
                }

                if canExpand {
                    Button {
                        withAnimation(.easeInOut(duration: 0.2)) { expanded.toggle() }
                    } label: {
                        Label(expanded ? "Show less" : "Show more",
                              systemImage: expanded ? "chevron.up" : "chevron.down")
                            .font(.caption.weight(.semibold))
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(.tint)
                    .padding(.top, 2)
                    .accessibilityHint(expanded
                                       ? "Collapses the factor list"
                                       : "Shows \(factors.count - defaultCount) more factors")
                }
            }

            Text("Based on your recent sleep, heart, and activity trends.")
                .font(.caption2)
                .foregroundStyle(.tertiary)
                .padding(.top, 2)
        }
        .cardSurface(cornerRadius: 20, padding: compact ? 14 : 16)
    }

    @ViewBuilder
    private func factorRow(_ factor: MainFactor, showsDivider: Bool) -> some View {
        NavigationLink {
            MetricDetailView(content: destination(for: factor))
        } label: {
            FactorRowContent(factor: factor, showsDivider: showsDivider, compact: compact)
        }
        .buttonStyle(.plain)
    }

    private func destination(for factor: MainFactor) -> MetricDetailContent {
        switch factor.source {
        case .status(let insight):    return .statusInsight(insight)
        case .readiness(let insight): return .insight(insight)
        }
    }
}

// MARK: - Row content

private struct FactorRowContent: View {
    let factor: MainFactor
    var showsDivider: Bool
    var compact: Bool

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: factor.symbolName)
                    .font(.subheadline)
                    .foregroundStyle(factor.polarity.tint)
                    .frame(width: 22)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(factor.title)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.primary)
                        .fixedSize(horizontal: false, vertical: true)
                    // In compact mode we hide the secondary explanation line to
                    // keep the card short, but never hide the factor itself.
                    if let detail = factor.detail, !compact {
                        Text(detail)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer(minLength: 0)
            }
            if showsDivider {
                Divider().padding(.leading, 34).padding(.top, compact ? 8 : 12)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilityText)
    }

    private var accessibilityText: String {
        let polarity: String
        switch factor.polarity {
        case .negativeStrong, .negativeMild: polarity = "Negative factor"
        case .positive:                      polarity = "Positive factor"
        case .neutral:                       polarity = "Note"
        }
        if let detail = factor.detail {
            return "\(polarity). \(factor.title). \(detail)"
        }
        return "\(polarity). \(factor.title)"
    }
}

#Preview {
    ScrollView {
        VStack(spacing: 14) {
            MainFactorsCard(
                statusInsights: MockHealthData.healthStatusResult.insights,
                readinessInsights: MockHealthData.insights,
                compact: false)
            MainFactorsCard(
                statusInsights: MockHealthData.healthStatusResult.insights,
                readinessInsights: MockHealthData.insights,
                compact: true)
        }
        .padding()
    }
    .background(Color(.systemBackground))
}
