import SwiftUI

// MARK: - App tabs

/// The app's tabs, in order. Keeps titles + SF Symbols in one place so the
/// floating bar and the `TabView` content stay in sync.
enum AppTab: Int, CaseIterable, Identifiable {
    case dashboard, sleep, heart, activity, baseline, settings

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .dashboard: return "Dashboard"
        case .sleep:     return "Sleep"
        case .heart:     return "Heart"
        case .activity:  return "Activity"
        case .baseline:  return "Trends"
        case .settings:  return "Settings"
        }
    }

    var symbol: String {
        switch self {
        case .dashboard: return "square.grid.2x2.fill"
        case .sleep:     return "bed.double.fill"
        case .heart:     return "heart.fill"
        case .activity:  return "figure.walk"
        case .baseline:  return "chart.xyaxis.line"
        case .settings:  return "gearshape.fill"
        }
    }

    /// Accent used when the tab is active.
    var accent: Color {
        switch self {
        case .dashboard: return Theme.recoveryBlue
        case .sleep:     return Theme.sleep
        case .heart:     return Theme.heart
        case .activity:  return Theme.activity
        case .baseline:  return Theme.hrv
        case .settings:  return Theme.neutral
        }
    }
}

// MARK: - Tab router

/// Shared, observable tab selection so any screen can switch tabs (e.g. the
/// Dashboard's "View Trends" shortcut) without nesting navigation stacks.
final class TabSelection: ObservableObject {
    @Published var selection: AppTab = .dashboard
}

// MARK: - FloatingTabBarView
//
// A rounded, translucent (glass) floating tab bar that sits above the content
// and over the home indicator. The active tab is tinted and lifted; inactive
// tabs are muted gray. Tapping animates the selection.

struct FloatingTabBarView: View {
    @Binding var selection: AppTab

    var body: some View {
        HStack(spacing: 0) {
            ForEach(AppTab.allCases) { tab in
                tabButton(tab)
            }
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 8)
        .background(
            Capsule(style: .continuous)
                .fill(.ultraThinMaterial)
                .overlay(Capsule().fill(Color.white.opacity(0.04)))
                .overlay(Capsule().strokeBorder(Color.white.opacity(0.12), lineWidth: 1))
                .shadow(color: .black.opacity(0.5), radius: 18, x: 0, y: 10)
        )
        .padding(.horizontal, 14)
    }

    private func tabButton(_ tab: AppTab) -> some View {
        let isActive = tab == selection
        return Button {
            withAnimation(.spring(response: 0.32, dampingFraction: 0.78)) {
                selection = tab
            }
        } label: {
            VStack(spacing: 3) {
                Image(systemName: tab.symbol)
                    .font(.system(size: 17, weight: .semibold))
                    .frame(height: 20)
                Text(tab.title)
                    .font(.system(size: 9, weight: .semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .foregroundStyle(isActive ? tab.accent : Theme.neutral.opacity(0.75))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
            .background(
                ZStack {
                    if isActive {
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(tab.accent.opacity(0.16))
                            .shadow(color: tab.accent.opacity(0.4), radius: 8)
                    }
                }
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(tab.title)
        .accessibilityAddTraits(isActive ? [.isSelected, .isButton] : .isButton)
    }
}

#Preview {
    ZStack {
        ScreenBackground()
        VStack {
            Spacer()
            FloatingTabBarView(selection: .constant(.dashboard))
        }
    }
    .preferredColorScheme(.dark)
}
