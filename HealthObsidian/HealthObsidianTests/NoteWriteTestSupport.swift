//
//  NoteWriteTestSupport.swift
//  HealthObsidianTests
//

import Foundation
import Testing
@testable import HealthObsidian

enum NoteWriteTestSupport {
    @MainActor
    static func settingsStore(language: NoteLanguage = .english) throws -> NoteWriteSettingsStore {
        let suiteName = "HealthObsidianTests.NoteWrite.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defaults.removePersistentDomain(forName: suiteName)
        let store = NoteWriteSettingsStore(defaults: defaults)
        try store.save(.default(language: language))
        return store
    }

    static func shanghaiCalendar() throws -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "Asia/Shanghai"))
        return calendar
    }
}

func managedYAMLLines(_ markdown: String) -> [String] {
    let lines = markdown.components(separatedBy: .newlines)
    guard let start = lines.firstIndex(where: { $0.trimmingCharacters(in: .whitespaces) == NoteMarkers.yamlStart }),
          let end = lines.firstIndex(where: { $0.trimmingCharacters(in: .whitespaces) == NoteMarkers.yamlEnd }),
          end > start
    else {
        return []
    }
    return Array(lines[(start + 1)..<end])
}

func frontmatterLines(_ markdown: String) -> [String] {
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
