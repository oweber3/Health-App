import SwiftUI

// MARK: - Readiness insights (merged)
//
// The standalone "Readiness Insights" card that previously lived here has been
// merged into `MainFactorsCard` (see MainFactorsCard.swift), which now combines
// the old "Why?" status factors and these readiness insights into one
// scannable "Main Factors" section on the Dashboard.
//
// `InsightRow` is kept as a small, reusable bullet row in case other surfaces
// want to render a single `HealthInsight`.

/// A single readiness insight rendered as a calm, bullet-style row.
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
                    .accessibilityHidden(true)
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

#Preview {
    VStack(spacing: 12) {
        InsightRow(insight: .init(category: .sleep, message: "Sleep was close to your baseline.", severity: .positive))
        InsightRow(insight: .init(category: .heart, message: "HRV is slightly above your 7-day average.", severity: .positive))
    }
    .padding()
    .background(Color(.systemBackground))
}
