import SwiftUI

// MARK: - App Entry Point
//
// Required Xcode setup before building:
//   1. Add HealthKit capability:
//      Target → Signing & Capabilities → + → HealthKit
//   2. Add to Info.plist:
//      NSHealthShareUsageDescription →
//        "This app reads Apple Health data to show sleep, activity, heart, and recovery trends."
//      NSHealthUpdateUsageDescription →
//        "This app does not write health data."
//   3. Set a real physical device as your run destination — HealthKit
//      is not available in the iOS Simulator.

@main
struct HealthDashboardApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}
