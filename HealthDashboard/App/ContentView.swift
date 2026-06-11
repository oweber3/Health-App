import SwiftUI

struct ContentView: View {
    var body: some View {
        MainTabView()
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
