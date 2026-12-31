//
//  YAMLQuotedStringTests.swift
//  HealthObsidianTests
//

import Foundation
import Testing
@testable import HealthObsidian

struct YAMLQuotedStringTests {
    @Test func quoteEscapesBackslashQuoteAndWhitespace() {
        #expect(YAMLQuotedString.quote("plain") == "\"plain\"")
        #expect(YAMLQuotedString.quote("heart_rate: 查询失败") == "\"heart_rate: 查询失败\"")
        #expect(YAMLQuotedString.quote("say \"hi\"") == "\"say \\\"hi\\\"\"")
        #expect(YAMLQuotedString.quote("a\\b") == "\"a\\\\b\"")
        #expect(YAMLQuotedString.quote("line1\nline2") == "\"line1\\nline2\"")
        #expect(YAMLQuotedString.quote("a\rb\tc") == "\"a\\rb\\tc\"")
        #expect(!YAMLQuotedString.quote("a\nb").contains("\n"))
    }

    @Test func decimalUsesPOSIXPointNotComma() throws {
        let text = try #require(YAMLQuotedString.decimal(8.13))
        #expect(text == "8.13")
        #expect(text.contains("."))
        #expect(!text.contains(","))
        #expect(YAMLQuotedString.decimal(72) == "72")
        #expect(YAMLQuotedString.decimal(711.2) == "711.2")
    }

    @Test func decimalRejectsInvalidNumbersWithoutFakingZero() {
        #expect(YAMLQuotedString.decimal(.nan) == nil)
        #expect(YAMLQuotedString.decimal(.infinity) == nil)
        #expect(YAMLQuotedString.decimal(-1) == nil)
        #expect(YAMLQuotedString.decimal(-0.01) == nil)

        let huge = YAMLQuotedString.decimal(.greatestFiniteMagnitude)
        #expect(huge != "0")
        if let huge {
            #expect(!huge.lowercased().contains("nan"))
            #expect(!huge.lowercased().contains("inf"))
            #expect(!huge.contains(","))
        }
    }

