//
//  NoteWriteSettingsTests.swift
//  HealthObsidianTests
//

import Foundation
import Testing
@testable import HealthObsidian

struct NoteWriteSettingsTests {
    @Test @MainActor func persistsAndRestoresSettings() throws {
        let suiteName = "HealthObsidianTests.NoteWriteSettingsStore.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defaults.removePersistentDomain(forName: suiteName)
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let store = NoteWriteSettingsStore(defaults: defaults)
        #expect(store.settings.language == .chinese)
        #expect(store.settings.relativeDirectoryTemplate == "Daily/{yyyy}/{MM}")

        var settings = NoteWriteSettings.default(language: .english)
        settings.relativeDirectoryTemplate = "Journal/{yyyy}"
        settings.fileNameTemplate = "{yyyy}{MM}{dd}.md"
        settings.frontmatterEnabled = false
        var steps = settings.metric(.steps)
        steps.yamlKey = "step_count"
        steps.enabled = false
        settings.setMetric(steps)
        try store.save(settings)

        let restored = NoteWriteSettingsStore(defaults: defaults)
        #expect(restored.settings.language == .english)
        #expect(restored.settings.relativeDirectoryTemplate == "Journal/{yyyy}")
        #expect(restored.settings.fileNameTemplate == "{yyyy}{MM}{dd}.md")
        #expect(restored.settings.frontmatterEnabled == false)
        #expect(restored.settings.metric(.steps).yamlKey == "step_count")
        #expect(restored.settings.metric(.steps).enabled == false)
        #expect(restored.settings.metric(.bodyWeight).yamlKey == "body_weight_kg")
    }

    @Test @MainActor func invalidStoredJSONFallsBackWithoutDestroyingRawData() throws {
        let suiteName = "HealthObsidianTests.NoteWriteSettingsInvalid.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defaults.removePersistentDomain(forName: suiteName)
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let raw = Data("not-json".utf8)
        defaults.set(raw, forKey: NoteWriteSettingsStore.defaultStorageKey)
        let store = NoteWriteSettingsStore(defaults: defaults)
        #expect(store.settings == .default())
        #expect(defaults.data(forKey: NoteWriteSettingsStore.defaultStorageKey) == raw)
    }

    @Test @MainActor func restoreDefaultsOverwritesCurrentSettings() throws {
        let store = try NoteWriteTestSupport.settingsStore(language: .english)
        var settings = store.settings
        settings.relativeDirectoryTemplate = "X/{yyyy}"
        try store.save(settings)
        try store.restoreDefaults()
        #expect(store.settings == .default())
        #expect(store.settings.language == .chinese)
    }

    @Test func rejectsDuplicateAndInvalidYAMLKeys() {
        var settings = NoteWriteSettings.default(language: .english)
        var steps = settings.metric(.steps)
        steps.yamlKey = "body_weight_kg"
        settings.setMetric(steps)
        #expect(throws: NoteWriteError.duplicateYAMLKey("body_weight_kg")) {
            try settings.validate()
        }

        steps.yamlKey = "1steps"
        settings.setMetric(steps)
        #expect(throws: NoteWriteError.self) {
            try settings.validate()
        }
    }

    @Test func rejectsUnknownUnclosedAndEmptyBodyTemplates() {
        var settings = NoteWriteSettings.default()
        settings.bodyTemplate = "{{nope}}"
        #expect(throws: NoteWriteError.unknownToken("nope")) {
            try settings.validate()
        }
        settings.bodyTemplate = "{{date}"
        #expect(throws: NoteWriteError.unclosedToken) {
            try settings.validate()
        }
        settings.bodyTemplate = "   \n"
        #expect(throws: NoteWriteError.emptyTemplate) {
            try settings.validate()
        }
    }

    @Test func switchingLanguageReplacesDefaultTemplateOnly() {
        var settings = NoteWriteSettings.default(language: .chinese)
        #expect(settings.bodyTemplate.contains("# 健康"))
        settings = settings.applyingLanguage(.english)
        #expect(settings.bodyTemplate.contains("# Health"))

        settings.bodyTemplate = "# Custom {{date}}"
        settings = settings.applyingLanguage(.chinese)
        #expect(settings.bodyTemplate == "# Custom {{date}}")
        #expect(settings.language == .chinese)
    }

    @Test func sanitizesUnknownUnitsAndKeepsMissingMetricsAtDefaults() throws {
        let payload = """
        {
          "schemaVersion": 1,
          "relativeDirectoryTemplate": "Daily/{yyyy}/{MM}",
          "fileNameTemplate": "{yyyy}-{MM}-{dd}.md",
          "language": "english",
          "frontmatterEnabled": true,
          "bodyTemplate": "# Health · {{date}}\\n\\n{{activity}}",
          "metrics": [
            {"id": "body_weight", "enabled": true, "yamlKey": "weight", "unit": "stone", "decimalPlaces": 9}
          ]
        }
        """.data(using: .utf8)!
        let decoded = try JSONDecoder().decode(NoteWriteSettings.self, from: payload)
        #expect(decoded.metric(.bodyWeight).unit == .kilogram)
        #expect(decoded.metric(.bodyWeight).decimalPlaces == 2)
        #expect(decoded.metric(.bodyWeight).yamlKey == "weight")
        #expect(decoded.metric(.steps).yamlKey == "steps")
        #expect(decoded.metric(.recoveryScore).yamlKey == "recovery_score")
        #expect(decoded.metric(.hrv).yamlKey == "hrv_ms")
    }

    @Test func migratesLegacyV1DefaultTemplateToIncludeAnalysisWithoutTouchingCustomTemplates() throws {
        let legacyDefault = NoteWriteSettings.legacyV1DefaultBodyTemplate(for: .chinese)
            .replacingOccurrences(of: "\n", with: "\\n")
        let v1DefaultPayload = """
        {
          "schemaVersion": 1,
          "relativeDirectoryTemplate": "Daily/{yyyy}/{MM}",
          "fileNameTemplate": "{yyyy}-{MM}-{dd}.md",
          "language": "chinese",
          "frontmatterEnabled": true,
          "bodyTemplate": "\(legacyDefault)",
          "metrics": []
        }
        """.data(using: .utf8)!

        let migrated = try JSONDecoder().decode(NoteWriteSettings.self, from: v1DefaultPayload)
        #expect(migrated.schemaVersion == NoteWriteSettings.currentSchemaVersion)
        #expect(migrated.bodyTemplate.contains("{{analysis}}"))

        let customPayload = """
        {
          "schemaVersion": 1,
          "relativeDirectoryTemplate": "Daily/{yyyy}/{MM}",
          "fileNameTemplate": "{yyyy}-{MM}-{dd}.md",
          "language": "chinese",
          "frontmatterEnabled": true,
          "bodyTemplate": "# 我的自定义模板 {{date}}\\n\\n{{activity}}",
          "metrics": []
        }
        """.data(using: .utf8)!

        let preserved = try JSONDecoder().decode(NoteWriteSettings.self, from: customPayload)
        #expect(preserved.bodyTemplate == "# 我的自定义模板 {{date}}\n\n{{activity}}")
    }
}
