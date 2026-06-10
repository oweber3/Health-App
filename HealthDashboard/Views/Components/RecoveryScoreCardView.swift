import SwiftUI

struct RecoveryScoreCard: View {
    let score: RecoveryScore

    private var accentColor: Color {
        switch score.label {
        case .recovered: return .green
        case .normal:    return .blue
        case .low:       return .orange
        case .drained:   return .red
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            // Title row
            HStack {
                Label("Body Battery", systemImage: "bolt.heart.fill")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.secondary)
                Spacer()
                Text(score.date.shortDayString)
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }

            Spacer().frame(height: 20)

            // Score dial
            ZStack {
                Circle()
                    .stroke(accentColor.opacity(0.15), lineWidth: 12)
                    .frame(width: 140, height: 140)
                Circle()
                    .trim(from: 0, to: CGFloat(score.value) / 100)
                    .stroke(accentColor, style: StrokeStyle(lineWidth: 12, lineCap: .round))
                    .frame(width: 140, height: 140)
                    .rotationEffect(.degrees(-90))
                    .animation(.easeOut(duration: 1.0), value: score.value)

                VStack(spacing: 2) {
                    Text("\(score.value)")
                        .font(.system(size: 48, weight: .bold, design: .rounded))
                        .foregroundStyle(accentColor)
                    Text(score.label.rawValue)
                        .font(.callout.weight(.medium))
                        .foregroundStyle(.secondary)
                }
            }

            Spacer().frame(height: 20)

            // Component breakdown
            VStack(spacing: 6) {
                ForEach(sortedComponents, id: \.key) { item in
                    ComponentRow(label: item.key, value: item.value,
                                  maxValue: maxWeight(for: item.key),
                                  color: accentColor)
                }
            }
        }
        .padding(18)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 20))
    }

    private var sortedComponents: [(key: String, value: Double)] {
        score.components.weights
            .sorted { $0.value > $1.value }
    }

    private func maxWeight(for key: String) -> Double {
        switch key {
        case "Sleep":       return RecoveryWeights.sleep
        case "Consistency": return RecoveryWeights.sleepConsistency
        case "RHR":         return RecoveryWeights.restingHR
        case "HRV":         return RecoveryWeights.hrv
        case "Activity":    return RecoveryWeights.activityLoad
        case "Steps":       return RecoveryWeights.steps
        default:            return 1
        }
    }
}

private struct ComponentRow: View {
    let label:    String
    let value:    Double
    let maxValue: Double
    let color:    Color

    var body: some View {
        HStack(spacing: 8) {
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
                .frame(width: 72, alignment: .leading)
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(color.opacity(0.12)).frame(height: 6)
                    Capsule().fill(color)
                        .frame(width: max(0, geo.size.width * CGFloat(value / maxValue)), height: 6)
                }
            }
            .frame(height: 6)
            Text(String(format: "%.0f", value))
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
                .frame(width: 28, alignment: .trailing)
        }
    }
}

#Preview {
    let components = RecoveryComponents(
        sleepScore: 0.85,
        sleepConsistencyScore: 0.9,
        restingHRScore: 0.8,
        hrvScore: 0.75,
        activityLoadScore: 0.6,
        stepsScore: 0.95
    )
    let score = RecoveryScore(value: 78, label: .normal, components: components, date: Date())
    return RecoveryScoreCard(score: score)
        .padding()
        .preferredColorScheme(.dark)
}
