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

    @Test func selectedHistoricalDateUsesCalendarWindowsNotFixedDayLength() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "America/New_York"))

        let reportDate = try #require(calendar.date(from: DateComponents(
            year: 2026,
            month: 3,
            day: 9
        )))
        let now = try #require(calendar.date(from: DateComponents(
            year: 2026,
            month: 3,
            day: 15,
            hour: 10
        )))

        let snapshot = try #require(HealthTimeSnapshot.make(
            reportDate: reportDate,
            now: now,
            calendar: calendar
        ))
        let activity = try #require(HealthDateRange.activityWindow(
            forReportDate: reportDate,
            calendar: calendar
        ))
        let sleep = try #require(HealthDateRange.sleepWindow(
            forReportDate: reportDate,
            calendar: calendar
        ))

        #expect(activity.duration == 23 * 60 * 60)
        #expect(snapshot.activityInterval == activity)
        #expect(snapshot.sleepInterval == sleep)
        #expect(snapshot.generatedAt == now)
        #expect(snapshot.weightQueryEnd == HealthDateRange.exclusiveEndOfDay(reportDate, calendar: calendar))
        #expect(HealthDateRange.dayStamp(snapshot.reportDate, calendar: calendar) == "2026-03-09")
        #expect(HealthDateRange.dayStamp(snapshot.activityDate, calendar: calendar) == "2026-03-08")
        #expect(calendar.component(.hour, from: sleep.start) == 18)
        #expect(calendar.component(.day, from: sleep.start) == 8)
        #expect(calendar.component(.hour, from: sleep.end) == 12)
        #expect(calendar.component(.day, from: sleep.end) == 9)
        #expect(activity.duration != 24 * 60 * 60)
    }

    @Test func fallDaylightSavingHistoricalWindowIsTwentyFiveHours() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "America/New_York"))
        let reportDate = try #require(calendar.date(from: DateComponents(
            year: 2026,
            month: 11,
            day: 2
        )))
        let now = try #require(calendar.date(from: DateComponents(
            year: 2026,
            month: 11,
            day: 8,
            hour: 9
        )))
        let snapshot = try #require(HealthTimeSnapshot.make(
            reportDate: reportDate,
            now: now,
            calendar: calendar
        ))
        #expect(snapshot.activityInterval.duration == 25 * 60 * 60)
        #expect(HealthDateRange.dayStamp(snapshot.activityDate, calendar: calendar) == "2026-11-01")
        #expect(calendar.component(.hour, from: snapshot.activityInterval.start) == 0)
        #expect(calendar.component(.hour, from: snapshot.activityInterval.end) == 0)
    }

    @Test func futureReportDateIsRejectedBySnapshot() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "Asia/Shanghai"))
        let now = try #require(calendar.date(from: DateComponents(
            year: 2026,
            month: 8,
            day: 31,
            hour: 10
        )))
        let future = try #require(calendar.date(from: DateComponents(
            year: 2026,
            month: 9,
            day: 1
        )))

        #expect(HealthDateRange.isFutureReportDate(future, now: now, calendar: calendar))
        #expect(HealthTimeSnapshot.make(reportDate: future, now: now, calendar: calendar) == nil)
        #expect(HealthDateRange.clampedReportDate(future, now: now, calendar: calendar) == calendar.startOfDay(for: now))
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
