//
//  HealthTimeSnapshot.swift
//  HealthObsidian
//

import Foundation

nonisolated struct HealthTimeSnapshot: Equatable, Sendable {
    var now: Date
    var calendar: Calendar
    var activityInterval: DateInterval
    var sleepInterval: DateInterval
    var reportDate: Date
    var activityDate: Date
    var weightQueryEnd: Date
    var sleepTargetSeconds: TimeInterval

    var generatedAt: Date { now }

    static func make(
        now: Date,
        calendar: Calendar,
        sleepTargetSeconds: TimeInterval = HealthBaselineContext.defaultSleepTargetSeconds
    ) -> HealthTimeSnapshot? {
        make(
            reportDate: calendar.startOfDay(for: now),
            now: now,
            calendar: calendar,
            sleepTargetSeconds: sleepTargetSeconds
        )
    }

    static func make(
        reportDate: Date,
        now: Date,
        calendar: Calendar,
        sleepTargetSeconds: TimeInterval = HealthBaselineContext.defaultSleepTargetSeconds
    ) -> HealthTimeSnapshot? {
        let reportDay = calendar.startOfDay(for: reportDate)
        let today = calendar.startOfDay(for: now)
        guard reportDay <= today else {
            return nil
        }

        guard
            let activityInterval = HealthDateRange.activityWindow(forReportDate: reportDay, calendar: calendar),
            let sleepInterval = HealthDateRange.sleepWindow(forReportDate: reportDay, calendar: calendar)
        else {
            return nil
        }

        let weightQueryEnd: Date
        if calendar.isDate(reportDay, inSameDayAs: now) {
            weightQueryEnd = now
        } else if let endOfReportDay = HealthDateRange.exclusiveEndOfDay(reportDay, calendar: calendar) {
            weightQueryEnd = endOfReportDay
        } else {
            return nil
        }

        return HealthTimeSnapshot(
            now: now,
            calendar: calendar,
            activityInterval: activityInterval,
            sleepInterval: sleepInterval,
            reportDate: reportDay,
            activityDate: activityInterval.start,
            weightQueryEnd: weightQueryEnd,
            sleepTargetSeconds: sleepTargetSeconds
        )
    }
}
