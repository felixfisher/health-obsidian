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

    var generatedAt: Date { now }

    static func make(now: Date, calendar: Calendar) -> HealthTimeSnapshot? {
        guard
            let activityInterval = HealthDateRange.yesterday(calendar: calendar, now: now),
            let sleepInterval = HealthDateRange.sleepWindow(calendar: calendar, now: now)
        else {
            return nil
        }

        return HealthTimeSnapshot(
            now: now,
            calendar: calendar,
            activityInterval: activityInterval,
            sleepInterval: sleepInterval,
            reportDate: activityInterval.end,
            activityDate: activityInterval.start
        )
    }
}
