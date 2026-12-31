//
//  DailyCheckInTests.swift
//  HealthObsidianTests
//

import Foundation
import Testing
@testable import HealthObsidian

struct DailyCheckInTests {
    @Test func shanghaiDateKeyUsesLocalCalendarNotUTC() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "Asia/Shanghai"))

        let date = try #require(calendar.date(from: DateComponents(
            year: 2026,
            month: 8,
            day: 31,
            hour: 0,
            minute: 30
        )))

        #expect(DailyCheckIn.dayKey(for: date, calendar: calendar) == "2026-08-31")

        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(secondsFromGMT: 0) ?? .gmt
        #expect(DailyCheckIn.dayKey(for: date, calendar: utc) == "2026-08-30")
    }

    @Test @MainActor func storeSavesReadsAndOverwritesIsolatedDates() throws {
        let suiteName = "HealthObsidianTests.DailyCheckInStore.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defaults.removePersistentDomain(forName: suiteName)
        defer { defaults.removePersistentDomain(forName: suiteName) }

        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "Asia/Shanghai"))
        let august31 = try #require(calendar.date(from: DateComponents(year: 2026, month: 8, day: 31)))
        let september1 = try #require(calendar.date(from: DateComponents(year: 2026, month: 9, day: 1)))

        let store = DailyCheckInStore(defaults: defaults, calendar: calendar)
        try store.save(
            DailyCheckIn(
                dayKey: DailyCheckIn.dayKey(for: august31, calendar: calendar),
                energyLevel: 3,
                mood: .average,
                coffeeCups: 1,
                dailyNote: "  第一天  "
            ),
            for: august31,
            calendar: calendar
        )
        try store.save(
            DailyCheckIn(
                dayKey: "placeholder",
                alcohol: .yes,
                coffeeCups: 0
            ),
            for: september1,
            calendar: calendar
        )

        let first = try #require(store.checkIn(for: august31, calendar: calendar))
        #expect(first.dayKey == "2026-08-31")
        #expect(first.energyLevel == 3)
        #expect(first.mood == .average)
        #expect(first.dailyNote == "第一天")

        try store.save(
            DailyCheckIn(
                dayKey: "2026-08-31",
                energyLevel: 5,
                mood: .excellent,
                dailyNote: "覆盖"
            )
        )

        let restored = DailyCheckInStore(defaults: defaults, calendar: calendar)
        let overwritten = try #require(restored.checkIn(for: august31, calendar: calendar))
        #expect(overwritten.energyLevel == 5)
        #expect(overwritten.mood == .excellent)
        #expect(overwritten.dailyNote == "覆盖")
        #expect(overwritten.coffeeCups == nil)

        let otherDay = try #require(restored.checkIn(for: september1, calendar: calendar))
        #expect(otherDay.dayKey == "2026-09-01")
        #expect(otherDay.alcohol == .yes)
        #expect(otherDay.coffeeCups == 0)
        #expect(otherDay.energyLevel == nil)
    }

    @Test func missingCheckInLeavesYAMLEmptyAndBodySaysNoData() throws {
        let markdown = try makeMarkdown(checkIn: nil)
        let yaml = frontmatterLines(markdown)

        #expect(yaml.contains("energy_level:"))
        #expect(!yaml.contains(where: { $0.hasPrefix("energy_level: ") }))
        #expect(yaml.contains("mood:"))
        #expect(!yaml.contains(where: { $0.hasPrefix("mood: ") }))
        #expect(yaml.contains("discomfort:"))
        #expect(!yaml.contains(where: { $0.hasPrefix("discomfort: ") }))
        #expect(yaml.contains("discomfort_note:"))
        #expect(!yaml.contains(where: { $0.hasPrefix("discomfort_note: ") }))
        #expect(yaml.contains("alcohol:"))
        #expect(!yaml.contains(where: { $0.hasPrefix("alcohol: ") }))
        #expect(yaml.contains("coffee_cups:"))
        #expect(!yaml.contains(where: { $0.hasPrefix("coffee_cups: ") }))
        #expect(yaml.contains("exercise_feeling:"))
        #expect(!yaml.contains(where: { $0.hasPrefix("exercise_feeling: ") }))
        #expect(yaml.contains("daily_note:"))
        #expect(!yaml.contains(where: { $0.hasPrefix("daily_note: ") }))
        #expect(!markdown.contains("energy_level: 0"))
        #expect(!markdown.contains("coffee_cups: 0"))
        #expect(!markdown.contains("alcohol: false"))
        #expect(!markdown.contains("alcohol: true"))
        #expect(markdown.contains("## Body Check-in"))
        #expect(markdown.contains("- Energy: No data"))
        #expect(markdown.contains("- Mood: No data"))
        #expect(!markdown.contains("- Check-in: No data"))
        #expect(markdown.contains("## Body"))
        #expect(markdown.contains("- Weight: No data"))
    }

    @Test func completeCheckInWritesYAMLAndBodyWithoutBreakingQuotes() throws {
        let checkIn = DailyCheckIn(
            dayKey: "2026-08-31",
            energyLevel: 4,
            mood: .good,
            discomfort: .present,
            discomfortNote: "左膝: \"酸\"\n还有一点",
            alcohol: .no,
            coffeeCups: 2,
            exerciseFeeling: .average,
            dailyNote: "备注: 含冒号、引号 \"hi\" 和换行\n第二行"
        )
        let markdown = try makeMarkdown(checkIn: checkIn)
        let yaml = frontmatterLines(markdown)

        #expect(yaml.contains("energy_level: 4"))
        #expect(yaml.contains("mood: \"good\""))
        #expect(yaml.contains("discomfort: \"present\""))
        #expect(yaml.contains("discomfort_note: \"左膝: \\\"酸\\\"\\n还有一点\""))
        #expect(yaml.contains("alcohol: \"no\""))
        #expect(yaml.contains("coffee_cups: 2"))
        #expect(yaml.contains("exercise_feeling: \"average\""))
        #expect(yaml.contains("daily_note: \"备注: 含冒号、引号 \\\"hi\\\" 和换行\\n第二行\""))
        #expect(yaml.contains { $0.hasPrefix("daily_note: \"") })
        #expect(!yaml.contains("---"))
        #expect(yaml.allSatisfy { !$0.contains("\n") })

        #expect(markdown.contains("## Body Check-in"))
        #expect(markdown.contains("- Energy: 4"))
        #expect(markdown.contains("- Mood: Good"))
        #expect(markdown.contains("- Discomfort: Present"))
        #expect(markdown.contains("- Discomfort note: 左膝: \"酸\" 还有一点"))
        #expect(markdown.contains("- Alcohol: No"))
        #expect(markdown.contains("- Coffee: 2 cups"))
        #expect(markdown.contains("- Exercise feeling: Average"))
        #expect(markdown.contains("- Note: 备注: 含冒号、引号 \"hi\" 和换行 第二行"))
        #expect(markdown.contains("## Body"))
        #expect(!markdown.contains("- Check-in: No data"))
    }

    @Test func recordedZeroCoffeeIsKeptAndUnrecordedEnergyStaysEmpty() throws {
        let markdown = try makeMarkdown(
            checkIn: DailyCheckIn(
                dayKey: "2026-08-31",
                energyLevel: nil,
                alcohol: .yes,
                coffeeCups: 0,
                exerciseFeeling: .noExercise
            )
        )
        let yaml = frontmatterLines(markdown)
        #expect(yaml.contains("coffee_cups: 0"))
        #expect(yaml.contains("alcohol: \"yes\""))
        #expect(yaml.contains("exercise_feeling: \"no_exercise\""))
        #expect(yaml.contains("energy_level:"))
        #expect(!yaml.contains(where: { $0.hasPrefix("energy_level: ") }))
        #expect(markdown.contains("- Coffee: 0 cups"))
        #expect(markdown.contains("- Energy: No data"))
        #expect(markdown.contains("- Exercise feeling: No exercise"))
        #expect(!markdown.contains("- Check-in: No data"))
    }

    private func makeMarkdown(checkIn: DailyCheckIn?) throws -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "Asia/Shanghai"))
        let reportDate = try #require(calendar.date(from: DateComponents(year: 2026, month: 8, day: 31)))
        let activityDate = try #require(calendar.date(from: DateComponents(year: 2026, month: 8, day: 30)))
        return DailyHealthMarkdown.make(
            DailyHealth(
                reportDate: reportDate,
                activityDate: activityDate,
                generatedAt: reportDate,
                checkIn: checkIn
            ),
            calendar: calendar,
            locale: Locale(identifier: "en_US")
        )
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
