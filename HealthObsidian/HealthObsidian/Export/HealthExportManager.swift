//
//  HealthExportManager.swift
//  HealthObsidian
//

import Combine
import Foundation

@MainActor
final class HealthExportManager: ObservableObject {
    enum State: Equatable {
        case idle
        case requestingAuthorization
        case readingHealth
        case writing
        case succeeded(relativePath: String, exportedAt: Date, warnings: [String])
        case failed(message: String)

        var isBusy: Bool {
            switch self {
            case .requestingAuthorization, .readingHealth, .writing:
                true
            default:
                false
            }
        }
    }

    @Published private(set) var state: State = .idle

    private let healthProvider: any DailyHealthProviding
    private let vault: any VaultWriting
    private let checkInProvider: (any DailyCheckInProviding)?
    private let settingsStore: NoteWriteSettingsStore
    private let historyStore: HealthAnalysisHistoryStore?
    private let calendar: Calendar
    private let now: () -> Date

    init(
        healthProvider: any DailyHealthProviding,
        vault: any VaultWriting,
        checkInProvider: (any DailyCheckInProviding)? = nil,
        settingsStore: NoteWriteSettingsStore,
        historyStore: HealthAnalysisHistoryStore? = nil,
        calendar: Calendar = .autoupdatingCurrent,
        now: @escaping () -> Date = { .now }
    ) {
        self.healthProvider = healthProvider
        self.vault = vault
        self.checkInProvider = checkInProvider
        self.settingsStore = settingsStore
        self.historyStore = historyStore
        self.calendar = calendar
        self.now = now
    }

    convenience init(
        stepProvider: any DailyHealthProviding,
        vault: any VaultWriting,
        checkInProvider: (any DailyCheckInProviding)? = nil,
        settingsStore: NoteWriteSettingsStore,
        historyStore: HealthAnalysisHistoryStore? = nil,
        calendar: Calendar = .autoupdatingCurrent,
        now: @escaping () -> Date = { .now }
    ) {
        self.init(
            healthProvider: stepProvider,
            vault: vault,
            checkInProvider: checkInProvider,
            settingsStore: settingsStore,
            historyStore: historyStore,
            calendar: calendar,
            now: now
        )
    }

    func exportYesterday() async {
        await exportSelectedDate(now())
    }

    func exportSelectedDate(_ reportDate: Date) async {
        guard !state.isBusy, !vault.isBusy else {
            return
        }

        if let folderMessage = vault.folderUnavailabilityMessage {
            state = .failed(message: folderMessage)
            return
        }

        let capturedNow = now()
        if HealthDateRange.isFutureReportDate(reportDate, now: capturedNow, calendar: calendar) {
            state = .failed(message: "不能导出未来日期的健康日报。")
            return
        }

        let sleepTarget = historyStore?.sleepTargetSeconds ?? HealthBaselineContext.defaultSleepTargetSeconds
        guard let snapshot = HealthTimeSnapshot.make(
            reportDate: reportDate,
            now: capturedNow,
            calendar: calendar,
            sleepTargetSeconds: sleepTarget
        ) else {
            state = .failed(message: HealthKitError.dateRangeUnavailable.localizedDescription)
            return
        }

        do {
            let settings = settingsStore.settings
            try settings.validate(calendar: snapshot.calendar)
            let resolved = try DailyNotePathResolver.resolve(
                settings: settings,
                date: snapshot.reportDate,
                calendar: snapshot.calendar
            )

            state = .requestingAuthorization
            try await healthProvider.requestExportAuthorization()

            state = .readingHealth
            var health = try await healthProvider.fetchDailyHealth(snapshot: snapshot)
            health.reportDate = snapshot.reportDate
            health.activityDate = snapshot.activityDate
            health.generatedAt = snapshot.generatedAt
            health.checkIn = checkInProvider?.checkIn(
                for: snapshot.reportDate,
                calendar: snapshot.calendar
            )
            if health.analysis == nil {
                let fallback = HealthAnalyticsEngine.analyze(
                    health: health,
                    baseline: HealthBaselineContext(sleepTargetSeconds: snapshot.sleepTargetSeconds)
                )
                health.analysis = fallback.hasAnyMetric ? fallback : nil
            }
            historyStore?.record(health: health, calendar: snapshot.calendar)
            let rendered = ManagedNoteRenderer.render(
                health,
                settings: settings,
                calendar: snapshot.calendar
            )

            state = .writing
            let outcome = try await vault.updateManagedNote(
                relativePath: resolved.relativePath,
                yamlInterior: settings.frontmatterEnabled ? rendered.yamlInterior : nil,
                bodyInterior: rendered.bodyInterior
            )
            state = .succeeded(
                relativePath: outcome.relativePath,
                exportedAt: snapshot.generatedAt,
                warnings: health.warnings
            )
        } catch {
            state = .failed(message: error.localizedDescription)
        }
    }
}
