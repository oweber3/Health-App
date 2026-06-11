# Health Dashboard

A native iOS app built with SwiftUI, HealthKit, and Apple Charts that turns your Apple Health data into a clean personal recovery and wellness dashboard.

All data is read locally from HealthKit and never leaves your device. There is no backend, no accounts, and no cloud storage.

---

## What the app does

| Tab | Description |
|-----|-------------|
| **Dashboard** | Recovery score, quick-glance metric grid, and rule-based readiness insights |
| **Sleep** | Last night's sleep breakdown, stages (deep/REM/core/awake), sleep score, and a 7-day chart |
| **Heart** | Resting HR, HRV, average HR, walking HR, and 7-day trend charts |
| **Activity** | Steps, active calories, exercise minutes, stand hours, workouts, and 7-day trends |
| **Baseline** | Today vs your personal 14-day baseline — summary, cautious recommendation, and per-metric baseline cards with trend charts |
| **Settings** | Permission status, scoring explanation, and a debug panel showing raw HealthKit values |

---

## Required Xcode setup

### 1. Open the project

```
open HealthDashboard.xcodeproj
```

Requires **Xcode 15+** and **iOS 17 SDK**.

### 2. Add the HealthKit capability

1. Select the **HealthDashboard** target in the project navigator.
2. Go to **Signing & Capabilities**.
3. Click **+ Capability** and choose **HealthKit**.

Without this step the app will crash at launch when HealthKit is unavailable.

### 3. Set your development team

In **Signing & Capabilities**, select your Apple developer account under **Team**.
HealthKit requires a real provisioning profile — it cannot run on the Simulator.

### 4. Run on a physical iPhone

HealthKit data is not available in the iOS Simulator.
Connect a device running **iOS 17+** and select it as the run destination.

---

## Required Info.plist privacy strings

These are already present in `HealthDashboard/Resources/Info.plist`:

| Key | Value |
|-----|-------|
| `NSHealthShareUsageDescription` | This app reads Apple Health data to show sleep, activity, heart, and recovery trends. |
| `NSHealthUpdateUsageDescription` | This app does not write health data. |

If you regenerate the Info.plist you must re-add these strings, otherwise the app will crash when requesting HealthKit authorization.

---

## Design preview

The app is designed dark-mode first with a clean, native, Apple Health / Fitness
inspired layout: system backgrounds and materials, SF Symbols, generous spacing,
and subtle accent colors. `preview.html` is a static visual preview of the
redesigned screens you can open on an iPhone — it mirrors the SwiftUI UI but is
for previewing only; the real app is native SwiftUI.

In the iOS Simulator (and in Xcode previews), the app renders realistic mock
data from `HealthDashboard/Utilities/MockHealthData.swift` so the redesign is
fully visible without HealthKit. On a physical device the view models query
HealthKit directly.

## How the Recovery score works

The score (0-100) is calculated in `HealthDashboard/Utilities/RecoveryScoreCalculator.swift`.

Each metric is normalized to a 0-1 sub-score and multiplied by its weight:

| Metric | Weight | Normalization |
|--------|--------|---------------|
| Sleep duration | 30 pts | 0 at 4h, 1.0 at 8h+ |
| Sleep consistency | 10 pts | Deviation from 7-day average; >=2h off = 0 |
| Resting heart rate | 20 pts | At/below baseline = 1.0; 15 bpm above = 0 |
| HRV | 25 pts | At/above baseline = 1.0; 40% below = 0 |
| Activity load (yesterday) | 10 pts | <=200 kcal = 1.0; >=800 kcal = 0 (recovery penalty) |
| Steps | 5 pts | >=8,000 steps = 1.0 |

**Adjusting the formula:** Edit the constants in `RecoveryWeights` (inside `HealthMetricModels.swift`) and the normalization targets in `RecoveryScoreCalculator.swift` to match your personal baselines.

Score labels:

