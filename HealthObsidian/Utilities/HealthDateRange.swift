//
//  HealthDateRange.swift
//  HealthObsidian
//

import Foundation

nonisolated enum HealthDateRange {
    static func yesterday(calendar: Calendar, now: Date) -> DateInterval? {
        let todayStart = calendar.startOfDay(for: now)

        guard let yesterdayStart = calendar.date(byAdding: .day, value: -1, to: todayStart) else {
            return nil
        }

        return DateInterval(start: yesterdayStart, end: todayStart)
    }

    static func sleepWindow(calendar: Calendar, now: Date) -> DateInterval? {
        let todayStart = calendar.startOfDay(for: now)
        guard let yesterdayStart = calendar.date(byAdding: .day, value: -1, to: todayStart) else {
            return nil
        }

        var startComponents = calendar.dateComponents([.year, .month, .day], from: yesterdayStart)
        startComponents.hour = 18
        startComponents.minute = 0
        startComponents.second = 0

        var endComponents = calendar.dateComponents([.year, .month, .day], from: todayStart)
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
