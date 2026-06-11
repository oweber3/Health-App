import SwiftUI

// MARK: - Health Status cards
//
// Presentation only. All numbers come from a `HealthStatusResult` produced by
// `HealthStatusEngine`; these views never compute scores themselves.

// Maps the engine's named colors to SwiftUI colors so the calculation layer
// stays UI-framework agnostic.
extension Color {
    init(statusColorName name: String) {
        switch name {
        case "green":  self = .green
        case "blue":   self = .blue
        case "teal":   self = .teal
        case "indigo": self = .indigo
        case "orange": self = .orange
        case "red":    self = .red
        case "pink":   self = .pink
        default:       self = .secondary
        }
    }
}

// MARK: - Recovery / Body Battery card

/// Top dashboard card: recovery ring, Body Battery, status label, confidence,
/// and a one-sentence explanation.
struct RecoveryStatusCard: View {
    let result: HealthStatusResult

    private var accent: Color { Color(statusColorName: result.status.colorName) }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                Text("Recovery")
                    .font(.headline)
                Spacer()
                ConfidenceChip(confidence: result.confidence)
            }

            NavigationLink {
                MetricDetailView(content: .recovery(result))
            } label: {
                HStack(spacing: 20) {
                    ring

                    VStack(alignment: .leading, spacing: 6) {
                        Text(result.statusLabel)
                            .font(.title3.weight(.semibold))
                            .foregroundStyle(.primary)
                        Text(result.summary)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                }
            }
            .buttonStyle(.plain)

            NavigationLink {
                MetricDetailView(content: .bodyBattery(result))
            } label: {
                BodyBatteryBar(value: result.bodyBattery)
            }
            .buttonStyle(.plain)
        }
        .cardSurface(cornerRadius: 22, padding: 20)
    }

    private var ring: some View {
        ZStack {
            Circle()
                .stroke(accent.opacity(0.15), lineWidth: 10)
            Circle()
                .trim(from: 0, to: CGFloat(result.recoveryScore) / 100)
                .stroke(accent, style: StrokeStyle(lineWidth: 10, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.easeOut(duration: 0.8), value: result.recoveryScore)

            VStack(spacing: 0) {
                Text("\(result.recoveryScore)")
                    .font(.system(size: 38, weight: .bold, design: .rounded))
                Text("of 100")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(width: 104, height: 104)
    }
}

/// Small horizontal Body Battery meter.
private struct BodyBatteryBar: View {
    let value: Int

    private var tint: Color {
        switch value {
        case 70...100: return .green
        case 40..<70:  return .teal
        case 20..<40:  return .orange
        default:       return .red
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Label("Body Battery", systemImage: "bolt.fill")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Spacer()
                Text("\(value)")
                    .font(.subheadline.weight(.semibold).monospacedDigit())
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color(.tertiarySystemBackground))
                    Capsule()
                        .fill(tint)
                        .frame(width: max(6, geo.size.width * CGFloat(value) / 100))
                        .animation(.easeOut(duration: 0.6), value: value)
                }
            }
            .frame(height: 10)
        }
    }
}

/// Confidence pill (Low / Medium / High).
private struct ConfidenceChip: View {
    let confidence: StatusConfidence

    private var tint: Color {
        switch confidence {
        case .high:   return .green
        case .medium: return .teal
        case .low:    return .orange
        }
    }

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: "gauge.with.dots.needle.33percent")
                .font(.caption2)
            Text("\(confidence.displayName) confidence")
                .font(.caption.weight(.medium))
        }
        .foregroundStyle(tint)
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(tint.opacity(0.15), in: Capsule())
    }
}

// MARK: - Today's Status card

/// Fatigue / Strain / Possible illness signal at a glance.
struct TodayStatusCard: View {
    let result: HealthStatusResult

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Today's Status")
                .font(.headline)

            NavigationLink {
                MetricDetailView(content: .fatigue(result))
            } label: {
                StatRow(title: "Fatigue", value: result.fatigueScore,
                        symbol: "battery.25", scale: .higherIsWorse)
            }
            .buttonStyle(.plain)
            Divider()
            NavigationLink {
                MetricDetailView(content: .strain(result))
            } label: {
                StatRow(title: "Strain", value: result.strainScore,
                        symbol: "flame.fill", scale: .higherIsWorse)
            }
            .buttonStyle(.plain)
            Divider()
            NavigationLink {
                MetricDetailView(content: .illnessSignal(result))
            } label: {
                StatRow(title: "Possible illness signal", value: result.illnessSignalScore,
                        symbol: "waveform.path.ecg", scale: .higherIsWorse)
            }
            .buttonStyle(.plain)
        }
        .cardSurface(cornerRadius: 20)
    }
}

private struct StatRow: View {
    enum Scale { case higherIsWorse }
    let title: String
    let value: Int
    let symbol: String
    let scale: Scale

    private var tint: Color {
        switch value {
        case ..<34:   return .green
        case 34..<67: return .orange
        default:      return .red
        }
    }

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: symbol)
                .font(.subheadline)
                .foregroundStyle(tint)
                .frame(width: 22)
            Text(title)
                .font(.subheadline)
            Spacer()
            Text("\(value)")
                .font(.subheadline.weight(.semibold).monospacedDigit())
                .foregroundStyle(.primary)
            Text("/100")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}

// MARK: - Why? card

/// Explains the top factors behind today's status.
struct WhyFactorsCard: View {
    let insights: [HealthStatusInsight]

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Why?")
                .font(.headline)
            VStack(spacing: 12) {
                ForEach(Array(insights.enumerated()), id: \.element.id) { index, insight in
                    NavigationLink {
                        MetricDetailView(content: .statusInsight(insight))
                    } label: {
                        StatusInsightRow(insight: insight,
                                         showsDivider: index < insights.count - 1)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .cardSurface(cornerRadius: 20)
    }
}

struct StatusInsightRow: View {
    let insight: HealthStatusInsight
    var showsDivider: Bool = false

    private var tint: Color { Color(statusColorName: insight.severity.colorName) }

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: insight.symbolName)
                    .font(.subheadline)
                    .foregroundStyle(tint)
                    .frame(width: 22)
                VStack(alignment: .leading, spacing: 2) {
                    Text(insight.title)
                        .font(.subheadline.weight(.medium))
                    Text(insight.detail)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            if showsDivider {
                Divider().padding(.leading, 34).padding(.top, 12)
            }
        }
    }
}

// MARK: - Preview

#Preview {
    ScrollView {
        VStack(spacing: 14) {
            RecoveryStatusCard(result: MockHealthData.healthStatusResult)
            TodayStatusCard(result: MockHealthData.healthStatusResult)
            WhyFactorsCard(insights: MockHealthData.healthStatusResult.insights)
        }
        .padding()
    }
    .background(Color(.systemBackground))
    .preferredColorScheme(.dark)
}
