//
//  ChineseDateFormatter.swift
//  HealthObsidian
//

import Foundation

nonisolated enum ChineseDateFormatter {
    private static let locale = Locale(identifier: "zh_CN")

    static func longDate(
        _ date: Date,
        timeZone: TimeZone = .autoupdatingCurrent
    ) -> String {
        formatted(date, date: .long, time: .omitted, timeZone: timeZone)
    }

    static func dateTime(
        _ date: Date,
        timeZone: TimeZone = .autoupdatingCurrent
    ) -> String {
        formatted(date, date: .long, time: .shortened, timeZone: timeZone)
    }

    static func yamlTimestamp(
        _ date: Date,
        timeZone: TimeZone = .autoupdatingCurrent
    ) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        formatter.timeZone = timeZone
        return formatter.string(from: date)
    }

    private static func formatted(
        _ date: Date,
        date dateStyle: Date.FormatStyle.DateStyle,
        time timeStyle: Date.FormatStyle.TimeStyle,
        timeZone: TimeZone
    ) -> String {
        var style = Date.FormatStyle(date: dateStyle, time: timeStyle)
            .locale(locale)
        style.timeZone = timeZone
        return date.formatted(style)
    }
}
