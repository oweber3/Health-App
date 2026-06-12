import SwiftUI

// MARK: - Design System
//
// A single source of truth for the app's premium dark "glassmorphism" look:
// deep navy → black gradient backgrounds, translucent glass cards with soft
// hairline borders and glow, colorful metric accents, and a polished recovery
// ring. Every screen and component reads its colors, radii, spacing, and
// surfaces from here so the whole app feels like one coherent design language.
//
// The tokens are dark-first (that's the showcase) but the screen background and
// glass surfaces also degrade gracefully in Light mode, and text keeps using
// semantic colors so it stays readable in either appearance.

enum Theme {

    // MARK: Accent / metric colors

    /// Recovery ring stops — purple → blue → green.
    static let recoveryPurple = Color(hex: 0x7B61FF)
    static let recoveryBlue   = Color(hex: 0x36B8FF)
    static let recoveryGreen  = Color(hex: 0x35E58A)

    /// Per-metric accents (kept close to the existing SwiftUI palette so the
    /// rest of the app stays consistent, just a touch more vivid for glow).
    static let sleep   = Color(hex: 0x8B7CFF)   // sleep purple/blue
    static let heart   = Color(hex: 0xFF5E7E)   // resting HR pink/red
    static let hrv     = Color(hex: 0x35E5C8)   // HRV teal
    static let steps   = Color(hex: 0x35E58A)   // steps green
    static let energy  = Color(hex: 0xFF9F43)   // active energy orange
    static let activity = Color(hex: 0x36B8FF)  // activity blue

    static let warning = Color(hex: 0xFFA63D)   // caution orange
    static let bad     = Color(hex: 0xFF5C5C)   // poor / high red
    static let neutral = Color(hex: 0x9AA3B2)   // muted blue-gray

    // MARK: Surfaces

    /// Subtle brightening tint layered over `.ultraThinMaterial` for glass cards.
    static let cardTint   = Color.white.opacity(0.045)
    /// Hairline border that catches the light at a card's edge.
    static let cardBorder = Color.white.opacity(0.10)
    /// Soft drop shadow under floating cards.
    static let cardShadow = Color.black.opacity(0.45)

    // MARK: Radii

    static let cardRadius:  CGFloat = 24
    static let heroRadius:  CGFloat = 28
    static let smallRadius: CGFloat = 16
    static let pillRadius:  CGFloat = 14

    // MARK: Spacing

    static let screenPadding: CGFloat = 16
    static let cardPadding:   CGFloat = 18
    static let sectionGap:    CGFloat = 18
    /// Extra bottom inset so scroll content clears the floating tab bar.
    static let tabBarClearance: CGFloat = 96

    // MARK: Gradients

    /// The angular gradient used by recovery / readiness rings.
    static let recoveryRing = AngularGradient(
        gradient: Gradient(colors: [
            recoveryPurple, recoveryBlue, recoveryGreen, recoveryGreen, recoveryPurple
        ]),
        center: .center,
        startAngle: .degrees(0),
        endAngle: .degrees(360)
    )

    /// A horizontal accent gradient for a given metric color.
    static func accentGradient(_ color: Color) -> LinearGradient {
        LinearGradient(colors: [color, color.opacity(0.55)],
                       startPoint: .topLeading, endPoint: .bottomTrailing)
    }
}

// MARK: - Hex color helper

extension Color {
    /// Builds an opaque color from a 24-bit RGB hex literal, e.g. `0x7B61FF`.
    init(hex: UInt32, opacity: Double = 1) {
        let r = Double((hex >> 16) & 0xFF) / 255
        let g = Double((hex >> 8) & 0xFF) / 255
        let b = Double(hex & 0xFF) / 255
        self = Color(.sRGB, red: r, green: g, blue: b, opacity: opacity)
    }
}

// MARK: - Screen background