    @Test func markdownQuotesUnsafeYAMLStringsOnOneLine() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "Asia/Shanghai"))
        let reportDate = try #require(calendar.date(from: DateComponents(year: 2026, month: 8, day: 29)))
        let activityDate = try #require(calendar.date(from: DateComponents(year: 2026, month: 8, day: 28)))

        let markdown = DailyHealthMarkdown.make(
            DailyHealth(
                reportDate: reportDate,
                activityDate: activityDate,
                generatedAt: reportDate,
                source: "Health: \"App\"\\beta",
                sleep: SleepSummary(
                    sleepStart: nil,
                    sleepEnd: nil,
                    totalSleepSeconds: 60,
                    coreSeconds: 60,
                    deepSeconds: 0,
                    remSeconds: 0,
                    awakeSeconds: 0,
                    unspecifiedSeconds: 0,
                    sourceLabel: "Watch: \"Ultra\"\n---"
                ),
                warnings: [
                    "heart_rate: 查询失败",
                    "sleep: line1\nline2"
                ]
            ),
            calendar: calendar,
            locale: Locale(identifier: "en_US")
        )

        let yamlLines = frontmatterLines(markdown)
        #expect(yamlLines.contains("source: \"Health: \\\"App\\\"\\\\beta\""))
        #expect(yamlLines.contains("sleep_source: \"Watch: \\\"Ultra\\\"\\n---\""))
        #expect(yamlLines.contains("  - \"heart_rate: 查询失败\""))
        #expect(yamlLines.contains("  - \"sleep: line1\\nline2\""))
        #expect(yamlLines.allSatisfy { !$0.contains("\n") })
        #expect(!yamlLines.contains { $0 == "---" })
        #expect(yamlLines.contains { $0.hasPrefix("sleep_source: \"") })
    }

    @Test func markdownOmitsInvalidDurationsAndMetricsWithoutCrashing() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "Asia/Shanghai"))
        let reportDate = try #require(calendar.date(from: DateComponents(year: 2026, month: 8, day: 29)))
        let activityDate = try #require(calendar.date(from: DateComponents(year: 2026, month: 8, day: 28)))

        let markdown = DailyHealthMarkdown.make(
            DailyHealth(
                reportDate: reportDate,
                activityDate: activityDate,
                generatedAt: reportDate,
                activity: ActivitySummary(
                    steps: 12,
                    walkingRunningDistanceKm: .nan,
                    restingEnergyKcal: .infinity,
                    flightsClimbed: 3
                ),
                mobility: MobilitySummary(
                    walkingStepLengthCm: -8,
                    walkingSpeedKmh: .infinity
                ),
                sleep: SleepSummary(
                    sleepStart: nil,
                    sleepEnd: nil,
                    totalSleepSeconds: .greatestFiniteMagnitude,
                    coreSeconds: .nan,
                    deepSeconds: .infinity,
                    remSeconds: -4,
                    awakeSeconds: 5_400,
                    unspecifiedSeconds: nil,
                    sourceLabel: "Watch"
                )
            ),
            calendar: calendar,
            locale: Locale(identifier: "en_US")
        )

        let yamlLines = frontmatterLines(markdown)
        #expect(yamlLines.contains("walking_running_distance_km:"))
        #expect(!yamlLines.contains(where: { $0.hasPrefix("walking_running_distance_km: ") }))
        #expect(yamlLines.contains("resting_energy_kcal:"))
        #expect(!yamlLines.contains(where: { $0.hasPrefix("resting_energy_kcal: ") }))
        #expect(yamlLines.contains("walking_step_length_cm:"))
        #expect(!yamlLines.contains(where: { $0.hasPrefix("walking_step_length_cm: ") }))
        #expect(yamlLines.contains("sleep_total_seconds:"))
        #expect(!yamlLines.contains(where: { $0.hasPrefix("sleep_total_seconds: ") }))
        #expect(yamlLines.contains("sleep_core_seconds:"))
        #expect(!yamlLines.contains(where: { $0.hasPrefix("sleep_core_seconds: ") }))
        #expect(yamlLines.contains("sleep_awake_seconds: 5400"))
        #expect(!yamlLines.contains(where: { $0.hasPrefix("walking_speed_kmh: ") }))
        #expect(markdown.contains("- Walking + Running Distance: No data"))
        #expect(markdown.contains("- Resting Energy: No data"))
        #expect(markdown.contains("- Total: No data"))
        #expect(markdown.contains("- Core: No data"))
        #expect(markdown.contains("- REM: No data"))
        #expect(markdown.contains("- Awake: 1h 30m"))
        #expect(!markdown.contains("sleep_total_seconds: 0"))
        #expect(!yamlLines.contains("walking_running_distance_km: 0"))
    }

    @Test func missingSleepSourceStaysEmptyScalar() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "Asia/Shanghai"))
        let reportDate = try #require(calendar.date(from: DateComponents(year: 2026, month: 8, day: 29)))
        let activityDate = try #require(calendar.date(from: DateComponents(year: 2026, month: 8, day: 28)))

        let markdown = DailyHealthMarkdown.make(
            DailyHealth(
                reportDate: reportDate,
                activityDate: activityDate,
                steps: 1,
                generatedAt: reportDate
            ),
            calendar: calendar,
            locale: Locale(identifier: "en_US")
        )
        let yamlLines = frontmatterLines(markdown)
        #expect(yamlLines.contains("sleep_source:"))
        #expect(!yamlLines.contains(where: { $0.hasPrefix("sleep_source: \"") }))
        #expect(yamlLines.contains("warnings:"))
        #expect(!yamlLines.contains(where: { $0.hasPrefix("  - ") }))
    }

    private func frontmatterLines(_ markdown: String) -> [String] {
        let lines = markdown.components(separatedBy: "\n")
        guard lines.first == "---" else {
            return []
        }
        var yaml: [String] = []
        for line in lines.dropFirst() {
            if line == "---" {
                break
            }
            yaml.append(line)
        }
        return yaml
    }
}