| Score | Label |
|-------|-------|
| 75-100 | Recovered |
| 50-74 | Normal |
| 25-49 | Low |
| 0-24 | Drained |

---

## Health Status estimation (Recovery / Body Battery / status labels)

A newer, baseline-driven estimation layer powers the dashboard's Recovery card,
"Today's Status" card, and "Why?" rows. Instead of generic "normal" numbers it
compares today against the user's **personal baseline** using a z-score:

```
zScore = (todayValue - baselineMean) / baselineStandardDeviation
```

The calculation layer is pure Swift and works with mock data now and real
HealthKit data later (no HealthKit reads are wired into it yet):

- `Utilities/BaselineMath.swift` — mean, sample standard deviation, z-score, and
  personal-baseline construction (default 14-day window; 7/30-day supported).
- `Models/HealthStatusModels.swift` — inputs, baselines, and the output models
  (`HealthStatusResult`, `HealthStatusInsight`, status labels, confidence).
- `Services/RecoveryScoreCalculator.swift` — all scoring equations. Every weight
  is a tunable constant in `ScoreWeights`.
- `Services/HealthStatusEngine.swift` — orchestration: builds baselines, asks the
  calculator for scores, picks the cautious status label, computes confidence,
  and produces plain-language insights.

It produces five scores (0–100): **recovery**, **body battery**, **fatigue**,
**strain**, and an **illness signal**, plus a status label
(`Recovered`, `Normal`, `Mild strain`, `Recovery needed`, `High fatigue`,
`Unusual strain`, `Possible illness signal`) and a `low`/`medium`/`high`
confidence.

> **Not a medical diagnosis.** These are personal-trend estimates only. The
> system never states the user is sick — "Possible illness signal" only appears
> when two or more independent metrics are simultaneously outside the personal
> baseline, and it means "your data is outside your usual baseline", not a
> diagnosis. See Settings → *How Your Status Is Estimated* for the full
> disclaimer (`Views/HealthStatusExplanationView.swift`).

---

## What data the app reads

The app requests **read-only** access to the following HealthKit types:

- Sleep Analysis
- Resting Heart Rate
- Heart Rate Variability (SDNN)
- Heart Rate
- Step Count
- Active Energy Burned
- Apple Exercise Time
- Apple Stand Time
- Workouts
- Walking Heart Rate Average

The app requests no write permissions and stores nothing outside of HealthKit.

---

## Project structure

```
HealthDashboard/
├── App/
│   ├── HealthDashboardApp.swift   # @main entry point
│   └── ContentView.swift          # Tab bar container
├── Models/
│   ├── HealthMetricModels.swift   # All data structs and enums
│   └── HealthStatusModels.swift   # Health Status inputs/outputs + baselines
├── Views/
│   ├── DashboardView.swift
│   ├── SleepView.swift
│   ├── HeartView.swift
│   ├── ActivityView.swift
│   ├── BaselineView.swift
│   ├── SettingsView.swift
│   ├── HealthStatusExplanationView.swift  # Disclaimer + how-it-works
│   └── Components/
│       ├── MetricCardView.swift
│       ├── RecoveryScoreCardView.swift
│       ├── HealthStatusCardsView.swift    # Recovery / Today's Status / Why? cards
│       └── InsightRowView.swift
├── ViewModels/
│   ├── DashboardViewModel.swift
│   ├── SleepViewModel.swift
│   ├── HeartViewModel.swift
│   ├── ActivityViewModel.swift
│   └── BaselineViewModel.swift
├── Services/
│   ├── HealthKitManager.swift     # All HealthKit queries
│   ├── HealthStatusEngine.swift   # Health Status orchestration
│   └── RecoveryScoreCalculator.swift  # Health Status scoring equations
└── Utilities/
    ├── RecoveryScoreCalculator.swift  # Legacy Recovery ring calculator
    ├── BaselineMath.swift         # z-scores + personal baselines
    └── DateHelpers.swift
```
