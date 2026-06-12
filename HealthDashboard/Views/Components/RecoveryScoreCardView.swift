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
        case .recovered: return Theme.recoveryGreen
        case .normal:    return Theme.recoveryBlue
        case .low:       return Theme.warning
        case .drained:   return Theme.bad
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("RECOVERY")
                .font(.caption.weight(.bold))
                .tracking(1.4)
                .foregroundStyle(.secondary)

            HStack(spacing: 18) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text("\(score.value)")
                            .font(.system(size: 48, weight: .bold, design: .rounded))
                            .foregroundStyle(.primary)
                            .monospacedDigit()
                        Text("/100")
                            .font(.title3.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }
                    StatusPill(text: score.label.rawValue, color: accent)
                    Text(detail)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                RecoveryRingView(score: score.value, accent: accent,
                                 lineWidth: 12, diameter: 116, centerSymbol: "sparkles")
            }
        }
        .glassCard(cornerRadius: Theme.heroRadius, padding: 20)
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
