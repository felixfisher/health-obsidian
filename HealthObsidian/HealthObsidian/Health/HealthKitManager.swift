//
//  HealthKitManager.swift
//  HealthObsidian
//

import Combine
import Foundation
import HealthKit

@MainActor
final class HealthKitManager: ObservableObject, YesterdayStepProviding, DailyHealthProviding {
    enum State: Equatable {
        case idle
        case requestingAuthorization
        case loading
        case loaded(steps: Int, activityDate: Date)
        case noData(activityDate: Date)
        case unavailable
        case failed(message: String)

        var isBusy: Bool {
            switch self {
            case .requestingAuthorization, .loading:
                true
            default:
                false
            }
        }
    }

    @Published private(set) var state: State = .idle

    private let reader: HealthKitDailyReader
    private let calendar: Calendar
    private let now: () -> Date

    init(
        healthStore: HKHealthStore = HKHealthStore(),
        calendar: Calendar = .autoupdatingCurrent,
        now: @escaping () -> Date = { .now }
    ) {
        self.reader = HealthKitDailyReader(healthStore: healthStore)
        self.calendar = calendar
        self.now = now
    }

    func connectAndLoadYesterdaySteps() async {
        guard !state.isBusy else {
            return
        }

        _ = try? await fetchYesterdaySteps()
    }

    func fetchYesterdaySteps() async throws -> YesterdayStepCount {
        guard HKHealthStore.isHealthDataAvailable() else {
            state = .unavailable
            throw HealthKitError.unavailable
        }

        do {
            state = .requestingAuthorization
            try await reader.requestReadAuthorization(for: Self.stepReadTypes)

            guard let interval = HealthDateRange.yesterday(calendar: calendar, now: now()) else {
                throw HealthKitError.dateRangeUnavailable
            }

            state = .loading
            let steps = try await reader.fetchStepCount(in: interval)

            if let steps {
                guard let stepCount = HealthValueNormalizer.stepCount(from: steps) else {
                    throw HealthKitError.invalidStepCount
                }

                state = .loaded(steps: stepCount, activityDate: interval.start)
                return YesterdayStepCount(
                    reportDate: interval.end,
                    activityDate: interval.start,
                    steps: stepCount
                )
            } else {
                state = .noData(activityDate: interval.start)
                return YesterdayStepCount(
                    reportDate: interval.end,
                    activityDate: interval.start,
                    steps: nil
                )
            }
        } catch {
            if state != .unavailable {
                state = .failed(message: error.localizedDescription)
            }
            throw error
        }
    }

    func requestExportAuthorization() async throws {
        guard HKHealthStore.isHealthDataAvailable() else {
            state = .unavailable
            throw HealthKitError.unavailable
        }

        state = .requestingAuthorization
        do {
            try await reader.requestReadAuthorization(for: Self.exportReadTypes)
        } catch {
            state = .failed(message: error.localizedDescription)
            throw error
        }
    }

    func fetchDailyHealth(snapshot: HealthTimeSnapshot) async throws -> DailyHealth {
        guard HKHealthStore.isHealthDataAvailable() else {
            state = .unavailable
            throw HealthKitError.unavailable
        }

        state = .loading
        let health = await reader.readDailyHealth(snapshot: snapshot)
        if let steps = health.activity.steps {
            state = .loaded(steps: steps, activityDate: snapshot.activityDate)
        } else {
            state = .noData(activityDate: snapshot.activityDate)
        }
        return health
    }

    private static var stepReadTypes: Set<HKObjectType> {
        Set([HKQuantityType.quantityType(forIdentifier: .stepCount)].compactMap { $0 })
    }

    private static var exportReadTypes: Set<HKObjectType> {
        let quantityIdentifiers: [HKQuantityTypeIdentifier] = [
            .stepCount,
            .distanceWalkingRunning,
            .activeEnergyBurned,
            .appleExerciseTime,
            .basalEnergyBurned,
            .flightsClimbed,
            .walkingStepLength,
            .walkingSpeed,
            .headphoneAudioExposure,
            .heartRate,
            .restingHeartRate,
            .heartRateVariabilitySDNN,
            .vo2Max,
            .respiratoryRate,
            .oxygenSaturation,
            .bodyMass
        ]
        var types = Set<HKObjectType>()
        for identifier in quantityIdentifiers {
            if let type = HKQuantityType.quantityType(forIdentifier: identifier) {
                types.insert(type)
            }
        }
        if let sleep = HKCategoryType.categoryType(forIdentifier: .sleepAnalysis) {
            types.insert(sleep)
        }
        return types
    }
}

enum HealthKitError: LocalizedError, Equatable {
    case authorizationRequestFailed
    case dateRangeUnavailable
    case invalidStepCount
    case stepTypeUnavailable
    case unavailable
    case metricUnavailable(String)

    var errorDescription: String? {
        switch self {
        case .authorizationRequestFailed:
            "Apple Health 授权请求未完成。"
        case .dateRangeUnavailable:
            "无法计算昨日的日期范围。"
        case .invalidStepCount:
            "Apple Health 返回了无效的步数数据。"
        case .stepTypeUnavailable:
            "当前设备不支持读取步数。"
        case .unavailable:
            "请在支持 Apple Health 的 iPhone 上运行。"
        case let .metricUnavailable(name):
            "当前设备不支持读取 \(name)。"
        }
    }
}
