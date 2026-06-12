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

// Tweak these to adjust how much each metric influences the Recovery score.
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
    // Optional timing for consistency analysis. Existing charts keep using
    // `durationHours`; these are additive and may be nil when unavailable.
    var sleepStart: Date? = nil
    var sleepEnd: Date? = nil
    /// Per-night sleep score (0–100) when the night had stage data.
    var score: Int? = nil
}

// MARK: - Sleep Debt

/// Cumulative sleep debt over rolling windows. Debt for a night is
/// `max(0, normalSleepHours - actualSleepHours)`, summed across available
/// nights only — missing nights are not counted as zero hours of sleep.
struct SleepDebtSummary {
    let normalSleepHours: Double
    let debt3DayHours: Double
    let debt7DayHours: Double
    let debt14DayHours: Double
    let average3DayHours: Double?
    let average7DayHours: Double?
    let average14DayHours: Double?
    let availableDays3: Int
    let availableDays7: Int
    let availableDays14: Int

    /// True when there is too little history to show meaningful debt.
    var hasEnoughData: Bool { availableDays3 >= 3 }
}

// MARK: - Sleep Consistency

enum SleepConsistencyStatus: String {
    case excellent
    case good
    case fair
    case poor
    case insufficientData

    var displayTitle: String {
        switch self {
        case .excellent:        return "Excellent"
        case .good:             return "Good"
        case .fair:             return "Fair"
        case .poor:             return "Poor"
        case .insufficientData: return "Not Enough Data"
        }
    }
}

/// Regularity of bedtime and wake time over the recent window. Times are
/// compared using "minutes after noon" so bedtimes near midnight wrap
/// correctly (11:30 PM is close to 12:30 AM, not ~23 hours apart).
struct SleepConsistencySummary {
    let averageBedtimeMinutes: Int?     // minutes after noon (0...1439)
    let averageWakeTimeMinutes: Int?    // minutes after noon (0...1439)
    let bedtimeDeviationMinutes: Int?
    let wakeTimeDeviationMinutes: Int?
    let consistencyScore: Int?
    let status: SleepConsistencyStatus
    let availableDays: Int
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
    // Additive optional series for the Heart screen's extra charts.
    var averageHR: Double? = nil
    var walkingHR: Double? = nil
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

// MARK: - Lifestyle Tags & Daily Journal

/// Manually-logged lifestyle factors that may relate to sleep and recovery.
/// Purely user-entered context — not a diagnosis of any kind.
enum LifestyleTag: String, CaseIterable, Identifiable, Codable {
    case caffeineLate
    case alcohol
    case sick
    case hardWorkout
    case stressfulDay
    case travel
    case adderallLate
    case poorSleepEnvironment

    var id: String { rawValue }

    var title: String {
        switch self {
        case .caffeineLate:         return "Caffeine late"
        case .alcohol:              return "Alcohol"
        case .sick:                 return "Sick"
        case .hardWorkout:          return "Hard workout"
        case .stressfulDay:         return "Stressful day"
        case .travel:               return "Travel"
        case .adderallLate:         return "Adderall taken late"
        case .poorSleepEnvironment: return "Poor sleep environment"
        }
    }

    var symbolName: String {
        switch self {
        case .caffeineLate:         return "cup.and.saucer.fill"
        case .alcohol:              return "wineglass.fill"
        case .sick:                 return "thermometer.medium"
        case .hardWorkout:          return "figure.run"
        case .stressfulDay:         return "bolt.heart.fill"
        case .travel:               return "airplane"
        case .adderallLate:         return "pills.fill"
        case .poorSleepEnvironment: return "bed.double.fill"
        }
    }

    var shortDescription: String {
        switch self {
        case .caffeineLate:         return "Coffee, tea, or energy drinks late in the day"
        case .alcohol:              return "Had alcoholic drinks"
        case .sick:                 return "Feeling unwell or under the weather"
        case .hardWorkout:          return "Intense or long training session"
        case .stressfulDay:         return "Higher-than-usual stress"
        case .travel:               return "Travel or time-zone change"
        case .adderallLate:         return "Stimulant medication taken later than usual"
        case .poorSleepEnvironment: return "Noise, light, heat, or an unfamiliar bed"
        }
    }
}

/// One entry per calendar day capturing manual tags and a light check-in.
/// Stored locally (UserDefaults) — works fully without HealthKit.
struct DailyHealthJournalEntry: Identifiable, Codable {
    var id: UUID = UUID()
    var date: Date                       // normalized to start of day
    var tags: Set<LifestyleTag> = []
    var energy: Int? = nil               // 1 = very low … 5 = high
    var mood: Int? = nil                 // 1 = poor … 5 = great
    var soreness: Int? = nil             // 1 = none … 5 = very sore
    var stress: Int? = nil               // 1 = low … 5 = very high
    var sickSymptoms: Bool = false
    var notes: String? = nil

    /// True when the user has logged anything meaningful for the day.
    var hasContent: Bool {
        !tags.isEmpty || energy != nil || mood != nil || soreness != nil
            || stress != nil || sickSymptoms || (notes?.isEmpty == false)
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
