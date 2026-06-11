import SwiftUI

// MARK: - HealthEmptyStateView
//
// A reusable, friendly empty / missing-data state. Instead of a bare
// "No data" line, it explains *why* data might be missing (device, permission,
// timing) and — where useful — offers an action. Wording is intentionally
// cautious and never makes medical claims.
//
// All explanatory lines are optional, so the same component covers everything
// from a simple "no steps today" note to a full permission-needed explanation.

struct HealthEmptyStateView: View {
    let title: String
    let message: String
    var icon: String = "questionmark.circle"

    /// Optional supporting lines. Each renders as its own labeled row when set.
    var missingPermissionText: String? = nil
    var deviceRequirementText: String? = nil
    var fixLocationText: String? = nil
    var timingText: String? = nil

    /// Optional source / requirement footnote (e.g. "Source: Apple Health").
    var sourceText: String? = nil

    /// Optional call-to-action button.
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                Image(systemName: icon)
                    .font(.title3)
                    .foregroundStyle(.secondary)
                    .frame(width: 28)
                    .accessibilityHidden(true)
                Text(title)
                    .font(.headline)
                    .foregroundStyle(.primary)
                Spacer(minLength: 0)
            }

            Text(message)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            if hasDetailRows {
                VStack(alignment: .leading, spacing: 8) {
                    detailRow(icon: "lock.shield", text: missingPermissionText)
                    detailRow(icon: "applewatch", text: deviceRequirementText)
                    detailRow(icon: "gearshape", text: fixLocationText)
                    detailRow(icon: "clock", text: timingText)
                }
                .padding(.top, 2)
            }

            if let sourceText {
                Text(sourceText)
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
                    .padding(.top, 2)
            }

            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .font(.subheadline.weight(.semibold))
                    .padding(.top, 4)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface()
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilityText)
    }

    private var hasDetailRows: Bool {
        missingPermissionText != nil || deviceRequirementText != nil
            || fixLocationText != nil || timingText != nil
    }

    @ViewBuilder
    private func detailRow(icon: String, text: String?) -> some View {
        if let text {
            HStack(alignment: .top, spacing: 8) {
                Image(systemName: icon)
                    .font(.caption)
                    .foregroundStyle(.tertiary)
                    .frame(width: 18)
                    .accessibilityHidden(true)
                Text(text)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    /// One combined sentence so VoiceOver reads the state clearly.
    private var accessibilityText: String {
        var parts = [title, message]
        for line in [missingPermissionText, deviceRequirementText, fixLocationText, timingText, sourceText] {
            if let line { parts.append(line) }
        }
        return parts.joined(separator: ". ")
    }
}

// MARK: - Common presets
//
// Centralized copy for the standard empty states so the same wording is reused
// across tabs (Dashboard, Sleep, Heart, Activity, Baseline).

extension HealthEmptyStateView {

    static func openHealthApp() {
        if let url = URL(string: "x-apple-health://") {
            UIApplication.shared.open(url)
        }
    }

    static var sleep: HealthEmptyStateView {
        HealthEmptyStateView(
            title: "No sleep data yet",
            message: "Sleep data usually appears after wearing Apple Watch overnight.",
            icon: "bed.double.fill",
            deviceRequirementText: "Requires Apple Watch or another sleep source connected to Apple Health.",
            fixLocationText: "Check Health app → Sharing → Apps → Health Dashboard.",
            timingText: "You may need one full night of data before this appears.",
            sourceText: "Source: Apple Health · Best with Apple Watch overnight",
            actionTitle: "Open Health App",
            action: openHealthApp)
    }

    static var hrv: HealthEmptyStateView {
        HealthEmptyStateView(
            title: "No HRV data yet",
            message: "HRV is usually recorded by Apple Watch during sleep or mindfulness sessions.",
            icon: "waveform.path.ecg",
            deviceRequirementText: "Requires Apple Watch or another HRV source.",
            fixLocationText: "Check Health app permissions and make sure HRV is enabled.",
            timingText: "More overnight data improves baseline accuracy.",
            sourceText: "Source: Apple Health · Best with Apple Watch overnight")
    }

    static var restingHR: HealthEmptyStateView {
        HealthEmptyStateView(
            title: "No resting heart rate data",
            message: "Resting heart rate requires heart data from Apple Watch or another connected source.",
            icon: "heart.fill",
            fixLocationText: "Check Apple Health permissions for Heart Rate and Resting Heart Rate.",
            sourceText: "Source: Apple Health")
    }

    static var steps: HealthEmptyStateView {
        HealthEmptyStateView(
            title: "No step data today",
            message: "Steps come from iPhone motion data, Apple Watch, or another connected source.",
            icon: "figure.walk",
            fixLocationText: "Check Motion & Fitness permissions and Apple Health sharing.",
            sourceText: "Source: Apple Health")
    }

    static var activeEnergy: HealthEmptyStateView {
        HealthEmptyStateView(
            title: "No active energy data",
            message: "Active energy usually comes from Apple Watch or workout/activity tracking.",
            icon: "flame.fill",
            deviceRequirementText: "Apple Watch gives the most complete active energy data.",
            sourceText: "Source: Apple Health")
    }

    static var baseline: HealthEmptyStateView {
        HealthEmptyStateView(
            title: "Building your baseline",
            message: "The app needs several days of sleep, heart, and activity data to compare today against your normal.",
            icon: "chart.xyaxis.line",
            timingText: "Baseline confidence improves after 7–14 days of consistent data.",
            sourceText: "Needs 7–14 days for a stronger baseline")
    }

    static var permissionNeeded: HealthEmptyStateView {
        HealthEmptyStateView(
            title: "Health permission needed",
            message: "Open the Health app or iOS Settings and allow this app to read the required categories.",
            icon: "lock.shield",
            missingPermissionText: "Without read access the app can't show your sleep, heart, and activity trends.",
            fixLocationText: "Health app → Sharing → Apps → Health Dashboard.",
            actionTitle: "Open Health App",
            action: openHealthApp)
    }
}

#Preview {
    ScrollView {
        VStack(spacing: 14) {
            HealthEmptyStateView.sleep
            HealthEmptyStateView.steps
            HealthEmptyStateView.baseline
            HealthEmptyStateView.permissionNeeded
        }
        .padding()
    }
    .background(Color(.systemBackground))
}
