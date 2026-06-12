import SwiftUI

// MARK: - HealthStatusExplanationView
//
// Explains how the Recovery / Body Battery / status estimates work and — most
// importantly — makes the safety disclaimer explicit: these are personal-trend
// estimates, not a medical diagnosis.

struct HealthStatusExplanationView: View {
    var body: some View {
        List {
            disclaimerSection
            howItWorksSection
            scoresSection
            confidenceSection
            tuningSection
        }
        .scrollContentBackground(.hidden)
        .background(ScreenBackground())
        .listRowBackground(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(.ultraThinMaterial)
                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Theme.cardTint))
                .padding(.vertical, 2)
        )
        .navigationTitle("About Your Status")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
    }

    // MARK: Disclaimer (most important)

    private var disclaimerSection: some View {
        Section {
            VStack(alignment: .leading, spacing: 10) {
                Label("Not a medical diagnosis", systemImage: "exclamationmark.shield.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.orange)

                Text("These scores are personal trend estimates only. They compare today against your own recent baseline — they do not diagnose any medical condition and are not medical advice.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                Text("A “possible illness signal” means your data is outside your usual baseline, not that you are sick. If you feel unwell, talk to a qualified healthcare professional.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .padding(.vertical, 4)
        }
    }

    // MARK: How it works

    private var howItWorksSection: some View {
        Section("How It Works") {
            VStack(alignment: .leading, spacing: 8) {
                Text("Instead of generic “normal” numbers, the app learns your personal baseline over the last \(BaselineWindow.fourteenDay.days) days and measures how far today sits from it:")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                Text("z = (today − your average) ÷ your variation")
                    .font(.footnote.monospaced())
                    .foregroundStyle(.primary)
                    .padding(8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color(.tertiarySystemBackground), in: RoundedRectangle(cornerRadius: 8))

                Text("Resting heart rate, HRV, sleep duration, sleep consistency, and activity load are each compared this way, then combined into the scores below.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .padding(.vertical, 4)
        }
    }

    // MARK: Scores

    private var scoresSection: some View {
        Section("What The Scores Mean") {
            ForEach(scoreRows, id: \.0) { row in
                VStack(alignment: .leading, spacing: 2) {
                    Text(row.0).font(.subheadline.weight(.medium))
                    Text(row.1).font(.caption).foregroundStyle(.secondary)
                }
                .padding(.vertical, 2)
            }
        }
    }

    private var scoreRows: [(String, String)] {[
        ("Recovery (0–100)",       "How recovered you are vs your baseline. Higher is better."),
        ("Body Battery (0–100)",   "Estimated available energy from sleep recharge minus activity drain."),
        ("Fatigue (0–100)",        "How tired the data looks. Higher means more fatigue."),
        ("Strain (0–100)",         "Physical load from today's activity vs your usual."),
        ("Illness signal (0–100)", "How far the data drifts from your baseline. A trend signal only."),
    ]}

    // MARK: Confidence

    private var confidenceSection: some View {
        Section("Confidence & Missing Data") {
            VStack(alignment: .leading, spacing: 8) {
                Text("Confidence depends on how much baseline history is available:")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                bullet("Low — fewer than \(BaselineWindow.minimumValidDays) baseline days, or a key metric is missing today.")
                bullet("Medium — 5–13 days of baseline.")
                bullet("High — 14+ days with sleep, HRV, and resting heart rate available.")
                Text("Missing data lowers confidence. With too little history the app says “Not enough baseline data” and scores neutrally rather than guessing.")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
                    .padding(.top, 2)
            }
            .padding(.vertical, 4)
        }
    }

    // MARK: Tuning

    private var tuningSection: some View {
        Section("Adjusting The Formula") {
            Text("All weights live in ScoreWeights inside RecoveryScoreCalculator.swift and the thresholds in HealthStatusEngine.swift. They can be tuned later without changing the rest of the app.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .padding(.vertical, 2)
        }
    }

    private func bullet(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Text("•").foregroundStyle(.secondary)
            Text(text).font(.subheadline).foregroundStyle(.secondary)
        }
    }
}

#Preview {
    NavigationStack {
        HealthStatusExplanationView()
    }
    .preferredColorScheme(.dark)
}
