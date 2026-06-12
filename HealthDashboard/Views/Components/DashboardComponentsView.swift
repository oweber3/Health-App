import SwiftUI

// MARK: - Dashboard building blocks
//
// The premium dashboard pieces inspired by the reference design: a greeting
// header, the large recovery hero card (ring + status + recovery factors), the
// colorful "at a glance" metric mini-cards, and the insight card. All values
// are passed in from the live view model — nothing is hard-coded outside of
// previews.

// MARK: - Header

/// Greeting + date with a circular sync button and a small freshness chip.
struct DashboardHeaderView: View {
    var name: String = "Owen"
    var isLoading: Bool
    var lastUpdated: Date? = nil
    var onRefresh: () -> Void

    private var greeting: String {
        switch Calendar.current.component(.hour, from: Date()) {
        case 5..<12:  return "Good morning"
        case 12..<17: return "Good afternoon"
        case 17..<22: return "Good evening"
        default:      return "Good night"
        }
    }

    private var dateText: String {
        let f = DateFormatter()
        f.dateFormat = "MMMM d  •  EEEE"
        return f.string(from: Date())
    }

    var body: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 6) {
                Text("\(greeting), \(name) 👋")
                    .font(.system(.largeTitle, design: .rounded, weight: .bold))
                    .foregroundStyle(.primary)
                    .minimumScaleFactor(0.7)
                    .lineLimit(2)
                Text(dateText)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                if let lastUpdated {
                    Label("Updated \(lastUpdated.timeString)", systemImage: "checkmark.seal.fill")
                        .font(.caption2)
                        .foregroundStyle(Theme.recoveryGreen.opacity(0.9))
                }
            }
            Spacer(minLength: 8)

            Button(action: onRefresh) {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(.primary)
                    .frame(width: 44, height: 44)
                    .background(
                        Circle().fill(.ultraThinMaterial)
                            .overlay(Circle().strokeBorder(Theme.cardBorder, lineWidth: 1))
                    )
                    .rotationEffect(.degrees(isLoading ? 360 : 0))
                    .animation(isLoading
                               ? .linear(duration: 1).repeatForever(autoreverses: false)
                               : .default, value: isLoading)
            }
            .buttonStyle(.plain)
            .disabled(isLoading)
            .accessibilityLabel("Sync health data")
        }
    }
}

// MARK: - Recovery hero card

/// The dashboard's centerpiece: recovery ring + score + status pill + summary,
/// with a recovery-factors row (Strain / Fatigue / Illness Signal) along the
/// bottom. Each region links into the existing `MetricDetailView` system.
struct RecoveryHeroCard: View {
    let result: HealthStatusResult

    private var accent: Color { Color(statusColorName: result.status.colorName) }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            // Header row
            HStack {
                Text("RECOVERY")
                    .font(.caption.weight(.bold))
                    .tracking(1.4)
                    .foregroundStyle(.secondary)
                Spacer()
                NavigationLink {
                    MetricDetailView(content: .recovery(result))
                } label: {
                    Image(systemName: "info.circle")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }

            // Score + ring
            NavigationLink {
                MetricDetailView(content: .recovery(result))
            } label: {
                HStack(alignment: .center, spacing: 14) {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(alignment: .firstTextBaseline, spacing: 4) {
                            Text("\(result.recoveryScore)")
                                .font(.system(size: 56, weight: .bold, design: .rounded))
                                .foregroundStyle(.primary)
                                .monospacedDigit()
                            Text("/100")
                                .font(.title3.weight(.semibold))
                                .foregroundStyle(.secondary)
                        }
                        Text("Readiness Score")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(.secondary)
                        StatusPill(text: result.statusLabel, color: accent)
                    }
                    Spacer(minLength: 0)
                    RecoveryRingView(score: result.recoveryScore,
                                     accent: accent,
                                     lineWidth: 13,
                                     diameter: 132,
                                     centerSymbol: "sparkles")
                }
            }
            .buttonStyle(.plain)

            Text(result.summary)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            Divider().overlay(Theme.cardBorder)

