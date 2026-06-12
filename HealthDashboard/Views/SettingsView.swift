import SwiftUI
import HealthKit

struct SettingsView: View {
    @AppStorage(AppSettingsKey.appAppearance) private var appearanceRaw = AppAppearance.system.rawValue
    @AppStorage(AppSettingsKey.cardDensity) private var densityRaw = CardDensity.normal.rawValue

    @State private var permStatus: HealthPermissionStatus?
    @State private var showDebug = false

    // Raw HealthKit debug values
    @State private var debugRHR:    Double?
    @State private var debugHRV:    Double?
    @State private var debugSteps:  Double?
    @State private var debugEnergy: Double?
    @State private var debugSleep:  SleepMetrics?

    private let hk = HealthKitManager.shared

    var body: some View {
        NavigationStack {
            List {
                appearanceSection
                permissionsSection
                healthStatusSection
                scoringSection
                privacySection
                debugSection
                aboutSection
            }
            .scrollContentBackground(.hidden)
            .listRowBackground(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(.ultraThinMaterial)
                    .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(Theme.cardTint))
                    .padding(.vertical, 2)
            )
            .navigationTitle("Settings")
            .toolbarBackground(.hidden, for: .navigationBar)
            .safeAreaInset(edge: .bottom) {
                Color.clear.frame(height: Theme.tabBarClearance)
            }
        }
        .task {
            permStatus = hk.authorizationStatus()
        }
    }

    // MARK: Appearance & Density

    private var appearance: AppAppearance { AppAppearance(rawValue: appearanceRaw) ?? .system }
    private var density: CardDensity { CardDensity(rawValue: densityRaw) ?? .normal }

    private var appearanceSection: some View {
        Section {
            Picker(selection: $appearanceRaw) {
                ForEach(AppAppearance.allCases) { option in
                    Text(option.displayName).tag(option.rawValue)
                }
            } label: {
                Label("Appearance", systemImage: "circle.lefthalf.filled")
            }
            .accessibilityLabel("Appearance")
            .accessibilityValue(appearance.displayName)

            Picker(selection: $densityRaw) {
                ForEach(CardDensity.allCases) { option in
                    Text(option.displayName).tag(option.rawValue)
                }
            } label: {
                Label("Card Density", systemImage: "rectangle.compress.vertical")
            }
            .accessibilityLabel("Card Density")
            .accessibilityValue(density.displayName)
        } header: {
            Text("Display")
        } footer: {
            Text("Appearance sets light, dark, or system theme. Compact density fits more on screen by tightening spacing.")
        }
    }

    // MARK: Permissions

    private var permissionsSection: some View {
        Section("Health Permissions") {
            if let s = permStatus {
                PermRow(label: "Sleep Analysis",      status: s.sleepAnalysis)
                PermRow(label: "Resting Heart Rate",  status: s.restingHeartRate)
                PermRow(label: "Heart Rate",          status: s.heartRate)
                PermRow(label: "HRV",                 status: s.hrv)
                PermRow(label: "Step Count",          status: s.stepCount)
                PermRow(label: "Active Energy",       status: s.activeEnergy)
                PermRow(label: "Exercise Time",       status: s.exerciseTime)
                PermRow(label: "Stand Time",          status: s.standTime)
                PermRow(label: "Workouts",            status: s.workouts)
                PermRow(label: "Walking HR Average",  status: s.walkingHeartRateAverage)
            } else {
                Text("Checking permissions…").foregroundStyle(.secondary)
            }

            Button("Open Health App Settings") {
                if let url = URL(string: "x-apple-health://") {
                    UIApplication.shared.open(url)
                }
            }
        }
    }

    // MARK: Health Status & Disclaimer

    private var healthStatusSection: some View {
        Section {
            VStack(alignment: .leading, spacing: 8) {
                Label("Not a medical diagnosis", systemImage: "exclamationmark.shield.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.orange)
                Text("Recovery, Body Battery, and the status labels are personal trend estimates that compare today against your own baseline. They are not a medical diagnosis and not medical advice. Missing data lowers confidence.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(.vertical, 2)

            NavigationLink {
                HealthStatusExplanationView()
            } label: {
                Label("How Your Status Is Estimated", systemImage: "questionmark.circle")
            }
        } header: {
            Text("Health Status")
        }
    }

    // MARK: Scoring Explanation

    private var scoringSection: some View {
        Section("How Recovery Works") {
            VStack(alignment: .leading, spacing: 8) {
                Text("The Recovery score (0–100) estimates how recovered you are by combining six inputs:")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                ForEach(scoringRows, id: \.0) { row in
                    HStack(alignment: .top, spacing: 8) {
                        Text("•").foregroundStyle(.secondary)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(row.0).font(.subheadline.weight(.medium))
                            Text(row.1).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }

                Text("Weights are defined in RecoveryWeights inside RecoveryScoreCalculator.swift — edit them to match your personal baselines.")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
                    .padding(.top, 4)
            }
            .padding(.vertical, 4)
        }
    }

    private var scoringRows: [(String, String)] {[
        ("Sleep Duration (30 pts)",     "Target: 8 hours. Below 4h scores 0."),
        ("Sleep Consistency (10 pts)",  "Deviation from 7-day average. ≥2h off = 0."),
        ("Resting Heart Rate (20 pts)", "Lower relative to baseline = higher score."),
        ("HRV (25 pts)",                "Higher relative to baseline = higher score."),
        ("Activity Load (10 pts)",      "High active calories yesterday lowers today's score."),
        ("Steps (5 pts)",               "Moderate steps (≥8k) are neutral-positive."),
    ]}

    // MARK: Debug

    private var debugSection: some View {
        Section {
            Toggle("Show Raw HealthKit Values", isOn: $showDebug)
                .onChange(of: showDebug) { _, on in
                    if on { Task { await loadDebugValues() } }
                }

            if showDebug {
                DebugRow(label: "Resting HR",      value: debugRHR.map    { "\(Int($0)) bpm" })
                DebugRow(label: "HRV",             value: debugHRV.map    { "\(Int($0)) ms" })
                DebugRow(label: "Steps (today)",   value: debugSteps.map  { "\(Int($0))" })
                DebugRow(label: "Active Energy",   value: debugEnergy.map { "\(Int($0)) kcal" })
                DebugRow(label: "Sleep last night",
                         value: debugSleep.map { "\($0.totalSleepDuration.hoursAndMinutes) (score \($0.score))" })
            }
        } header: {
            Text("Debug")
        }
    }

    private func loadDebugValues() async {
        async let rhr    = hk.fetchRestingHeartRate()
        async let hrv    = hk.fetchHRV()
        async let steps  = hk.fetchActivityMetrics()
        async let sleep  = hk.fetchSleepMetrics()
        let (r, h, act, s) = await (rhr, hrv, steps, sleep)
        debugRHR    = r
        debugHRV    = h
        debugSteps  = Double(act.steps)
        debugEnergy = act.activeEnergyBurned
        debugSleep  = s
    }

    // MARK: Privacy

    private var privacySection: some View {
        Section("Privacy") {
            VStack(alignment: .leading, spacing: 8) {
                Label("Your data stays on this device", systemImage: "lock.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.green)
                Text("Health Dashboard reads Apple Health data locally to estimate your personal trends. Nothing is uploaded, shared, or sent to any server.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(.vertical, 2)
        }
    }

    // MARK: About

    private var aboutSection: some View {
        Section("About") {
            VStack(alignment: .leading, spacing: 4) {
                Text("Health Dashboard")
                    .font(.subheadline.weight(.semibold))
                Text("Reads Apple Health data locally. No data ever leaves your device.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(.vertical, 2)
        }
    }
}

// MARK: - Sub-views

private struct PermRow: View {
    let label:  String
    let status: HKAuthorizationStatus

    var body: some View {
        HStack {
            Text(label).font(.subheadline)
            Spacer()
            Image(systemName: status == .sharingAuthorized ? "checkmark.circle.fill" : "xmark.circle")
                .foregroundStyle(status == .sharingAuthorized ? .green : .secondary)
        }
    }
}

private struct DebugRow: View {
    let label: String
    let value: String?

    var body: some View {
        HStack {
            Text(label).font(.subheadline).foregroundStyle(.secondary)
            Spacer()
            Text(value ?? "—").font(.subheadline.monospacedDigit())
        }
    }
}

#Preview {
    SettingsView()
}
