//
//  HealthDateRange.swift
//  HealthObsidian
//

import Foundation

nonisolated enum HealthDateRange {
    static func yesterday(calendar: Calendar, now: Date) -> DateInterval? {
        activityWindow(forReportDate: calendar.startOfDay(for: now), calendar: calendar)
    }

    static func activityWindow(forReportDate reportDate: Date, calendar: Calendar) -> DateInterval? {
        let reportStart = calendar.startOfDay(for: reportDate)

        guard let activityStart = calendar.date(byAdding: .day, value: -1, to: reportStart) else {
            return nil
        }

        return DateInterval(start: activityStart, end: reportStart)
    }

    static func sleepWindow(calendar: Calendar, now: Date) -> DateInterval? {
        sleepWindow(forReportDate: calendar.startOfDay(for: now), calendar: calendar)
    }

    static func sleepWindow(forReportDate reportDate: Date, calendar: Calendar) -> DateInterval? {
        let reportStart = calendar.startOfDay(for: reportDate)
        guard let previousStart = calendar.date(byAdding: .day, value: -1, to: reportStart) else {
            return nil
        }

        var startComponents = calendar.dateComponents([.year, .month, .day], from: previousStart)
        startComponents.hour = 18
        startComponents.minute = 0
        startComponents.second = 0

        var endComponents = calendar.dateComponents([.year, .month, .day], from: reportStart)
        endComponents.hour = 12
        endComponents.minute = 0
        endComponents.second = 0

        guard
            let start = calendar.date(from: startComponents),
            let end = calendar.date(from: endComponents),
            end > start
        else {
            return nil
        }

        return DateInterval(start: start, end: end)
    }

    static func isFutureReportDate(_ date: Date, now: Date, calendar: Calendar) -> Bool {
        calendar.startOfDay(for: date) > calendar.startOfDay(for: now)
    }

    static func clampedReportDate(_ date: Date, now: Date, calendar: Calendar) -> Date {
        min(calendar.startOfDay(for: date), calendar.startOfDay(for: now))
    }

    static func exclusiveEndOfDay(_ date: Date, calendar: Calendar) -> Date? {
        calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: date))
    }

    static func dayStamp(_ date: Date, calendar: Calendar) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(
            format: "%04d-%02d-%02d",
            parts.year ?? 0,
            parts.month ?? 0,
            parts.day ?? 0
        )
    }
}
