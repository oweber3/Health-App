import Foundation
import HealthKit

// MARK: - Recovery Score

struct RecoveryScore {
    let value: Int          // 0–100
    let label: RecoveryLabel
    let components: RecoveryComponents
    let date: Date

    enum RecoveryLabel: String {
        case recovered  = "Recovered"
        case normal     = "Normal"
        case low        = "Low"
        case drained    = "Drained"

        var color: String {
            switch self {
            case .recovered: return "green"
            case .normal:    return "blue"
            case .low:       return "orange"
            case .drained:   return "red"
            }
        }
    }
}

struct RecoveryComponents {
    let sleepScore: Double         // 0–1
    let sleepConsistencyScore: Double
    let restingHRScore: Double
    let hrvScore: Double
    let activityLoadScore: Double  // inverted — high load lowers recovery
    let stepsScore: Double

    // Weighted contribution each component made to the final score (0–100)
    var weights: [String: Double] {
        [
            "Sleep":       sleepScore            * RecoveryWeights.sleep,
            "Consistency": sleepConsistencyScore * RecoveryWeights.sleepConsistency,
            "RHR":         restingHRScore        * RecoveryWeights.restingHR,
            "HRV":         hrvScore              * RecoveryWeights.hrv,
            "Activity":    activityLoadScore     * RecoveryWeights.activityLoad,
            "Steps":       stepsScore            * RecoveryWeights.steps,
        ]
    }
}

// Tweak these to adjust how much each metric influences the Body Battery score.
enum RecoveryWeights {
    static let sleep            = 30.0  // largest contributor
    static let sleepConsistency = 10.0
    static let restingHR        = 20.0
    static let hrv              = 25.0
    static let activityLoad     = 10.0  // high load yesterday ⟹ lower score today
    static let steps            =  5.0
}

// MARK: - Sleep

struct SleepMetrics {
    let date: Date
    let totalSleepDuration: TimeInterval   // seconds
    let timeInBed: TimeInterval            // seconds (may be 0 if unavailable)
    let sleepStart: Date?
    let sleepEnd: Date?
    let stages: SleepStages?
    let score: Int                         // 0–100 derived score
}

struct SleepStages {
    let awake: TimeInterval
    let rem: TimeInterval
    let core: TimeInterval    // light/core sleep
    let deep: TimeInterval

    var total: TimeInterval { awake + rem + core + deep }
}

struct SleepTrend {
    let date: Date
    let durationHours: Double
}

// MARK: - Heart

struct HeartMetrics {
    let date: Date
    let restingHeartRate: Double?          // bpm
    let hrv: Double?                       // ms SDNN
    let averageHeartRate: Double?          // bpm
    let walkingHeartRateAverage: Double?   // bpm
}

struct HeartTrend {
    let date: Date
    let restingHR: Double?
    let hrv: Double?
}

// MARK: - Activity

struct ActivityMetrics {
    let date: Date
    let steps: Int
    let activeEnergyBurned: Double   // kcal
    let exerciseMinutes: Int
    let standHours: Int
    let workouts: [WorkoutSummary]
}

struct WorkoutSummary: Identifiable {
    let id: UUID
    let activityType: HKWorkoutActivityType
    let duration: TimeInterval           // seconds
    let energyBurned: Double             // kcal
    let startDate: Date
    let endDate: Date

    var activityName: String {
        activityType.name
    }
}

struct ActivityTrend {
    let date: Date
    let steps: Int
    let activeEnergy: Double
}

// MARK: - Insights

struct HealthInsight: Identifiable {
    let id = UUID()
    let category: InsightCategory
    let message: String
    let severity: InsightSeverity

    enum InsightCategory {
        case sleep, heart, activity, recovery
    }

    enum InsightSeverity {
        case info, warning, positive

        var symbolName: String {
            switch self {
            case .info:     return "info.circle"
            case .warning:  return "exclamationmark.triangle"
            case .positive: return "checkmark.circle"
            }
        }

        var colorName: String {
            switch self {
            case .info:     return "blue"
            case .warning:  return "orange"
            case .positive: return "green"
            }
        }
    }
}

// MARK: - HealthKit Authorization Status

struct HealthPermissionStatus {
    let sleepAnalysis: HKAuthorizationStatus
    let restingHeartRate: HKAuthorizationStatus
    let hrv: HKAuthorizationStatus
    let heartRate: HKAuthorizationStatus
    let stepCount: HKAuthorizationStatus
    let activeEnergy: HKAuthorizationStatus
    let exerciseTime: HKAuthorizationStatus
    let standTime: HKAuthorizationStatus
    let workouts: HKAuthorizationStatus
    let walkingHeartRateAverage: HKAuthorizationStatus

    var allGranted: Bool {
        [sleepAnalysis, restingHeartRate, hrv, heartRate, stepCount,
         activeEnergy, exerciseTime, workouts].allSatisfy { $0 == .sharingAuthorized }
    }
}

// MARK: - HKWorkoutActivityType name helper

extension HKWorkoutActivityType {
    var name: String {
        switch self {
        case .running:       return "Running"
        case .cycling:       return "Cycling"
        case .walking:       return "Walking"
        case .swimming:      return "Swimming"
        case .yoga:          return "Yoga"
        case .functionalStrengthTraining: return "Strength Training"
        case .highIntensityIntervalTraining: return "HIIT"
        case .hiking:        return "Hiking"
        case .pilates:       return "Pilates"
        case .rowing:        return "Rowing"
        case .elliptical:    return "Elliptical"
        default:             return "Workout"
        }
    }

    var symbolName: String {
        switch self {
        case .running:       return "figure.run"
        case .cycling:       return "figure.outdoor.cycle"
        case .walking:       return "figure.walk"
        case .swimming:      return "figure.pool.swim"
        case .yoga:          return "figure.yoga"
        case .functionalStrengthTraining: return "dumbbell"
        case .highIntensityIntervalTraining: return "bolt.heart"
        case .hiking:        return "mountain.2"
        default:             return "figure.mixed.cardio"
        }
    }
}
