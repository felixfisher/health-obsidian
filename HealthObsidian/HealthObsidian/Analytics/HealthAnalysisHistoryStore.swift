//
//  HealthAnalysisHistoryStore.swift
//  HealthObsidian
//

import Combine
import Foundation

@MainActor
final class HealthAnalysisHistoryStore: ObservableObject {
    nonisolated static let defaultStorageKey = "healthObsidian.analysisHistory.v1"
    nonisolated static let defaultSleepTargetKey = "healthObsidian.sleepTargetHours.v1"
    nonisolated static let maxRetainedDays = 90

    @Published private(set) var snapshotsByDay: [String: DailyAnalysisSnapshot]
    @Published var sleepTargetHours: Double {
        didSet {
            let clamped = min(max(sleepTargetHours, 5.0), 11.0)
            if clamped != sleepTargetHours {
                sleepTargetHours = clamped
                return
            }
            defaults.set(clamped, forKey: sleepTargetKey)
        }
    }

    private let defaults: UserDefaults
    private let storageKey: String
    private let sleepTargetKey: String
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    var sleepTargetSeconds: TimeInterval {
        sleepTargetHours * 3_600
    }

    init(
        defaults: UserDefaults = .standard,
        storageKey: String = HealthAnalysisHistoryStore.defaultStorageKey,
        sleepTargetKey: String = HealthAnalysisHistoryStore.defaultSleepTargetKey
    ) {
        self.defaults = defaults
        self.storageKey = storageKey
        self.sleepTargetKey = sleepTargetKey
        let savedTarget = defaults.object(forKey: sleepTargetKey) as? Double ?? 7.5
        self.sleepTargetHours = min(max(savedTarget, 5.0), 11.0)
        self.snapshotsByDay = Self.load(defaults: defaults, storageKey: storageKey, decoder: decoder)
    }

    func record(health: DailyHealth, calendar: Calendar) {
        guard let analysis = health.analysis, analysis.hasAnyMetric else {
            return
        }
        let dayKey = HealthDateRange.dayStamp(health.reportDate, calendar: calendar)
        let snapshot = DailyAnalysisSnapshot(
            dayKey: dayKey,
            recoveryScore: analysis.recoveryScore,
            exertionScore: analysis.exertionScore,
            sleepScore: analysis.sleepScore,
            bodyBattery: analysis.bodyBattery,
            stressScore: analysis.stressScore,
            hrvMs: health.heart.hrvMs,
            restingHeartRateBpm: health.heart.restingHeartRateBpm,
            sleepTotalSeconds: health.sleep?.totalSleepSeconds,
            updatedAt: health.generatedAt
        )
        save(snapshot)
    }

    func save(_ snapshot: DailyAnalysisSnapshot) {
        var updated = snapshotsByDay
        updated[snapshot.dayKey] = snapshot
        if updated.count > Self.maxRetainedDays {
            let sortedKeys = updated.keys.sorted()
            let overflow = updated.count - Self.maxRetainedDays
            for key in sortedKeys.prefix(overflow) {
                updated.removeValue(forKey: key)
            }
        }
        snapshotsByDay = updated
        if let data = try? encoder.encode(updated) {
            defaults.set(data, forKey: storageKey)
        }
    }

    func recentSnapshots(endingAt reportDate: Date, days: Int = 7, calendar: Calendar) -> [DailyAnalysisSnapshot] {
        guard days > 0 else {
            return []
        }
        let endDay = calendar.startOfDay(for: reportDate)
        var result: [DailyAnalysisSnapshot] = []
        for offset in stride(from: -(days - 1), through: 0, by: 1) {
            guard let date = calendar.date(byAdding: .day, value: offset, to: endDay) else {
                continue
            }
            let key = HealthDateRange.dayStamp(date, calendar: calendar)
            if let snapshot = snapshotsByDay[key] {
                result.append(snapshot)
            }
        }
        return result
    }

    func allSnapshots() -> [String: DailyAnalysisSnapshot] {
        snapshotsByDay
    }

    private static func load(
        defaults: UserDefaults,
        storageKey: String,
        decoder: JSONDecoder
    ) -> [String: DailyAnalysisSnapshot] {
        guard let data = defaults.data(forKey: storageKey),
              let decoded = try? decoder.decode([String: DailyAnalysisSnapshot].self, from: data)
        else {
            return [:]
        }
        return decoded
    }
}
