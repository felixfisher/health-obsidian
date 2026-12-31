//
//  HealthAnalysisHistoryStoreTests.swift
//  HealthObsidianTests
//

import Foundation
import Testing
@testable import HealthObsidian

struct HealthAnalysisHistoryStoreTests {
    @Test @MainActor func persistsSnapshotsAndQueriesRecentWindow() throws {
        let suiteName = "HealthObsidianTests.AnalysisHistory.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defaults.removePersistentDomain(forName: suiteName)
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let calendar = try NoteWriteTestSupport.shanghaiCalendar()
        let store = HealthAnalysisHistoryStore(defaults: defaults)
        store.sleepTargetHours = 8.0

        let day1 = try #require(calendar.date(from: DateComponents(year: 2026, month: 8, day: 29)))
        let day2 = try #require(calendar.date(from: DateComponents(year: 2026, month: 8, day: 31)))

        var h1 = DailyHealth(reportDate: day1, activityDate: day1, steps: 8_000, generatedAt: day1)
        h1.heart.hrvMs = 60
        h1.analysis = HealthAnalyticsEngine.analyze(health: h1)

        var h2 = DailyHealth(reportDate: day2, activityDate: day2, steps: 11_000, generatedAt: day2)
        h2.heart.hrvMs = 68
        h2.analysis = HealthAnalyticsEngine.analyze(health: h2)

        store.record(health: h1, calendar: calendar)
        store.record(health: h2, calendar: calendar)

        let restored = HealthAnalysisHistoryStore(defaults: defaults)
        #expect(restored.sleepTargetHours == 8.0)

        let recent = restored.recentSnapshots(endingAt: day2, days: 7, calendar: calendar)
        #expect(recent.map(\.dayKey) == ["2026-08-29", "2026-08-31"])
    }
}
