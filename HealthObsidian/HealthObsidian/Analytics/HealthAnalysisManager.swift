//
//  HealthAnalysisManager.swift
//  HealthObsidian
//

import Combine
import Foundation

@MainActor
final class HealthAnalysisManager: ObservableObject {
    enum LoadState: Equatable {
        case idle
        case loading
        case loaded(DailyHealth)
        case failed(String)

        var isBusy: Bool {
            if case .loading = self {
                return true
            }
            return false
        }
    }

    @Published private(set) var state: LoadState = .idle
    @Published private(set) var recentTrend: [DailyAnalysisSnapshot] = []
    @Published private(set) var lifestyleImpacts: [LifestyleImpactItem] = []

    private let healthProvider: any DailyHealthProviding
    private let checkInStore: DailyCheckInStore
    let historyStore: HealthAnalysisHistoryStore
    private let calendar: Calendar
    private let now: () -> Date

    init(
        healthProvider: any DailyHealthProviding,
        checkInStore: DailyCheckInStore,
        historyStore: HealthAnalysisHistoryStore,
        calendar: Calendar = .autoupdatingCurrent,
        now: @escaping () -> Date = { .now }
    ) {
        self.healthProvider = healthProvider
        self.checkInStore = checkInStore
        self.historyStore = historyStore
        self.calendar = calendar
        self.now = now
    }

    var currentHealth: DailyHealth? {
        if case let .loaded(health) = state {
            return health
        }
        return nil
    }

    func refreshDerivedCaches(for reportDate: Date) {
        recentTrend = historyStore.recentSnapshots(endingAt: reportDate, days: 7, calendar: calendar)
        lifestyleImpacts = LifestyleImpactAnalyzer.analyze(
            checkIns: checkInStore.allCheckIns(),
            snapshots: historyStore.allSnapshots()
        )
    }

    func loadAnalysis(for reportDate: Date) async {
        guard !state.isBusy else {
            return
        }

        let capturedNow = now()
        guard let snapshot = HealthTimeSnapshot.make(
            reportDate: reportDate,
            now: capturedNow,
            calendar: calendar,
            sleepTargetSeconds: historyStore.sleepTargetSeconds
        ) else {
            state = .failed("无法分析未来日期的数据。")
            return
        }

        state = .loading
        do {
            try await healthProvider.requestExportAuthorization()
            var health = try await healthProvider.fetchDailyHealth(snapshot: snapshot)
            health.reportDate = snapshot.reportDate
            health.activityDate = snapshot.activityDate
            health.generatedAt = snapshot.generatedAt
            health.checkIn = checkInStore.checkIn(for: snapshot.reportDate, calendar: snapshot.calendar)
            if health.analysis == nil {
                let fallback = HealthAnalyticsEngine.analyze(
                    health: health,
                    baseline: HealthBaselineContext(sleepTargetSeconds: historyStore.sleepTargetSeconds)
                )
                health.analysis = fallback.hasAnyMetric ? fallback : nil
            }
            historyStore.record(health: health, calendar: snapshot.calendar)
            refreshDerivedCaches(for: snapshot.reportDate)
            state = .loaded(health)
        } catch {
            refreshDerivedCaches(for: snapshot.reportDate)
            state = .failed(error.localizedDescription)
        }
    }
}
