//
//  ManagedNoteRendererTests.swift
//  HealthObsidianTests
//

import Foundation
import Testing
@testable import HealthObsidian

struct ManagedNoteRendererTests {
    @Test func missingValuesStayEmptyInYAMLAndSayNoDataInBody() throws {
        let calendar = try NoteWriteTestSupport.shanghaiCalendar()
        let reportDate = try #require(calendar.date(from: DateComponents(year: 2026, month: 8, day: 31)))
        let activityDate = try #require(calendar.date(from: DateComponents(year: 2026, month: 8, day: 30)))
        let english = ManagedNoteRenderer.render(
            DailyHealth(reportDate: reportDate, activityDate: activityDate, steps: nil, generatedAt: reportDate),
            settings: .default(language: .english),
            calendar: calendar
        )
        let yaml = english.yamlInterior.split(separator: "\n").map(String.init)
        #expect(yaml.contains("steps:"))
        #expect(!yaml.contains(where: { $0.hasPrefix("steps: ") }))
        #expect(english.bodyInterior.contains("- Steps: No data"))
        #expect(!english.bodyInterior.contains("Steps: 0"))

        let chinese = ManagedNoteRenderer.render(
            DailyHealth(reportDate: reportDate, activityDate: activityDate, steps: nil, generatedAt: reportDate),
            settings: .default(language: .chinese),
            calendar: calendar
        )
        #expect(chinese.bodyInterior.contains("- 步数: 无数据"))
        #expect(chinese.bodyInterior.contains("# 健康 · 2026-08-31"))
    }

    @Test func disabledMetricsAreOmittedFromYAMLAndBody() throws {
        let calendar = try NoteWriteTestSupport.shanghaiCalendar()
        let health = ManagedNoteRenderer.sampleHealth(calendar: calendar)
        var settings = NoteWriteSettings.default(language: .english)
        var steps = settings.metric(.steps)
        steps.enabled = false
        settings.setMetric(steps)
        var warnings = settings.metric(.warnings)
        warnings.enabled = false
        settings.setMetric(warnings)

        let rendered = ManagedNoteRenderer.render(health, settings: settings, calendar: calendar)
        #expect(!rendered.yamlInterior.contains("steps:"))
        #expect(!rendered.bodyInterior.contains("- Steps:"))
        #expect(!rendered.yamlInterior.contains("warnings:"))
        #expect(!rendered.bodyInterior.contains("## Warnings"))
        #expect(rendered.yamlInterior.contains("walking_running_distance_km: 8.13"))
    }

    @Test func customYAMLKeyUnitAndDecimalPlacesConvertValues() throws {
        let calendar = try NoteWriteTestSupport.shanghaiCalendar()
        let health = ManagedNoteRenderer.sampleHealth(calendar: calendar)
        var settings = NoteWriteSettings.default(language: .english)
        var distance = settings.metric(.walkingRunningDistance)
        distance.yamlKey = "distance_mi"
        distance.unit = .mile
        distance.decimalPlaces = 2
        settings.setMetric(distance)
        var weight = settings.metric(.bodyWeight)
        weight.yamlKey = "weight_lb"
        weight.unit = .pound
        weight.decimalPlaces = 1
        settings.setMetric(weight)
        var sleep = settings.metric(.sleepTotal)
        sleep.yamlKey = "sleep_hours"
        sleep.unit = .hour
        sleep.decimalPlaces = 1
        settings.setMetric(sleep)
        var stepLength = settings.metric(.walkingStepLength)
        stepLength.unit = .inch
        stepLength.decimalPlaces = 1
        settings.setMetric(stepLength)

        let rendered = ManagedNoteRenderer.render(health, settings: settings, calendar: calendar)
        #expect(rendered.yamlInterior.contains("distance_mi: 5.05"))
        #expect(rendered.yamlInterior.contains("sleep_hours: 7.3"))
        #expect(rendered.yamlInterior.contains("weight_lb: 154.6"))
        #expect(rendered.yamlInterior.contains("walking_step_length_cm: 28.3") || rendered.yamlInterior.contains("28.3"))
        #expect(!rendered.yamlInterior.contains("walking_running_distance_km:"))
        #expect(rendered.bodyInterior.contains("mi"))
        #expect(rendered.bodyInterior.contains("lb"))
    }

    @Test func chineseAndEnglishCheckInUseLocalizedLabels() throws {
        let calendar = try NoteWriteTestSupport.shanghaiCalendar()
        let health = ManagedNoteRenderer.sampleHealth(calendar: calendar)
        let english = ManagedNoteRenderer.render(health, settings: .default(language: .english), calendar: calendar)
        #expect(english.bodyInterior.contains("- Mood: Good"))
        #expect(english.bodyInterior.contains("- Coffee: 1 cup"))
        #expect(english.yamlInterior.contains("mood: \"good\""))

        let chinese = ManagedNoteRenderer.render(health, settings: .default(language: .chinese), calendar: calendar)
        #expect(chinese.bodyInterior.contains("- 心情: 不错"))
        #expect(chinese.bodyInterior.contains("- 咖啡: 1 杯"))
        #expect(chinese.yamlInterior.contains("mood: \"good\""))
    }

    @Test func rendersAthlyticStyleAnalysisMetricsAndInsightsInBothLanguages() throws {
        let calendar = try NoteWriteTestSupport.shanghaiCalendar()
        let health = ManagedNoteRenderer.sampleHealth(calendar: calendar)

        let chinese = ManagedNoteRenderer.render(health, settings: .default(language: .chinese), calendar: calendar)
        #expect(chinese.yamlInterior.contains("recovery_score:"))
        #expect(chinese.yamlInterior.contains("exertion_score:"))
        #expect(chinese.yamlInterior.contains("target_exertion_min:"))
        #expect(chinese.yamlInterior.contains("sleep_score:"))
        #expect(chinese.yamlInterior.contains("body_battery:"))
        #expect(chinese.yamlInterior.contains("hrv_baseline_ms: 58.2"))
        #expect(chinese.bodyInterior.contains("## 健康分析"))
        #expect(chinese.bodyInterior.contains("- 恢复度:"))
        #expect(chinese.bodyInterior.contains("- 运动负荷:"))
        #expect(chinese.bodyInterior.contains("- 洞察建议:"))

        let english = ManagedNoteRenderer.render(health, settings: .default(language: .english), calendar: calendar)
        #expect(english.bodyInterior.contains("## Health Analysis"))
        #expect(english.bodyInterior.contains("- Recovery:"))
        #expect(english.bodyInterior.contains("- Exertion:"))
        #expect(english.bodyInterior.contains("- Insights:"))
    }
}
