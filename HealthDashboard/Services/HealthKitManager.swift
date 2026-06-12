import Foundation
import HealthKit

// MARK: - HealthKitManager
//
// Single point of contact for all HealthKit reads.
// All queries are async and return nil / empty gracefully when
// data is unavailable or permission was not granted.
//
// To enable HealthKit in Xcode:
//   1. Select your target → Signing & Capabilities → "+ Capability" → HealthKit
//   2. Add NSHealthShareUsageDescription to Info.plist (see README)

@MainActor
final class HealthKitManager: ObservableObject {

    static let shared = HealthKitManager()

    private let store = HKHealthStore()

    // MARK: Types to read

    private var readTypes: Set<HKObjectType> {
        var types: Set<HKObjectType> = [
            HKObjectType.categoryType(forIdentifier: .sleepAnalysis)!,
            HKObjectType.quantityType(forIdentifier: .restingHeartRate)!,
            HKObjectType.quantityType(forIdentifier: .heartRateVariabilitySDNN)!,
            HKObjectType.quantityType(forIdentifier: .heartRate)!,
            HKObjectType.quantityType(forIdentifier: .stepCount)!,
            HKObjectType.quantityType(forIdentifier: .activeEnergyBurned)!,
            HKObjectType.quantityType(forIdentifier: .appleExerciseTime)!,
            HKObjectType.workoutType(),
        ]
        // Optional types – only add if the identifier exists on this OS
        if let standTime = HKObjectType.quantityType(forIdentifier: .appleStandTime) {
            types.insert(standTime)
        }
        if let walkingHR = HKObjectType.quantityType(forIdentifier: .walkingHeartRateAverage) {
            types.insert(walkingHR)
        }
        return types
    }

    // MARK: Authorization

    func requestAuthorization() async throws {
        guard HKHealthStore.isHealthDataAvailable() else { return }
        try await store.requestAuthorization(toShare: [], read: readTypes)
    }

    func authorizationStatus() -> HealthPermissionStatus {
        func status(_ id: HKQuantityTypeIdentifier) -> HKAuthorizationStatus {
            guard let t = HKObjectType.quantityType(forIdentifier: id) else { return .notDetermined }
            return store.authorizationStatus(for: t)
        }
        let sleepType = HKObjectType.categoryType(forIdentifier: .sleepAnalysis)!
        return HealthPermissionStatus(
            sleepAnalysis:          store.authorizationStatus(for: sleepType),
            restingHeartRate:       status(.restingHeartRate),
            hrv:                    status(.heartRateVariabilitySDNN),
            heartRate:              status(.heartRate),
            stepCount:              status(.stepCount),
            activeEnergy:           status(.activeEnergyBurned),
            exerciseTime:           status(.appleExerciseTime),
            standTime:              status(.appleStandTime),
            workouts:               store.authorizationStatus(for: HKObjectType.workoutType()),
            walkingHeartRateAverage: status(.walkingHeartRateAverage)
        )
    }

    // MARK: - Sleep

    func fetchSleepMetrics(for date: Date = .startOfYesterday) async -> SleepMetrics? {
        // Sleep samples typically start the night before and end the morning of `date`
        let start = Calendar.current.date(byAdding: .hour, value: -10, to: date)!
        let end   = Calendar.current.date(byAdding: .hour, value:  14, to: date)!

        guard let sleepType = HKObjectType.categoryType(forIdentifier: .sleepAnalysis) else { return nil }

        let predicate = HKQuery.predicateForSamples(withStart: start, end: end)
        let sortDescriptor = NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: true)

