import SwiftUI

struct InsightRow: View {
    let insight: HealthInsight

    private var color: Color {
        switch insight.severity {
        case .positive: return .green
        case .warning:  return .orange
        case .info:     return .blue
        }
    }

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: insight.severity.symbolName)
                .font(.body)
                .foregroundStyle(color)
                .frame(width: 22)
            Text(insight.message)
                .font(.subheadline)
                .foregroundStyle(.primary)
                .multilineTextAlignment(.leading)
            Spacer(minLength: 0)
        }
        .padding(14)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14))
    }
}

#Preview {
    VStack(spacing: 8) {
        InsightRow(insight: .init(category: .heart,
                                   message: "Resting heart rate is elevated by 8 bpm compared to your 7-day average.",
                                   severity: .warning))
        InsightRow(insight: .init(category: .sleep,
                                   message: "Good sleep duration last night.",
                                   severity: .positive))
        InsightRow(insight: .init(category: .activity,
                                   message: "Low step count so far today.",
                                   severity: .info))
    }
    .padding()
}
