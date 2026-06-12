import SwiftUI

// MARK: - RecoveryRingView
//
// The polished readiness/recovery ring used on the Dashboard hero card and the
// recovery detail header. An angular purple → blue → green gradient track with a
// soft glow, a faint background track, and a center value/icon. The trim
// animates up from zero when the ring appears.

struct RecoveryRingView: View {
    /// 0–100 score that fills the ring.
    let score: Int
    /// Accent used for the glow + center number (usually the status color).
    var accent: Color = Theme.recoveryGreen
    var lineWidth: CGFloat = 14
    var diameter: CGFloat = 150
    /// Optional SF Symbol shown faintly behind the number.
    var centerSymbol: String? = nil
    /// When false the ring renders fully filled (e.g. static previews).
    var animated: Bool = true
    /// Overrides the recovery gradient with one solid color (sleep score etc.).
    var solidTint: Color? = nil
    /// Small caption under the number ("of 100" by default, "SCORE" etc.).
    var caption: String = "of 100"

    @State private var animatedTrim: CGFloat = 0

    private var target: CGFloat { CGFloat(max(0, min(100, score))) / 100 }

    var body: some View {
        ZStack {
            // Soft glow behind the ring.
            Circle()
                .fill(accent.opacity(0.18))
                .blur(radius: 26)
                .padding(lineWidth)

            // Background track.
            Circle()
                .stroke(Color.white.opacity(0.08), lineWidth: lineWidth)

            // Gradient (or solid tint) progress.
            Circle()
                .trim(from: 0, to: animatedTrim)
                .stroke(solidTint.map(AnyShapeStyle.init) ?? AnyShapeStyle(Theme.recoveryRing),
                        style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .shadow(color: accent.opacity(0.5), radius: 6)

            // Center content.
            VStack(spacing: 2) {
                if let centerSymbol {
                    Image(systemName: centerSymbol)
                        .font(.system(size: diameter * 0.13, weight: .semibold))
                        .foregroundStyle(accent.opacity(0.9))
                        .padding(.bottom, 2)
                }
                Text("\(score)")
                    .font(.system(size: diameter * 0.30, weight: .bold, design: .rounded))
                    .foregroundStyle(.primary)
                    .monospacedDigit()
                Text(caption)
                    .font(.system(size: diameter * 0.075, weight: .medium))
                    .foregroundStyle(.secondary)
            }
        }
        .frame(width: diameter, height: diameter)
        .onAppear {
            guard animated else { animatedTrim = target; return }
            animatedTrim = 0
            withAnimation(.easeOut(duration: 1.0)) { animatedTrim = target }
        }
        .onChange(of: score) { _, _ in
            withAnimation(.easeOut(duration: 0.8)) { animatedTrim = target }
        }
        .accessibilityElement()
        .accessibilityLabel("Recovery score \(score) of 100")
    }
}

#Preview {
    ZStack {
        ScreenBackground()
        HStack(spacing: 24) {
            RecoveryRingView(score: 84, accent: Theme.recoveryGreen, centerSymbol: "leaf.fill")
            RecoveryRingView(score: 42, accent: Theme.warning, lineWidth: 10, diameter: 110)
        }
    }
    .preferredColorScheme(.dark)
}