        return await withCheckedContinuation { continuation in
            let query = HKSampleQuery(sampleType: sleepType,
                                       predicate: predicate,
                                       limit: HKObjectQueryNoLimit,
                                       sortDescriptors: [sortDescriptor]) { _, samples, error in
                guard error == nil, let samples = samples as? [HKCategorySample], !samples.isEmpty else {
                    continuation.resume(returning: nil)
                    return
                }
                let metrics = self.processSleepSamples(samples, targetDate: date)
                continuation.resume(returning: metrics)
            }
            store.execute(query)
        }
    }

    private func processSleepSamples(_ samples: [HKCategorySample], targetDate: Date) -> SleepMetrics {
        var awake: TimeInterval = 0
        var rem:   TimeInterval = 0
        var core:  TimeInterval = 0
        var deep:  TimeInterval = 0
        var inBed: TimeInterval = 0

        var earliest: Date? = nil
        var latest:   Date? = nil

        for sample in samples {
            let duration = sample.endDate.timeIntervalSince(sample.startDate)
            if sample.startDate < (earliest ?? sample.startDate) { earliest = sample.startDate }
            if sample.endDate   > (latest   ?? sample.endDate)   { latest   = sample.endDate }

            switch HKCategoryValueSleepAnalysis(rawValue: sample.value) {
            case .inBed:                       inBed += duration
            case .awake:                       awake += duration
            case .asleepREM:                   rem   += duration
            case .asleepCore:                  core  += duration
            case .asleepDeep:                  deep  += duration
            case .asleepUnspecified:           core  += duration  // treat unspecified as core
            default: break
            }
        }

        let totalSleep = rem + core + deep
        let stages = SleepStages(awake: awake, rem: rem, core: core, deep: deep)
        let score  = calculateSleepScore(durationHours: totalSleep / 3600, stages: stages)

        return SleepMetrics(
            date:                targetDate,
            totalSleepDuration:  totalSleep,
            timeInBed:           inBed > 0 ? inBed : totalSleep + awake,
            sleepStart:          earliest,
            sleepEnd:            latest,
            stages:              totalSleep > 0 ? stages : nil,
            score:               score
        )
    }

    private func calculateSleepScore(durationHours: Double, stages: SleepStages) -> Int {
        // Duration component: 8h target
        let durationScore = min(1.0, durationHours / 8.0)

        // Deep sleep component: 1.5h target (≈20% of 7.5h)
        let deepHours = stages.deep / 3600
        let deepScore = min(1.0, deepHours / 1.5)

        // REM component: 1.5h target
        let remHours  = stages.rem / 3600
        let remScore  = min(1.0, remHours / 1.5)

        let raw = (durationScore * 60 + deepScore * 20 + remScore * 20)
        return min(100, max(0, Int(raw.rounded())))
    }

    func fetchSleepTrends(days: Int = 7) async -> [SleepTrend] {
        var trends: [SleepTrend] = []
        for i in 1...days {
            let day = Date.daysAgo(i)
            if let metrics = await fetchSleepMetrics(for: day) {
                trends.append(SleepTrend(date: day,
                                         durationHours: metrics.totalSleepDuration / 3600,
                                         sleepStart: metrics.sleepStart,
                                         sleepEnd: metrics.sleepEnd,
                                         score: metrics.score))
            }
        }
        return trends.sorted { $0.date < $1.date }
    }

    // MARK: - Heart Rate

    func fetchRestingHeartRate(for date: Date = .startOfToday) async -> Double? {
        await fetchMostRecentQuantity(.restingHeartRate,
                                     unit: .count().unitDivided(by: .minute()),
                                     on: date)
    }

    func fetchHRV(for date: Date = .startOfToday) async -> Double? {
        await fetchMostRecentQuantity(.heartRateVariabilitySDNN,
                                     unit: .secondUnit(with: .milli),
                                     on: date)
    }

    func fetchAverageHeartRate(for date: Date = .startOfToday) async -> Double? {
        await fetchAverageQuantity(.heartRate,
                                   unit: .count().unitDivided(by: .minute()),
                                   on: date)
    }

    func fetchWalkingHeartRateAverage(for date: Date = .startOfToday) async -> Double? {
        await fetchMostRecentQuantity(.walkingHeartRateAverage,
                                     unit: .count().unitDivided(by: .minute()),
                                     on: date)
    }

    func fetchHeartTrends(days: Int = 7) async -> [HeartTrend] {
        var trends: [HeartTrend] = []
        for i in 0..<days {
            let day = Date.daysAgo(i)
            async let rhr  = fetchRestingHeartRate(for: day)
            async let hrv  = fetchHRV(for: day)
            async let avg  = fetchAverageHeartRate(for: day)
            async let walk = fetchWalkingHeartRateAverage(for: day)
            let (r, h, a, w) = await (rhr, hrv, avg, walk)
            if r != nil || h != nil || a != nil || w != nil {
                trends.append(HeartTrend(date: day, restingHR: r, hrv: h,
                                         averageHR: a, walkingHR: w))
            }
        }
        return trends.sorted { $0.date < $1.date }
    }

    /// Lowest heart rate recorded overnight (midnight to 7 AM today) — a
    /// useful recovery indicator when the watch is worn during sleep.
    func fetchOvernightLowHeartRate(for date: Date = .startOfToday) async -> Double? {
        guard let quantityType = HKObjectType.quantityType(forIdentifier: .heartRate) else { return nil }
        let start = date
        let end   = Calendar.current.date(byAdding: .hour, value: 7, to: date) ?? date
        let predicate = HKQuery.predicateForSamples(withStart: start, end: end)

        return await withCheckedContinuation { continuation in
            let query = HKStatisticsQuery(quantityType: quantityType,
                                          quantitySamplePredicate: predicate,
                                          options: .discreteMin) { _, stats, _ in
                let unit = HKUnit.count().unitDivided(by: .minute())
                continuation.resume(returning: stats?.minimumQuantity()?.doubleValue(for: unit))
            }
            store.execute(query)
        }
    }

    // MARK: - Activity

    func fetchActivityMetrics(for date: Date = .startOfToday) async -> ActivityMetrics {
        async let steps        = fetchSumQuantity(.stepCount, unit: .count(), on: date)
        async let energy       = fetchSumQuantity(.activeEnergyBurned, unit: .kilocalorie(), on: date)
        async let exerciseMin  = fetchSumQuantity(.appleExerciseTime, unit: .minute(), on: date)
        async let standH       = fetchSumQuantity(.appleStandTime, unit: .hour(), on: date)
        async let workouts     = fetchWorkouts(on: date)

        let (s, e, ex, st, w) = await (steps, energy, exerciseMin, standH, workouts)
        return ActivityMetrics(
            date:               date,
            steps:              Int(s ?? 0),
            activeEnergyBurned: e  ?? 0,
            exerciseMinutes:    Int(ex ?? 0),
            standHours:         Int(st ?? 0),
            workouts:           w
        )
    }

    func fetchActivityTrends(days: Int = 7) async -> [ActivityTrend] {
        var trends: [ActivityTrend] = []
        for i in 0..<days {
            let day = Date.daysAgo(i)
            async let steps  = fetchSumQuantity(.stepCount, unit: .count(), on: day)
            async let energy = fetchSumQuantity(.activeEnergyBurned, unit: .kilocalorie(), on: day)
            let (s, e) = await (steps, energy)
            trends.append(ActivityTrend(date: day, steps: Int(s ?? 0), activeEnergy: e ?? 0))
        }
        return trends.sorted { $0.date < $1.date }
    }

    private func fetchWorkouts(on date: Date) async -> [WorkoutSummary] {
        let start = date
        let end   = date.endOfDay()
        let predicate = HKQuery.predicateForSamples(withStart: start, end: end)

        return await withCheckedContinuation { continuation in
            let query = HKSampleQuery(sampleType: HKObjectType.workoutType(),
                                       predicate: predicate,
                                       limit: 10,
                                       sortDescriptors: nil) { _, samples, _ in
                let workouts = (samples as? [HKWorkout] ?? []).map { w in
                    WorkoutSummary(
                        id:           UUID(),
                        activityType: w.workoutActivityType,
                        duration:     w.duration,
                        energyBurned: w.totalEnergyBurned?.doubleValue(for: .kilocalorie()) ?? 0,
                        startDate:    w.startDate,
                        endDate:      w.endDate
                    )
                }
                continuation.resume(returning: workouts)
            }
            store.execute(query)
        }
    }

    // MARK: - Baseline helpers (7-day averages)

    func fetchRestingHRBaseline(days: Int = 7) async -> Double? {
        await fetchAverage(identifier: .restingHeartRate,
                           unit: .count().unitDivided(by: .minute()),
                           days: days)
    }

    func fetchHRVBaseline(days: Int = 7) async -> Double? {
        await fetchAverage(identifier: .heartRateVariabilitySDNN,
                           unit: .secondUnit(with: .milli),
                           days: days)
    }

    func fetchSleepAverage(days: Int = 7) async -> Double? {
        var total: Double = 0
        var count = 0
        for i in 1...days {
            if let m = await fetchSleepMetrics(for: Date.daysAgo(i)) {
                total += m.totalSleepDuration / 3600
                count += 1
            }
        }
        return count > 0 ? total / Double(count) : nil
    }

    // MARK: - Generic query helpers

    private func fetchMostRecentQuantity(_ id: HKQuantityTypeIdentifier,
                                          unit: HKUnit,
                                          on date: Date) async -> Double? {
        guard let quantityType = HKObjectType.quantityType(forIdentifier: id) else { return nil }
        let start = date
        let end   = date.endOfDay()
        let predicate = HKQuery.predicateForSamples(withStart: start, end: end)
        let sortDesc  = NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: false)

        return await withCheckedContinuation { continuation in
            let query = HKSampleQuery(sampleType: quantityType,
                                       predicate: predicate,
                                       limit: 1,
                                       sortDescriptors: [sortDesc]) { _, samples, _ in
                let value = (samples as? [HKQuantitySample])?.first?.quantity.doubleValue(for: unit)
                continuation.resume(returning: value)
            }
            store.execute(query)
        }
    }

    private func fetchAverageQuantity(_ id: HKQuantityTypeIdentifier,
                                       unit: HKUnit,
                                       on date: Date) async -> Double? {
        guard let quantityType = HKObjectType.quantityType(forIdentifier: id) else { return nil }
        let start = date
        let end   = date.endOfDay()
        let predicate = HKQuery.predicateForSamples(withStart: start, end: end)

        return await withCheckedContinuation { continuation in
            let query = HKStatisticsQuery(quantityType: quantityType,
                                          quantitySamplePredicate: predicate,
                                          options: .discreteAverage) { _, stats, _ in
                let value = stats?.averageQuantity()?.doubleValue(for: unit)
                continuation.resume(returning: value)
            }
            store.execute(query)
        }
    }

    private func fetchSumQuantity(_ id: HKQuantityTypeIdentifier,
                                   unit: HKUnit,
                                   on date: Date) async -> Double? {
        guard let quantityType = HKObjectType.quantityType(forIdentifier: id) else { return nil }
        let start = date
        let end   = date.endOfDay()
        let predicate = HKQuery.predicateForSamples(withStart: start, end: end)

        return await withCheckedContinuation { continuation in
            let query = HKStatisticsQuery(quantityType: quantityType,
                                          quantitySamplePredicate: predicate,
                                          options: .cumulativeSum) { _, stats, _ in
                let value = stats?.sumQuantity()?.doubleValue(for: unit)
                continuation.resume(returning: value)
            }
            store.execute(query)
        }
    }

    private func fetchAverage(identifier: HKQuantityTypeIdentifier,
                               unit: HKUnit,
                               days: Int) async -> Double? {
        var values: [Double] = []
        for i in 0..<days {
            let day = Date.daysAgo(i)
            if let v = await fetchMostRecentQuantity(identifier, unit: unit, on: day) {
                values.append(v)
            }
        }
        guard !values.isEmpty else { return nil }
        return values.reduce(0, +) / Double(values.count)
    }
}
