import SwiftUI

// MARK: - Shared card styling
//
// A single, consistent surface used throughout the app so every card
// shares the same material, corner radius, and padding. Uses system
// colors so it adapts naturally to light and dark mode.

extension View {
    /// Standard card surface — now a translucent "glass" card (ultra-thin
    /// material + hairline border + soft shadow) from the shared design system.
    /// Every card in the app routes through here, so the premium look stays
    /// consistent everywhere. Default radius bumped to the design-system value.
    func cardSurface(cornerRadius: CGFloat = Theme.cardRadius, padding: CGFloat = Theme.cardPadding) -> some View {
        self
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassCardBackground(cornerRadius: cornerRadius)
    }
}

// MARK: - Metric tile

/// Compact metric tile used in the two-column dashboard grid and detail tabs.
/// The value is always rendered in `.primary`; color is applied sparingly to
/// the small leading symbol only, keeping the layout calm and readable.
struct MetricCard: View {
    let title:    String
    let value:    String
    var unit:     String = ""
    let symbol:   String
    var color:    Color = .blue
    var subtitle: String? = nil

    @AppStorage(AppSettingsKey.cardDensity) private var densityRaw = CardDensity.normal.rawValue
    private var density: CardDensity { CardDensity(rawValue: densityRaw) ?? .normal }

    var body: some View {
        VStack(alignment: .leading, spacing: density.isCompact ? 8 : 12) {
            HStack(spacing: 8) {
                GlowIcon(systemName: symbol, color: color, size: density.isCompact ? 28 : 32)
                Text(title.uppercased())
                    .font(.caption2.weight(.bold))
                    .tracking(0.6)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Spacer(minLength: 0)
            }

            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(value)
                    .font(.system(.title2, design: .rounded, weight: .bold))
                    .foregroundStyle(.primary)
                    .monospacedDigit()
                if !unit.isEmpty {
                    Text(unit)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }

            // Keep the value visible in compact mode; only the optional
            // subtitle is dropped to shorten the card.
            if let subtitle, !density.isCompact {
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(color)
            }
        }
        .frame(maxWidth: .infinity, minHeight: density.metricCardMinHeight, alignment: .leading)
        .cardSurface(cornerRadius: Theme.cardRadius, padding: density.cardPadding)
    }
}

// MARK: - Two-column grid

struct MetricGrid<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        LazyVGrid(
            columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)],
            spacing: 12
        ) {
            content
        }
    }
}

// MARK: - Section header

struct SectionHeader: View {
    let title: String

    var body: some View {
        Text(title)
            .font(.title3.weight(.semibold))
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Placeholder card

struct NoDataCard: View {
    let message: String

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "minus.circle")
                .foregroundStyle(.secondary)
            Text(message)
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Spacer(minLength: 0)
        }
        .cardSurface()
    }
}

#Preview {
    ScrollView {
        VStack(spacing: 12) {
            MetricGrid {
                MetricCard(title: "Resting Heart Rate", value: "56", unit: "bpm",
                           symbol: "heart.fill", color: .pink, subtitle: "7-day avg 58")
                MetricCard(title: "HRV", value: "44", unit: "ms",
                           symbol: "waveform.path.ecg", color: .green)
                MetricCard(title: "Steps", value: "8,241",
                           symbol: "figure.walk", color: .blue)
                MetricCard(title: "Sleep", value: "7h 22m",
                           symbol: "bed.double.fill", color: .indigo)
            }
            NoDataCard(message: "No sleep data available")
        }
        .padding()
    }
    .background(Color(.systemBackground))
}
