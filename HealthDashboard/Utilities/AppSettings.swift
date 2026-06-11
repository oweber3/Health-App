import SwiftUI

// MARK: - App-wide user preferences
//
// Lightweight, @AppStorage-backed settings used across the app. Kept as plain
// enums with shared UserDefaults keys so any view can read the same value with
// `@AppStorage(AppSettingsKey.cardDensity)` and stay in sync automatically —
// no extra ObservableObject plumbing required.

/// UserDefaults keys, in one place to avoid typos across views.
enum AppSettingsKey {
    static let cardDensity   = "cardDensity"
    static let appAppearance = "appAppearance"
}

// MARK: - Card density

/// Controls how much vertical space dashboard / metric cards use.
/// `normal` keeps the comfortable default layout; `compact` tightens padding
/// and heights so more information fits above the fold.
enum CardDensity: String, CaseIterable, Identifiable {
    case normal
    case compact

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .normal:  return "Normal"
        case .compact: return "Compact"
        }
    }

    var isCompact: Bool { self == .compact }

    /// Padding for the standard card surface.
    var cardPadding: CGFloat { isCompact ? 12 : 16 }

    /// Vertical spacing between dashboard sections.
    var sectionSpacing: CGFloat { isCompact ? 12 : 20 }

    /// Spacing inside a card between its rows.
    var innerSpacing: CGFloat { isCompact ? 10 : 14 }

    /// Minimum height for a metric tile in the grid.
    var metricCardMinHeight: CGFloat { isCompact ? 72 : 96 }

    /// How many Main Factors rows to show before "Show more".
    var defaultFactorCount: Int { isCompact ? 3 : 5 }
}

// MARK: - Appearance

/// Light / Dark / System appearance preference, applied at the app root via
/// `preferredColorScheme`.
enum AppAppearance: String, CaseIterable, Identifiable {
    case system
    case light
    case dark

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .system: return "System"
        case .light:  return "Light"
        case .dark:   return "Dark"
        }
    }

    /// The color scheme to force, or `nil` to follow the system.
    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light:  return .light
        case .dark:   return .dark
        }
    }
}
