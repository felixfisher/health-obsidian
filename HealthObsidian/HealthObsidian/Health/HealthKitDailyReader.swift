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

        return DailyHealth(
            reportDate: snapshot.reportDate,
            activityDate: snapshot.activityDate,
            generatedAt: snapshot.generatedAt,
            activity: ActivitySummary(
                steps: steps,
                walkingRunningDistanceKm: distanceKm,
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
                restingHeartRateMeasuredAt: restingHR?.value == nil ? nil : restingHR?.measuredAt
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
    }

    func fetchStepCount(in interval: DateInterval) async throws -> Double? {
        try await cumulativeCount(
            .stepCount,
            predicate: predicate(for: interval, strict: true)
        )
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

        let inputs: [SleepSampleInput] = samples.compactMap { sample in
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

        return SleepAggregator.summarize(samples: inputs, window: window)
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
