import SwiftUI

struct ContentView: View {
    @AppStorage(AppSettingsKey.appAppearance) private var appearanceRaw = AppAppearance.dark.rawValue

    private var appearance: AppAppearance { AppAppearance(rawValue: appearanceRaw) ?? .dark }

    var body: some View {
        MainTabView()
            // System → nil (follow iOS); Light/Dark force the scheme app-wide.
            // Defaults to Dark — the premium glass design is built dark-first.
            .preferredColorScheme(appearance.colorScheme)
    }
}

// MARK: - Main Tab View
//
// A custom floating glass tab bar replaces the system tab bar. The native
// `TabView` is still used (so each tab keeps its own navigation state and lazy
// loading), but its bar is hidden and our `FloatingTabBarView` is overlaid on
// top, floating above the content and the home indicator.

struct MainTabView: View {
    @StateObject private var router = TabSelection()

    var body: some View {
        ZStack(alignment: .bottom) {
            ScreenBackground()

            TabView(selection: $router.selection) {
                tab(DashboardView(), .dashboard)
                tab(SleepView(),     .sleep)
                tab(HeartView(),     .heart)
                tab(ActivityView(),  .activity)
                tab(BaselineView(),  .baseline)
                tab(SettingsView(),  .settings)
            }

            FloatingTabBarView(selection: $router.selection)
        }
        .environmentObject(router)
    }

    /// Wraps a tab's root view: tags it and hides the system tab bar so the
    /// transparent gradient shows through behind our floating bar.
    private func tab<V: View>(_ view: V, _ tab: AppTab) -> some View {
        view
            .tag(tab)
            .toolbar(.hidden, for: .tabBar)
    }
}

#Preview {
    MainTabView()
        .environmentObject(HealthJournalStore(seed: MockHealthData.journalEntries))
        .preferredColorScheme(.dark)
}