/// The app-wide backdrop: a deep navy → black gradient with two soft colored
/// glows, used behind every tab. Reads the environment color scheme so Light
/// mode falls back to a clean, bright gradient instead of staying black.
struct ScreenBackground: View {
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        ZStack {
            if scheme == .dark {
                LinearGradient(
                    colors: [Color(hex: 0x0B1020), Color(hex: 0x05070D), .black],
                    startPoint: .top, endPoint: .bottom
                )
                // Soft purple glow, upper-left.
                RadialGradient(
                    colors: [Theme.recoveryPurple.opacity(0.20), .clear],
                    center: .init(x: 0.15, y: 0.08), startRadius: 8, endRadius: 420
                )
                // Soft teal/green glow, mid-right.
                RadialGradient(
                    colors: [Theme.recoveryBlue.opacity(0.16), .clear],
                    center: .init(x: 0.95, y: 0.30), startRadius: 8, endRadius: 460
                )
            } else {
                LinearGradient(
                    colors: [Color(hex: 0xEAF0FB), Color(hex: 0xF4F6FB)],
                    startPoint: .top, endPoint: .bottom
                )
                RadialGradient(
                    colors: [Theme.recoveryPurple.opacity(0.10), .clear],
                    center: .init(x: 0.15, y: 0.05), startRadius: 8, endRadius: 380
                )
            }
        }
        .ignoresSafeArea()
    }
}

// MARK: - Glass card surface

extension View {
    /// The shared translucent "glass" surface: ultra-thin material, a faint
    /// brightening tint, a hairline catch-light border, and a soft shadow.
    /// This is the single visual primitive behind every card in the app.
    func glassCardBackground(cornerRadius: CGFloat = Theme.cardRadius) -> some View {
        background {
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(.ultraThinMaterial)
                .overlay(
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(Theme.cardTint)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .strokeBorder(Theme.cardBorder, lineWidth: 1)
                )
                .shadow(color: Theme.cardShadow, radius: 16, x: 0, y: 10)
        }
    }

    /// Pads + fills a view as a standalone glass card. Used by views that build
    /// their own surfaces (the shared `cardSurface()` also routes through here).
    func glassCard(cornerRadius: CGFloat = Theme.cardRadius,
                   padding: CGFloat = Theme.cardPadding) -> some View {
        self
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassCardBackground(cornerRadius: cornerRadius)
    }

    /// A subtle scale-on-press affordance for tappable cards/buttons.
    func pressable() -> some View { buttonStyle(PressableButtonStyle()) }
}

/// Lightly scales and dims content while pressed — used for tappable cards.
struct PressableButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .opacity(configuration.isPressed ? 0.9 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

// MARK: - Glowing circular icon badge

/// A small circular icon chip with the metric's color and a soft matching glow.
/// Reused across metric cards, factor rows, and detail headers.
struct GlowIcon: View {
    let systemName: String
    var color: Color = Theme.activity
    var size: CGFloat = 38

    var body: some View {
        Image(systemName: systemName)
            .font(.system(size: size * 0.42, weight: .semibold))
            .foregroundStyle(color)
            .frame(width: size, height: size)
            .background(
                Circle()
                    .fill(color.opacity(0.16))
                    .overlay(Circle().strokeBorder(color.opacity(0.30), lineWidth: 1))
            )
            .shadow(color: color.opacity(0.45), radius: 8, x: 0, y: 0)
    }
}

// MARK: - Status pill

/// A small rounded status chip (Excellent / Good / Fair / Low, or any label).
struct StatusPill: View {
    let text: String
    var color: Color = Theme.recoveryGreen

    var body: some View {
        HStack(spacing: 6) {
            Circle().fill(color).frame(width: 7, height: 7)
                .shadow(color: color.opacity(0.7), radius: 4)
            Text(text)
                .font(.caption.weight(.semibold))
                .foregroundStyle(color)
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 6)
        .background(
            Capsule().fill(color.opacity(0.14))
                .overlay(Capsule().strokeBorder(color.opacity(0.28), lineWidth: 1))
        )
    }
}

// MARK: - Section header

/// "TODAY AT A GLANCE" style header with an optional trailing action link.
struct SectionHeaderView<Trailing: View>: View {
    let title: String
    let trailing: Trailing

    init(title: String, @ViewBuilder trailing: () -> Trailing) {
        self.title = title
        self.trailing = trailing()
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title.uppercased())
                .font(.caption.weight(.bold))
                .tracking(1.2)
                .foregroundStyle(.secondary)
            Spacer(minLength: 0)
            trailing
        }
    }
}

extension SectionHeaderView where Trailing == EmptyView {
    init(_ title: String) {
        self.init(title: title) { EmptyView() }
    }
}
