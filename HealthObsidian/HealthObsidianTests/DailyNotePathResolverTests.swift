//
//  DailyNotePathResolverTests.swift
//  HealthObsidianTests
//

import Foundation
import Testing
@testable import HealthObsidian

struct DailyNotePathResolverTests {
    @Test func expandsDefaultTemplatesWithCalendarDateParts() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "Asia/Shanghai"))
        let date = try #require(calendar.date(from: DateComponents(year: 2026, month: 8, day: 31)))
        let resolved = try DailyNotePathResolver.resolve(
            directoryTemplate: NoteWriteSettings.defaultDirectoryTemplate,
            fileNameTemplate: NoteWriteSettings.defaultFileNameTemplate,
            date: date,
            calendar: calendar
        )
        #expect(resolved.relativePath == "Daily/2026/08/2026-08-31.md")
        #expect(resolved.directoryRelativePath == "Daily/2026/08")
        #expect(resolved.fileName == "2026-08-31.md")
    }

    @Test func crossesYearAndMonthBoundaries() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "Asia/Shanghai"))
        let newYear = try #require(calendar.date(from: DateComponents(year: 2027, month: 1, day: 1)))
        let resolved = try DailyNotePathResolver.resolve(
            directoryTemplate: "Daily/{yyyy}/{MM}",
            fileNameTemplate: "{yyyy}-{MM}-{dd}.md",
            date: newYear,
            calendar: calendar
        )
        #expect(resolved.relativePath == "Daily/2027/01/2027-01-01.md")
    }

    @Test func sameInstantUsesCalendarTimeZoneNotDeviceLanguage() throws {
        let instant = try #require(ISO8601DateFormatter().date(from: "2026-08-31T00:30:00+08:00"))
        var shanghai = Calendar(identifier: .gregorian)
        shanghai.timeZone = try #require(TimeZone(identifier: "Asia/Shanghai"))
        shanghai.locale = Locale(identifier: "en_US")
        var newYork = Calendar(identifier: .gregorian)
        newYork.timeZone = try #require(TimeZone(identifier: "America/New_York"))
        newYork.locale = Locale(identifier: "zh_CN")

        let east = try DailyNotePathResolver.resolve(
            directoryTemplate: "Daily/{yyyy}/{MM}",
            fileNameTemplate: "{yyyy}-{MM}-{dd}.md",
            date: instant,
            calendar: shanghai
        )
        let west = try DailyNotePathResolver.resolve(
            directoryTemplate: "Daily/{yyyy}/{MM}",
            fileNameTemplate: "{yyyy}-{MM}-{dd}.md",
            date: instant,
            calendar: newYork
        )
        #expect(east.relativePath == "Daily/2026/08/2026-08-31.md")
        #expect(west.relativePath == "Daily/2026/08/2026-08-30.md")
        #expect(!east.relativePath.contains("Aug"))
        #expect(!west.relativePath.contains("八月"))
    }

    @Test func rejectsAbsoluteEmptyDotDotAndSlashFilenames() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        let date = Date(timeIntervalSince1970: 1_788_163_200)

        #expect(throws: NoteWriteError.self) {
            try DailyNotePathResolver.resolve(
                directoryTemplate: "/tmp/{yyyy}",
                fileNameTemplate: "{yyyy}-{MM}-{dd}.md",
                date: date,
                calendar: calendar
            )
        }
        #expect(throws: NoteWriteError.self) {
            try DailyNotePathResolver.resolve(
                directoryTemplate: "Daily/{yyyy}/../secret",
                fileNameTemplate: "{yyyy}-{MM}-{dd}.md",
                date: date,
                calendar: calendar
            )
        }
        #expect(throws: NoteWriteError.self) {
            try DailyNotePathResolver.resolve(
                directoryTemplate: "Daily/{yyyy}//{MM}",
                fileNameTemplate: "{yyyy}-{MM}-{dd}.md",
                date: date,
                calendar: calendar
            )
        }
        #expect(throws: NoteWriteError.self) {
            try DailyNotePathResolver.resolve(
                directoryTemplate: "Daily/{yyyy}",
                fileNameTemplate: "../{dd}.md",
                date: date,
                calendar: calendar
            )
        }
        #expect(throws: NoteWriteError.self) {
            try DailyNotePathResolver.resolve(
                directoryTemplate: "Daily/{yyyy}",
                fileNameTemplate: "{yyyy}/{MM}.md",
                date: date,
                calendar: calendar
            )
        }
        #expect(throws: NoteWriteError.self) {
            try DailyNotePathResolver.validatedRelativePath("../outside.md")
        }
        #expect(throws: NoteWriteError.self) {
            try DailyNotePathResolver.validatedRelativePath("/etc/passwd")
        }
    }

    @Test func rejectsTrailingSlashConsecutiveSlashesAndStrayBraces() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        let date = Date(timeIntervalSince1970: 1_788_163_200)

        #expect(throws: NoteWriteError.self) {
            try DailyNotePathResolver.resolve(
                directoryTemplate: "Daily/",
                fileNameTemplate: "{yyyy}-{MM}-{dd}.md",
                date: date,
                calendar: calendar
            )
        }
        #expect(throws: NoteWriteError.self) {
            try DailyNotePathResolver.resolve(
                directoryTemplate: "Daily/{yyyy}/{MM}/",
                fileNameTemplate: "{yyyy}-{MM}-{dd}.md",
                date: date,
                calendar: calendar
            )
        }
        #expect(throws: NoteWriteError.self) {
            try DailyNotePathResolver.resolve(
                directoryTemplate: "Daily//{yyyy}",
                fileNameTemplate: "{yyyy}-{MM}-{dd}.md",
                date: date,
                calendar: calendar
            )
        }
        #expect(throws: NoteWriteError.self) {
            try DailyNotePathResolver.resolve(
                directoryTemplate: "Daily/{yyyy}}",
                fileNameTemplate: "{yyyy}-{MM}-{dd}.md",
                date: date,
                calendar: calendar
            )
        }
        #expect(throws: NoteWriteError.self) {
            try DailyNotePathResolver.resolve(
                directoryTemplate: "}Daily/{yyyy}",
                fileNameTemplate: "{yyyy}-{MM}-{dd}.md",
                date: date,
                calendar: calendar
            )
        }
        #expect(throws: NoteWriteError.self) {
            try DailyNotePathResolver.resolve(
                directoryTemplate: "Daily/{yyyy}",
                fileNameTemplate: "{yyyy}-{MM}-{dd}}.md",
                date: date,
                calendar: calendar
            )
        }
        #expect(throws: NoteWriteError.self) {
            try DailyNotePathResolver.validatedRelativePath("Daily/2026/08/")
        }
        #expect(throws: NoteWriteError.self) {
            try DailyNotePathResolver.validatedRelativePath("Daily//2026-08-31.md")
        }
    }

    @Test func rejectsUnknownAndUnclosedPathTokens() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        let date = Date(timeIntervalSince1970: 0)
        #expect(throws: NoteWriteError.self) {
            try DailyNotePathResolver.resolve(
                directoryTemplate: "Daily/{year}",
                fileNameTemplate: "{yyyy}-{MM}-{dd}.md",
                date: date,
                calendar: calendar
            )
        }
        #expect(throws: NoteWriteError.self) {
            try DailyNotePathResolver.resolve(
                directoryTemplate: "Daily/{yyyy",
                fileNameTemplate: "{yyyy}-{MM}-{dd}.md",
                date: date,
                calendar: calendar
            )
        }
    }

    @Test func absoluteURLRejectsEscapingRoot() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("vault-root", isDirectory: true)
        let escaped = DailyNoteResolvedPath(
            relativePath: "Daily/2026/08/2026-08-31.md",
            directoryRelativePath: "Daily/2026/08",
            fileName: "2026-08-31.md",
            components: ["..", "outside.md"]
        )
        #expect(throws: NoteWriteError.pathEscapesRoot) {
            try DailyNotePathResolver.absoluteURL(root: root, relativePath: escaped)
        }
    }

    @Test func absoluteURLRejectsExistingSymlinkEscape() throws {
        let parent = FileManager.default.temporaryDirectory
            .appendingPathComponent("HealthObsidianPathSymlink-\(UUID().uuidString)", isDirectory: true)
        let root = parent.appendingPathComponent("vault", isDirectory: true)
        let outside = parent.appendingPathComponent("outside", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: outside, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: parent) }

        try FileManager.default.createSymbolicLink(
            at: root.appendingPathComponent("Daily", isDirectory: true),
            withDestinationURL: outside
        )
        let resolved = try DailyNotePathResolver.validatedRelativePath("Daily/2026-08-31.md")
        #expect(throws: NoteWriteError.pathEscapesRoot) {
            try DailyNotePathResolver.absoluteURL(root: root, relativePath: resolved)
        }
    }
}
