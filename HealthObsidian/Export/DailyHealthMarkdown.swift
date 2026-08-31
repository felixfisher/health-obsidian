//
//  DailyHealthMarkdown.swift
//  HealthObsidian
//

import Foundation

nonisolated enum DailyHealthMarkdown {
    static func fileName(reportDate: Date, calendar: Calendar) -> String {
        do {
            return try DailyNotePathResolver.resolve(
                directoryTemplate: "",
                fileNameTemplate: NoteWriteSettings.defaultFileNameTemplate,
                date: reportDate,
                calendar: calendar
            ).fileName
        } catch {
            return "\(HealthDateRange.dayStamp(reportDate, calendar: calendar)).md"
        }
    }

    static func make(
        _ health: DailyHealth,
        calendar: Calendar,
        locale: Locale
    ) -> String {
        let language: NoteLanguage = locale.identifier.lowercased().hasPrefix("zh") ? .chinese : .english
        let settings = NoteWriteSettings.default(language: language)
        let rendered = ManagedNoteRenderer.render(health, settings: settings, calendar: calendar)
        return ManagedNoteMerger.makeNewDocument(
            yamlInterior: settings.frontmatterEnabled ? rendered.yamlInterior : nil,
            bodyInterior: rendered.bodyInterior
        )
    }
}
