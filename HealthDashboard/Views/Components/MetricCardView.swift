import SwiftUI

// Generic metric tile used throughout the dashboard
struct MetricCard: View {
    let title:    String
    let value:    String
    let unit:     String
    let symbol:   String
    var color:    Color = .blue
    var subtitle: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Image(systemName: symbol)
                    .font(.subheadline)
                    .foregroundStyle(color)
                Text(title)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            HStack(alignment: .lastTextBaseline, spacing: 3) {
                Text(value)
                    .font(.system(.title, design: .rounded, weight: .semibold))
                Text(unit)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            if let sub = subtitle {
                Text(sub)
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
    }
}

// Two-column grid of MetricCards
struct MetricGrid<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
            content
        }
    }
}

// Section header style
struct SectionHeader: View {
    let title: String

    var body: some View {
        Text(title)
            .font(.title3.bold())
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// Placeholder card when data is unavailable
struct NoDataCard: View {
    let message: String

    var body: some View {
        HStack {
            Image(systemName: "questionmark.circle")
                .foregroundStyle(.secondary)
            Text(message)
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
    }
}

#Preview {
    VStack(spacing: 12) {
        MetricGrid {
            MetricCard(title: "Resting HR", value: "58", unit: "bpm",
                       symbol: "heart.fill", color: .red, subtitle: "↓ 2 bpm")
            MetricCard(title: "HRV", value: "42", unit: "ms",
                       symbol: "waveform.path.ecg", color: .green)
            MetricCard(title: "Steps", value: "8,432", unit: "steps",
                       symbol: "figure.walk", color: .orange)
            MetricCard(title: "Sleep", value: "7h 20m", unit: "",
                       symbol: "moon.fill", color: .indigo)
        }
        NoDataCard(message: "No sleep data available")
    }
    .padding()
}
