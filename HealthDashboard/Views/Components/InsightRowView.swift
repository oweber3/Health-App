import SwiftUI

/// A single readiness insight rendered as a calm, bullet-style row.
/// Designed to sit inside a grouped insights card (see `InsightsCard`).
struct InsightRow: View {
    let insight: HealthInsight
    var showsDivider: Bool = false

    private var tint: Color {
        switch insight.severity {
        case .positive: return .green
        case .warning:  return .orange
        case .info:     return .secondary
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: insight.severity.symbolName)
                    .font(.subheadline)
                    .foregroundStyle(tint)
                    .frame(width: 20)
                Text(insight.message)
                    .font(.subheadline)
                    .foregroundStyle(.primary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            if showsDivider {
                Divider().padding(.leading, 32).padding(.top, 12)
            }
        }
    }
}

/// Groups readiness insights into one clean card with bullet rows.
struct InsightsCard: View {
    let insights: [HealthInsight]

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Readiness Insights")
                .font(.headline)
            VStack(spacing: 12) {
                ForEach(Array(insights.enumerated()), id: \.element.id) { index, insight in
                    NavigationLink {
                        MetricDetailView(content: .insight(insight))
                    } label: {
                        InsightRow(insight: insight, showsDivider: index < insights.count - 1)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .cardSurface(cornerRadius: 20)
    }
}

#Preview {
    InsightsCard(insights: [
        .init(category: .sleep,    message: "Sleep was close to your baseline.", severity: .positive),
        .init(category: .heart,    message: "HRV is slightly above your 7-day average.", severity: .positive),
        .init(category: .activity, message: "Activity load is moderate today.", severity: .info),
    ])
    .padding()
    .background(Color(.systemBackground))
    .preferredColorScheme(.dark)
}
