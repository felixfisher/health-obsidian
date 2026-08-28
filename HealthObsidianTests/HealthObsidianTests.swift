//
//  HealthObsidianTests.swift
//  HealthObsidianTests
//
//  Created by felix on 2026/8/28.
//

import Testing
import Foundation
@testable import HealthObsidian

struct HealthObsidianTests {

    @Test func yesterdayUsesLocalCalendarDayBoundaries() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "Asia/Shanghai"))

        let now = try #require(calendar.date(from: DateComponents(
            year: 2026,
            month: 8,
            day: 29,
            hour: 9,
            minute: 30
        )))

        let interval = try #require(HealthDateRange.yesterday(calendar: calendar, now: now))
        let start = calendar.dateComponents([.year, .month, .day, .hour], from: interval.start)
        let end = calendar.dateComponents([.year, .month, .day, .hour], from: interval.end)

        #expect(start.year == 2026)
        #expect(start.month == 8)
        #expect(start.day == 28)
        #expect(start.hour == 0)
        #expect(end.year == 2026)
        #expect(end.month == 8)
        #expect(end.day == 29)
        #expect(end.hour == 0)
    }

    @Test func yesterdayRespectsDaylightSavingTime() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "America/New_York"))

        let now = try #require(calendar.date(from: DateComponents(
            year: 2026,
            month: 3,
            day: 9,
            hour: 9
        )))

        let interval = try #require(HealthDateRange.yesterday(calendar: calendar, now: now))

        #expect(interval.duration == 23 * 60 * 60)
        #expect(calendar.component(.hour, from: interval.start) == 0)
        #expect(calendar.component(.hour, from: interval.end) == 0)
    }

    @Test func dayStampUsesLocalCalendarNotUTC() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "Asia/Shanghai"))

        let now = try #require(calendar.date(from: DateComponents(
            year: 2026,
            month: 8,
            day: 29,
            hour: 0,
            minute: 30
        )))
        let interval = try #require(HealthDateRange.yesterday(calendar: calendar, now: now))

        #expect(HealthDateRange.dayStamp(interval.start, calendar: calendar) == "2026-08-28")
        #expect(HealthDateRange.dayStamp(interval.end, calendar: calendar) == "2026-08-29")
        #expect(DailyHealthMarkdown.fileName(reportDate: interval.end, calendar: calendar) == "2026-08-29.md")
    }

    @Test func stepCountConversionRejectsUnsafeValues() {
        #expect(HealthValueNormalizer.stepCount(from: 1_234.6) == 1_235)
        #expect(HealthValueNormalizer.stepCount(from: -1) == nil)
        #expect(HealthValueNormalizer.stepCount(from: .infinity) == nil)
        #expect(HealthValueNormalizer.stepCount(from: .nan) == nil)
        #expect(HealthValueNormalizer.stepCount(from: Double(Int.max)) == nil)
        #expect(HealthValueNormalizer.stepCount(from: .greatestFiniteMagnitude) == nil)
    }

}
