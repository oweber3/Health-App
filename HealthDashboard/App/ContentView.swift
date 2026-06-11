import SwiftUI

struct ContentView: View {
    @AppStorage(AppSettingsKey.appAppearance) private var appearanceRaw = AppAppearance.system.rawValue

    private var appearance: AppAppearance { AppAppearance(rawValue: appearanceRaw) ?? .system }

    var body: some View {
        MainTabView()
            // System → nil (follow iOS); Light/Dark force the scheme app-wide.
            .preferredColorScheme(appearance.colorScheme)
    }
}

// MARK: - Main Tab View

struct MainTabView: View {
    var body: some View {
        TabView {
            DashboardView()
                .tabItem { Label("Dashboard", systemImage: "square.grid.2x2.fill") }
            SleepView()
                .tabItem { Label("Sleep", systemImage: "bed.double.fill") }
            HeartView()
                .tabItem { Label("Heart", systemImage: "heart.fill") }
            ActivityView()
                .tabItem { Label("Activity", systemImage: "figure.walk") }
            BaselineView()
                .tabItem { Label("Baseline", systemImage: "chart.xyaxis.line") }
            SettingsView()
                .tabItem { Label("Settings", systemImage: "gearshape.fill") }
        }
    }
}

#Preview {
    MainTabView()
        .environmentObject(HealthJournalStore(seed: MockHealthData.journalEntries))
        .preferredColorScheme(.dark)
}
