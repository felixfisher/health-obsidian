//
//  HealthKitDailyReader.swift
//  HealthObsidian
//

import Foundation
import HealthKit

@MainActor
final class HealthKitDailyReader {
    private let healthStore: HKHealthStore

    init(healthStore: HKHealthStore) {
        self.healthStore = healthStore
    }

    func requestReadAuthorization(for types: Set<HKObjectType>) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            healthStore.requestAuthorization(toShare: [], read: types) { success, error in
                if let error {
                    continuation.resume(throwing: error)
                } else if success {
                    continuation.resume()
                } else {
                    continuation.resume(throwing: HealthKitError.authorizationRequestFailed)
                }
            }
        }
    }

    func readDailyHealth(snapshot: HealthTimeSnapshot) async -> DailyHealth {
        var warnings: [String] = []
        let activityPredicate = predicate(for: snapshot.activityInterval, strict: true)
        let sleepPredicate = predicate(for: snapshot.sleepInterval, strict: false)

        let steps = await metric("steps", warnings: &warnings) {
            try await cumulativeCount(.stepCount, predicate: activityPredicate)
        }.flatMap(HealthValueNormalizer.intCount)

        let distanceKm = await metric("walking_running_distance", warnings: &warnings) {
            try await cumulativeSum(
                .distanceWalkingRunning,
                unit: HKUnit.meterUnit(with: .kilo),
                predicate: activityPredicate
            )
        }.flatMap { HealthValueNormalizer.rounded($0, scale: 3) }

        let activeEnergy = await metric("active_energy", warnings: &warnings) {
            try await cumulativeSum(
                .activeEnergyBurned,
                unit: .kilocalorie(),
                predicate: activityPredicate
            )
        }.flatMap(HealthValueNormalizer.kilocalories)

        let exerciseMinutes = await metric("exercise_minutes", warnings: &warnings) {
            try await cumulativeSum(
                .appleExerciseTime,
                unit: .minute(),
                predicate: activityPredicate
            )
        }.flatMap(HealthValueNormalizer.exerciseMinutes)

        let restingEnergy = await metric("resting_energy", warnings: &warnings) {
            try await cumulativeSum(
                .basalEnergyBurned,
                unit: .kilocalorie(),
                predicate: activityPredicate
            )
        }.flatMap(HealthValueNormalizer.kilocalories)

        let flights = await metric("flights_climbed", warnings: &warnings) {
            try await cumulativeCount(.flightsClimbed, predicate: activityPredicate)
        }.flatMap(HealthValueNormalizer.intCount)

        let stepLengthCm = await metric("walking_step_length", warnings: &warnings) {
            try await average(
                .walkingStepLength,
                unit: HKUnit.meterUnit(with: .centi),
                predicate: activityPredicate
            )
        }.flatMap { HealthValueNormalizer.rounded($0, scale: 1) }

        let walkingSpeedKmh = await metric("walking_speed", warnings: &warnings) {
            try await average(
                .walkingSpeed,
                unit: HKUnit.meterUnit(with: .kilo).unitDivided(by: .hour()),
                predicate: activityPredicate
            )
        }.flatMap { HealthValueNormalizer.rounded($0, scale: 2) }

        let headphoneDb = await metric("headphone_audio_exposure", warnings: &warnings) {
            try await average(
                .headphoneAudioExposure,
                unit: .decibelAWeightedSoundPressureLevel(),
                predicate: activityPredicate
            )
        }.flatMap(HealthValueNormalizer.decibels)

        let heartRate = await metric("heart_rate", warnings: &warnings) {
            try await heartRateStatistics(predicate: activityPredicate)
        }

        let restingHR = await metric("resting_heart_rate", warnings: &warnings) {
            try await mostRecentQuantity(
                .restingHeartRate,
                unit: HKUnit.count().unitDivided(by: .minute()),
                predicate: activityPredicate
            )
        }

        // Prefer overnight/sleep HRV (Athlytic-style morning readiness), fall back to full activity day.
        let hrvMs = await metric("hrv", warnings: &warnings) {
            let unit = HKUnit.secondUnit(with: .milli)
            if let sleepHRV = try await average(.heartRateVariabilitySDNN, unit: unit, predicate: sleepPredicate) {
                return sleepHRV
            }
            return try await average(.heartRateVariabilitySDNN, unit: unit, predicate: activityPredicate)
        }.flatMap(HealthValueNormalizer.hrvMilliseconds)

        let vo2Unit = Self.vo2MaxUnit
        let vo2Max = await metric("vo2_max", warnings: &warnings) {
            let inActivity = try await mostRecentQuantity(
                .vo2Max,
                unit: vo2Unit,
                predicate: activityPredicate
            )
            if inActivity.value != nil {
                return inActivity
            }
            return try await mostRecentSample(
                .vo2Max,
                unit: vo2Unit,
                end: snapshot.weightQueryEnd
            )
        }

        let respiratoryRate = await metric("respiratory_rate", warnings: &warnings) {
            let unit = HKUnit.count().unitDivided(by: .minute())
            if let sleepResp = try await average(.respiratoryRate, unit: unit, predicate: sleepPredicate) {
                return sleepResp
            }
            return try await average(.respiratoryRate, unit: unit, predicate: activityPredicate)
        }.flatMap(HealthValueNormalizer.respiratoryRate)

        let bloodOxygen = await metric("blood_oxygen", warnings: &warnings) {
            let unit = HKUnit.percent()
            if let sleepSpO2 = try await average(.oxygenSaturation, unit: unit, predicate: sleepPredicate) {
                return sleepSpO2
            }
            return try await average(.oxygenSaturation, unit: unit, predicate: activityPredicate)
        }.flatMap(HealthValueNormalizer.bloodOxygenPercent(fromFraction:))

        let weight = await metric("body_weight", warnings: &warnings) {
            try await mostRecentSample(
                .bodyMass,
                unit: .gramUnit(with: .kilo),
                end: snapshot.weightQueryEnd
            )
        }

        let sleep = await metric("sleep", warnings: &warnings) {
            try await sleepSummary(in: snapshot.sleepInterval)
        }

        var health = DailyHealth(
            reportDate: snapshot.reportDate,
            activityDate: snapshot.activityDate,
            generatedAt: snapshot.generatedAt,
            activity: ActivitySummary(
                steps: steps,
                walkingRunningDistanceKm: distanceKm,
                activeEnergyKcal: activeEnergy,
                exerciseMinutes: exerciseMinutes,
                restingEnergyKcal: restingEnergy,
                flightsClimbed: flights
            ),
            mobility: MobilitySummary(
                walkingStepLengthCm: stepLengthCm,
                walkingSpeedKmh: walkingSpeedKmh
            ),
            heart: HeartSummary(
                heartRateMinBpm: heartRate?.min,
                heartRateAvgBpm: heartRate?.avg,
                heartRateMaxBpm: heartRate?.max,
                restingHeartRateBpm: restingHR?.value.flatMap(HealthValueNormalizer.heartRateBPM),
                restingHeartRateMeasuredAt: restingHR?.value == nil ? nil : restingHR?.measuredAt,
                hrvMs: hrvMs,
                vo2Max: vo2Max?.value.flatMap(HealthValueNormalizer.vo2Max),
                vo2MaxMeasuredAt: vo2Max?.value == nil ? nil : vo2Max?.measuredAt,
                respiratoryRateRpm: respiratoryRate,
                bloodOxygenPct: bloodOxygen
            ),
            hearing: HearingSummary(
                headphoneAudioExposureDb: headphoneDb
            ),
            sleep: sleep ?? nil,
            body: BodyMeasurement(
                weightKg: weight?.value.flatMap(HealthValueNormalizer.weightKilograms),
                measuredAt: weight?.value == nil ? nil : weight?.measuredAt
            ),
            warnings: warnings
        )

        let baseline = await readBaselineContext(snapshot: snapshot, currentSleep: health.sleep)
        let analysis = HealthAnalyticsEngine.analyze(health: health, baseline: baseline)
        health.analysis = analysis.hasAnyMetric ? analysis : nil

        return health
    }

    func fetchStepCount(in interval: DateInterval) async throws -> Double? {
        try await cumulativeCount(
            .stepCount,
            predicate: predicate(for: interval, strict: true)
        )
    }

    // MARK: - 60-Day Personal Rolling Baseline & 7-Day Sleep Debt

    private func readBaselineContext(
        snapshot: HealthTimeSnapshot,
        currentSleep: SleepSummary?
    ) async -> HealthBaselineContext {
        let calendar = snapshot.calendar
        let windowDays = HealthBaselineContext.defaultWindowDays
        let baselineEnd = snapshot.activityDate
        let baselineStart = calendar.date(byAdding: .day, value: -windowDays, to: baselineEnd) ?? baselineEnd

        let hrvDaily = (try? await dailyStatistics(
            .heartRateVariabilitySDNN,
            unit: HKUnit.secondUnit(with: .milli),
            options: .discreteAverage,
            start: baselineStart,
            end: baselineEnd,
            calendar: calendar
        )) ?? []

        let rhrDaily = (try? await dailyStatistics(
            .restingHeartRate,
            unit: HKUnit.count().unitDivided(by: .minute()),
            options: .discreteAverage,
            start: baselineStart,
            end: baselineEnd,
            calendar: calendar
        )) ?? []

        let activeEnergyDaily = (try? await dailyStatistics(
            .activeEnergyBurned,
            unit: .kilocalorie(),
            options: .cumulativeSum,
            start: baselineStart,
            end: baselineEnd,
            calendar: calendar
        )) ?? []

        let recentSleep = await recentSleepDurations(
            endingAtReportDate: snapshot.reportDate,
            days: 7,
            currentSleep: currentSleep,
            calendar: calendar
        )

        return HealthBaselineContext(
            hrvBaseline: HealthAnalyticsEngine.baselineStats(from: hrvDaily, windowDays: windowDays),
            restingHeartRateBaseline: HealthAnalyticsEngine.baselineStats(from: rhrDaily, windowDays: windowDays),
            activeEnergyBaseline: HealthAnalyticsEngine.baselineStats(from: activeEnergyDaily, windowDays: windowDays),
            sleepDurationBaselineSeconds: HealthAnalyticsEngine.baselineStats(from: recentSleep, windowDays: 7),
            recentSleepDurationsSeconds: recentSleep,
            sleepTargetSeconds: snapshot.sleepTargetSeconds
        )
    }

    private func dailyStatistics(
        _ identifier: HKQuantityTypeIdentifier,
        unit: HKUnit,
        options: HKStatisticsOptions,
        start: Date,
        end: Date,
        calendar: Calendar
    ) async throws -> [Double] {
        guard end > start else {
            return []
        }
        let type = try quantityType(identifier)
        let predicate = HKQuery.predicateForSamples(withStart: start, end: end, options: .strictStartDate)
        let interval = DateComponents(day: 1)

        return try await withCheckedThrowingContinuation { continuation in
            let query = HKStatisticsCollectionQuery(
                quantityType: type,
                quantitySamplePredicate: predicate,
                options: options,
                anchorDate: start,
                intervalComponents: interval
            )
            query.initialResultsHandler = { _, collection, error in
                if let error {
                    continuation.resume(throwing: error)
                    return
                }
                guard let collection else {
                    continuation.resume(returning: [])
                    return
                }
                var values: [Double] = []
                let lastDayStart = calendar.date(byAdding: .second, value: -1, to: end) ?? end
                collection.enumerateStatistics(from: start, to: lastDayStart) { stats, _ in
                    let quantity: HKQuantity?
                    if options.contains(.cumulativeSum) {
                        quantity = stats.sumQuantity()
                    } else {
                        quantity = stats.averageQuantity()
                    }
                    if let raw = quantity?.doubleValue(for: unit), raw.isFinite, raw > 0 {
                        values.append(raw)
                    }
                }
                continuation.resume(returning: values)
            }
            healthStore.execute(query)
        }
    }

    private func recentSleepDurations(
        endingAtReportDate reportDate: Date,
        days: Int,
        currentSleep: SleepSummary?,
        calendar: Calendar
    ) async -> [TimeInterval] {
        guard days > 0,
              let earliestReportDate = calendar.date(byAdding: .day, value: -(days - 1), to: reportDate),
              let firstWindow = HealthDateRange.sleepWindow(forReportDate: earliestReportDate, calendar: calendar),
              let lastWindow = HealthDateRange.sleepWindow(forReportDate: reportDate, calendar: calendar)
        else {
            if let total = currentSleep?.totalSleepSeconds, total > 0 {
                return [total]
            }
            return []
        }

        let wideInterval = DateInterval(start: firstWindow.start, end: lastWindow.end)
        guard let inputs = try? await sleepSampleInputs(in: wideInterval) else {
            if let total = currentSleep?.totalSleepSeconds, total > 0 {
                return [total]
            }
            return []
        }

        var durations: [TimeInterval] = []
        for offset in stride(from: -(days - 1), through: 0, by: 1) {
            guard let targetDate = calendar.date(byAdding: .day, value: offset, to: reportDate),
                  let window = HealthDateRange.sleepWindow(forReportDate: targetDate, calendar: calendar)
            else {
                continue
            }
            if offset == 0, let currentTotal = currentSleep?.totalSleepSeconds, currentTotal > 0 {
                durations.append(currentTotal)
                continue
            }
            let summary = SleepAggregator.summarize(samples: inputs, window: window)
            if let total = summary?.totalSleepSeconds, total > 0 {
                durations.append(total)
            }
        }
        return durations
    }

    // MARK: - Metric Query Helpers

    private static var vo2MaxUnit: HKUnit {
        HKUnit.literUnit(with: .milli)
            .unitDivided(by: HKUnit.gramUnit(with: .kilo))
            .unitDivided(by: HKUnit.minute())
    }

    private func metric<T>(
        _ name: String,
        warnings: inout [String],
        _ work: () async throws -> T?
    ) async -> T? {
        do {
            return try await work()
        } catch {
            warnings.append("\(name): \(error.localizedDescription)")
            return nil
        }
    }

    private func cumulativeCount(
        _ identifier: HKQuantityTypeIdentifier,
        predicate: NSPredicate
    ) async throws -> Double? {
        try await statistics(identifier, options: .cumulativeSum, predicate: predicate)?
            .sumQuantity()?
            .doubleValue(for: .count())
    }

    private func cumulativeSum(
        _ identifier: HKQuantityTypeIdentifier,
        unit: HKUnit,
        predicate: NSPredicate
    ) async throws -> Double? {
        try await statistics(identifier, options: .cumulativeSum, predicate: predicate)?
            .sumQuantity()?
            .doubleValue(for: unit)
    }

    private func average(
        _ identifier: HKQuantityTypeIdentifier,
        unit: HKUnit,
        predicate: NSPredicate
    ) async throws -> Double? {
        try await statistics(identifier, options: .discreteAverage, predicate: predicate)?
            .averageQuantity()?
            .doubleValue(for: unit)
    }

    private func heartRateStatistics(
        predicate: NSPredicate
    ) async throws -> (min: Double?, avg: Double?, max: Double?) {
        let unit = HKUnit.count().unitDivided(by: .minute())
        let result = try await statistics(
            .heartRate,
            options: [.discreteAverage, .discreteMin, .discreteMax],
            predicate: predicate
        )
        func bpm(_ quantity: HKQuantity?) -> Double? {
            guard let quantity else {
                return nil
            }
            return HealthValueNormalizer.heartRateBPM(quantity.doubleValue(for: unit))
        }
        return (
            min: bpm(result?.minimumQuantity()),
            avg: bpm(result?.averageQuantity()),
            max: bpm(result?.maximumQuantity())
        )
    }

    private func mostRecentQuantity(
        _ identifier: HKQuantityTypeIdentifier,
        unit: HKUnit,
        predicate: NSPredicate
    ) async throws -> (value: Double?, measuredAt: Date?) {
        let result = try await statistics(identifier, options: .mostRecent, predicate: predicate)
        let value = result?.mostRecentQuantity()?.doubleValue(for: unit)
        let measuredAt = result?.mostRecentQuantityDateInterval()?.end
        return (value, measuredAt)
    }

    private func mostRecentSample(
        _ identifier: HKQuantityTypeIdentifier,
        unit: HKUnit,
        end: Date
    ) async throws -> (value: Double?, measuredAt: Date?) {
        let type = try quantityType(identifier)
        let predicate = HKQuery.predicateForSamples(
            withStart: nil,
            end: end,
            options: .strictEndDate
        )
        let sort = NSSortDescriptor(key: HKSampleSortIdentifierEndDate, ascending: false)
        let samples: [HKSample] = try await withCheckedThrowingContinuation { continuation in
            let query = HKSampleQuery(
                sampleType: type,
                predicate: predicate,
                limit: 1,
                sortDescriptors: [sort]
            ) { _, results, error in
                if let error {
                    continuation.resume(throwing: error)
                } else {
                    continuation.resume(returning: results ?? [])
                }
            }
            healthStore.execute(query)
        }

        guard let sample = samples.first as? HKQuantitySample else {
            return (nil, nil)
        }
        return (sample.quantity.doubleValue(for: unit), sample.endDate)
    }

    private func sleepSummary(in window: DateInterval) async throws -> SleepSummary? {
        let inputs = try await sleepSampleInputs(in: window)
        return SleepAggregator.summarize(samples: inputs, window: window)
    }

    private func sleepSampleInputs(in window: DateInterval) async throws -> [SleepSampleInput] {
        guard let sleepType = HKCategoryType.categoryType(forIdentifier: .sleepAnalysis) else {
            throw HealthKitError.metricUnavailable("sleep")
        }

        let predicate = HKQuery.predicateForSamples(
            withStart: window.start,
            end: window.end,
            options: []
        )
        let samples: [HKSample] = try await withCheckedThrowingContinuation { continuation in
            let query = HKSampleQuery(
                sampleType: sleepType,
                predicate: predicate,
                limit: HKObjectQueryNoLimit,
                sortDescriptors: [
                    NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: true)
                ]
            ) { _, results, error in
                if let error {
                    continuation.resume(throwing: error)
                } else {
                    continuation.resume(returning: results ?? [])
                }
            }
            healthStore.execute(query)
        }

        return samples.compactMap { sample in
            guard let category = sample as? HKCategorySample,
                  let stage = SleepStage(healthKitValue: category.value)
            else {
                return nil
            }

            let identity = SleepSourceIdentity(
                bundleIdentifier: category.sourceRevision.source.bundleIdentifier,
                productType: category.sourceRevision.productType,
                deviceName: category.device?.name,
                deviceModel: category.device?.model,
                manufacturer: category.device?.manufacturer
            )
            return SleepSampleInput(
                start: category.startDate,
                end: category.endDate,
                stage: stage,
                sourceID: identity.groupingID,
                sourceLabel: identity.displayLabel,
                isAppleWatch: AppleWatchSourceDetector.isAppleWatch(identity)
            )
        }
    }

    private func statistics(
        _ identifier: HKQuantityTypeIdentifier,
        options: HKStatisticsOptions,
        predicate: NSPredicate
    ) async throws -> HKStatistics? {
        let type = try quantityType(identifier)
        return try await withCheckedThrowingContinuation { continuation in
            let query = HKStatisticsQuery(
                quantityType: type,
                quantitySamplePredicate: predicate,
                options: options
            ) { _, statistics, error in
                if let error {
                    continuation.resume(throwing: error)
                } else {
                    continuation.resume(returning: statistics)
                }
            }
            healthStore.execute(query)
        }
    }

    private func quantityType(_ identifier: HKQuantityTypeIdentifier) throws -> HKQuantityType {
        guard let type = HKQuantityType.quantityType(forIdentifier: identifier) else {
            throw HealthKitError.metricUnavailable(identifier.rawValue)
        }
        return type
    }

    private func predicate(for interval: DateInterval, strict: Bool) -> NSPredicate {
        HKQuery.predicateForSamples(
            withStart: interval.start,
            end: interval.end,
            options: strict ? [.strictStartDate, .strictEndDate] : []
        )
    }
}

extension SleepStage {
    init?(healthKitValue: Int) {
        switch healthKitValue {
        case HKCategoryValueSleepAnalysis.inBed.rawValue:
            self = .inBed
        case HKCategoryValueSleepAnalysis.awake.rawValue:
            self = .awake
        case HKCategoryValueSleepAnalysis.asleepCore.rawValue:
            self = .core
        case HKCategoryValueSleepAnalysis.asleepDeep.rawValue:
            self = .deep
        case HKCategoryValueSleepAnalysis.asleepREM.rawValue:
            self = .rem
        case HKCategoryValueSleepAnalysis.asleepUnspecified.rawValue:
            self = .unspecified
        default:
            return nil
        }
    }
}
