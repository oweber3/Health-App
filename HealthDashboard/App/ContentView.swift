import SwiftUI

struct ContentView: View {

    // Guard against devices/simulators without HealthKit support
    private var healthAvailable: Bool {
        #if targetEnvironment(simulator)
        return false
        #else
        return true
        #endif
    }

    var body: some View {
        if healthAvailable {
            MainTabView()
        } else {
            SimulatorPlaceholder()
        }
    }
}

// MARK: - Main Tab View

struct MainTabView: View {
    var body: some View {
        TabView {
            DashboardView()
                .tabItem {
                    Label("Dashboard", systemImage: "bolt.heart.fill")
                }
            SleepView()
                .tabItem {
                    Label("Sleep", systemImage: "moon.fill")
                }
            HeartView()
                .tabItem {
                    Label("Heart", systemImage: "heart.fill")
                }
            ActivityView()
                .tabItem {
                    Label("Activity", systemImage: "figure.run")
                }
            TrendsView()
                .tabItem {
                    Label("Trends", systemImage: "chart.xyaxis.line")
                }
            SettingsView()
                .tabItem {
                    Label("Settings", systemImage: "gearshape.fill")
                }
        }
    }
}

// MARK: - Simulator warning

private struct SimulatorPlaceholder: View {
    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: "iphone.slash")
                .font(.system(size: 64))
                .foregroundStyle(.secondary)
            Text("HealthKit Unavailable")
                .font(.title2.bold())
            Text("Run this app on a physical iPhone to access Apple Health data.\n\nHealthKit is not available in the iOS Simulator.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemGroupedBackground))
    }
}

#Preview {
    MainTabView()
}
