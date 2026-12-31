//
//  MetricNormalizerTests.swift
//  HealthObsidianTests
//

import Foundation
import Testing
@testable import HealthObsidian

struct MetricNormalizerTests {
    @Test func conversionsUseExpectedUnits() {
        #expect(HealthValueNormalizer.metersToKilometers(8_130) == 8.13)
        #expect(HealthValueNormalizer.metersToCentimeters(0.72) == 72)
        #expect(HealthValueNormalizer.metersPerSecondToKilometersPerHour(1.25) == 4.5)
        #expect(HealthValueNormalizer.kilocalories(711.24) == 711.2)
        #expect(HealthValueNormalizer.exerciseMinutes(52.44) == 52.4)
        #expect(HealthValueNormalizer.decibels(68.44) == 68.4)
        #expect(HealthValueNormalizer.heartRateBPM(58.2) == 58.2)
        #expect(HealthValueNormalizer.hrvMilliseconds(64.56) == 64.6)
        #expect(HealthValueNormalizer.vo2Max(46.24) == 46.2)
        #expect(HealthValueNormalizer.respiratoryRate(14.24) == 14.2)
        #expect(HealthValueNormalizer.bloodOxygenPercent(fromFraction: 0.984) == 98.4)
        #expect(HealthValueNormalizer.weightKilograms(70.123) == 70.12)
        #expect(HealthValueNormalizer.intCount(from: 12.4) == 12)
    }

    @Test func invalidValuesBecomeNil() {
        #expect(HealthValueNormalizer.metersToKilometers(-1) == nil)
        #expect(HealthValueNormalizer.exerciseMinutes(1_500) == nil)
        #expect(HealthValueNormalizer.heartRateBPM(0) == nil)
        #expect(HealthValueNormalizer.hrvMilliseconds(0) == nil)
        #expect(HealthValueNormalizer.hrvMilliseconds(600) == nil)
        #expect(HealthValueNormalizer.vo2Max(0) == nil)
        #expect(HealthValueNormalizer.vo2Max(150) == nil)
        #expect(HealthValueNormalizer.respiratoryRate(0) == nil)
        #expect(HealthValueNormalizer.bloodOxygenPercent(fromFraction: 0.2) == nil)
        #expect(HealthValueNormalizer.bloodOxygenPercent(fromFraction: 1.5) == nil)
        #expect(HealthValueNormalizer.heartRateBPM(.nan) == nil)
        #expect(HealthValueNormalizer.heartRateBPM(.infinity) == nil)
        #expect(HealthValueNormalizer.weightKilograms(0) == nil)
        #expect(HealthValueNormalizer.weightKilograms(-3) == nil)
        #expect(HealthValueNormalizer.intCount(from: Double(Int.max)) == nil)
        #expect(HealthValueNormalizer.nonNegativeFinite(.nan) == nil)
        #expect(HealthValueNormalizer.rounded(.greatestFiniteMagnitude, scale: 3) == nil)
        #expect(HealthValueNormalizer.metersToCentimeters(.greatestFiniteMagnitude) == nil)
        #expect(HealthValueNormalizer.metersPerSecondToKilometersPerHour(.greatestFiniteMagnitude) == nil)
        #expect(HealthValueNormalizer.kilocalories(.greatestFiniteMagnitude) == nil)
        if let km = HealthValueNormalizer.metersToKilometers(.greatestFiniteMagnitude) {
            #expect(km.isFinite)
        }
        #expect(HealthValueNormalizer.intDurationSeconds(.nan) == nil)
        #expect(HealthValueNormalizer.intDurationSeconds(.infinity) == nil)
        #expect(HealthValueNormalizer.intDurationSeconds(-8) == nil)
        #expect(HealthValueNormalizer.intDurationSeconds(.greatestFiniteMagnitude) == nil)
        #expect(HealthValueNormalizer.hoursMinutes(.nan) == "No data")
        #expect(HealthValueNormalizer.hoursMinutes(.infinity) == "No data")
        #expect(HealthValueNormalizer.hoursMinutes(-1) == "No data")
        #expect(HealthValueNormalizer.hoursMinutes(.greatestFiniteMagnitude) == "No data")
        #expect(HealthValueNormalizer.hoursMinutes(90) == "1m")
        #expect(HealthValueNormalizer.hoursMinutes(5_400) == "1h 30m")
    }

    @Test func snapshotUsesOneNowForActivityAndSleep() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "Asia/Shanghai"))
        let now = try #require(calendar.date(from: DateComponents(
            year: 2026,
            month: 8,
            day: 29,
            hour: 9,
            minute: 30
        )))

        let snapshot = try #require(HealthTimeSnapshot.make(now: now, calendar: calendar))
        #expect(snapshot.now == now)
        #expect(snapshot.generatedAt == now)
        #expect(snapshot.weightQueryEnd == now)
        #expect(HealthDateRange.dayStamp(snapshot.reportDate, calendar: calendar) == "2026-08-29")
        #expect(HealthDateRange.dayStamp(snapshot.activityDate, calendar: calendar) == "2026-08-28")
        #expect(calendar.component(.hour, from: snapshot.activityInterval.start) == 0)
        #expect(calendar.component(.hour, from: snapshot.activityInterval.end) == 0)
        #expect(calendar.component(.hour, from: snapshot.sleepInterval.start) == 18)
        #expect(calendar.component(.day, from: snapshot.sleepInterval.start) == 28)
        #expect(calendar.component(.hour, from: snapshot.sleepInterval.end) == 12)
        #expect(calendar.component(.day, from: snapshot.sleepInterval.end) == 29)
    }

    @Test func sleepWindowRespectsDaylightSavingTime() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "America/New_York"))
        let now = try #require(calendar.date(from: DateComponents(
            year: 2026,
            month: 3,
            day: 9,
            hour: 9
        )))
        let window = try #require(HealthDateRange.sleepWindow(calendar: calendar, now: now))
        #expect(calendar.component(.hour, from: window.start) == 18)
        #expect(calendar.component(.hour, from: window.end) == 12)
        #expect(calendar.component(.day, from: window.start) == 8)
        #expect(calendar.component(.day, from: window.end) == 9)
    }
}
