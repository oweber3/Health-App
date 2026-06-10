import SwiftUI

/// Large recovery summary card shown at the top of the dashboard.
/// A calm circular progress ring with the score and status, paired with a
/// short explanation of the inputs. No decorative graphics or breakdown noise.
struct RecoveryScoreCard: View {

    let score: RecoveryScore

    private let detail = "Based on sleep, HRV, resting heart rate, and activity load"

    // Calm accent: blue/green for healthy states, warmer tones only when low.
    private var accent: Color {
        switch score.label {
        case .recovered: return .green
        case .normal:    return .blue
        case .low:       return .orange
        case .drained:   return .red
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Recovery")
                .font(.headline)
                .foregroundStyle(.primary)

            HStack(spacing: 20) {
                ring

                VStack(alignment: .leading, spacing: 6) {
                    Text(score.label.rawValue)
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(.primary)
                    Text(detail)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 0)
            }
        }
        .cardSurface(cornerRadius: 22, padding: 20)
    }

    private var ring: some View {
        ZStack {
            Circle()
                .stroke(accent.opacity(0.15), lineWidth: 10)
            Circle()
                .trim(from: 0, to: CGFloat(score.value) / 100)
                .stroke(accent, style: StrokeStyle(lineWidth: 10, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.easeOut(duration: 0.8), value: score.value)

            VStack(spacing: 0) {
                Text("\(score.value)")
                    .font(.system(size: 38, weight: .bold, design: .rounded))
                    .foregroundStyle(.primary)
                Text("of 100")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(width: 104, height: 104)
    }
}

#Preview {
    let components = RecoveryComponents(
        sleepScore: 0.85, sleepConsistencyScore: 0.9, restingHRScore: 0.8,
        hrvScore: 0.75, activityLoadScore: 0.6, stepsScore: 0.95
    )
    let score = RecoveryScore(value: 78, label: .normal, components: components, date: Date())
    return RecoveryScoreCard(score: score)
        .padding()
        .background(Color(.systemBackground))
        .preferredColorScheme(.dark)
}