            // Recovery factors
            HStack(spacing: 10) {
                factor(title: "Strain", value: result.strainScore,
                       symbol: "flame.fill", detail: .strain(result))
                factorDivider
                factor(title: "Fatigue", value: result.fatigueScore,
                       symbol: "battery.25", detail: .fatigue(result))
                factorDivider
                factor(title: "Illness", value: result.illnessSignalScore,
                       symbol: "waveform.path.ecg", detail: .illnessSignal(result))
            }
        }
        .glassCard(cornerRadius: Theme.heroRadius, padding: 20)
    }

    private var factorDivider: some View {
        Rectangle().fill(Theme.cardBorder).frame(width: 1, height: 40)
    }

    private func factor(title: String, value: Int, symbol: String,
                        detail: MetricDetailContent) -> some View {
        let tint = Self.loadTint(value)
        return NavigationLink {
            MetricDetailView(content: detail)
        } label: {
            VStack(spacing: 6) {
                Image(systemName: symbol)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(tint)
                    .frame(width: 30, height: 30)
                    .background(Circle().fill(tint.opacity(0.15)))
                Text(title)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                Text(Self.loadLabel(value))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.primary)
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.plain)
    }

    /// Lower-is-better load scale (matches the engine's fatigue/strain/illness).
    static func loadTint(_ value: Int) -> Color {
        switch value {
        case ..<34:   return Theme.recoveryGreen
        case 34..<67: return Theme.warning
        default:      return Theme.bad
        }
    }

    static func loadLabel(_ value: Int) -> String {
        switch value {
        case ..<34:   return "Low"
        case 34..<67: return "Moderate"
        default:      return "High"
        }
    }
}

// MARK: - Metric mini card

/// A colorful "at a glance" tile: glowing circular icon, uppercase label, large
/// value, status text, optional comparison, and a thin decorative accent line.
/// Tapping is handled by the caller (wrap in a NavigationLink).
struct MetricMiniCard: View {
    let title: String
    let value: String
    var unit: String = ""
    let symbol: String
    var color: Color = Theme.activity
    var status: String? = nil
    var comparison: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                GlowIcon(systemName: symbol, color: color, size: 34)
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(.tertiary)
            }

            Text(title.uppercased())
                .font(.caption2.weight(.bold))
                .tracking(0.8)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)

            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(value)
                    .font(.system(.title2, design: .rounded, weight: .bold))
                    .foregroundStyle(.primary)
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                if !unit.isEmpty {
                    Text(unit)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }

            if let status {
                Text(status)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(color)
            }
            if let comparison {
                Text(comparison)
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }

            // Decorative accent line (style only — not a data series).
            Capsule()
                .fill(Theme.accentGradient(color))
                .frame(height: 3)
                .frame(maxWidth: .infinity, alignment: .leading)
                .opacity(0.8)
        }
        .frame(maxWidth: .infinity, minHeight: 150, alignment: .leading)
        .glassCard(cornerRadius: Theme.cardRadius, padding: 16)
    }
}

// MARK: - Insight card

/// Wide glass card with a soft teal/blue glow, an icon, an "INSIGHT" label, a
/// short plain-English message, and a trailing chevron.
struct InsightCardView: View {
    var label: String = "INSIGHT"
    let message: String
    var symbol: String = "sparkles"
    var color: Color = Theme.hrv

    var body: some View {
        HStack(spacing: 14) {
            GlowIcon(systemName: symbol, color: color, size: 44)
            VStack(alignment: .leading, spacing: 4) {
                Text(label)
                    .font(.caption2.weight(.bold))
                    .tracking(1.2)
                    .foregroundStyle(color)
                Text(message)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.primary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 4)
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.bold))
                .foregroundStyle(.tertiary)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous)
                .fill(.ultraThinMaterial)
                .overlay(
                    RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous)
                        .fill(LinearGradient(colors: [color.opacity(0.16), .clear],
                                             startPoint: .leading, endPoint: .trailing))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous)
                        .strokeBorder(color.opacity(0.25), lineWidth: 1)
                )
                .shadow(color: color.opacity(0.18), radius: 16, x: 0, y: 8)
        }
    }
}

#Preview {
    ScrollView {
        VStack(spacing: 16) {
            DashboardHeaderView(isLoading: false, lastUpdated: Date()) {}
            RecoveryHeroCard(result: MockHealthData.healthStatusResult)
            HStack {
                MetricMiniCard(title: "Sleep", value: "7h 23m", symbol: "bed.double.fill",
                               color: Theme.sleep, status: "Good")
                MetricMiniCard(title: "Resting HR", value: "52", unit: "bpm",
                               symbol: "heart.fill", color: Theme.heart,
                               status: "Excellent", comparison: "-3 vs avg")
            }
            InsightCardView(message: "Your HRV is trending up this week. Great recovery!")
        }
        .padding()
    }
    .background(ScreenBackground())
    .preferredColorScheme(.dark)
}
