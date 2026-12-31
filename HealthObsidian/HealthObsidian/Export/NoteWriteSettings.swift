//
//  NoteWriteSettings.swift
//  HealthObsidian
//

import Foundation

nonisolated struct MetricWriteSettings: Codable, Equatable, Sendable {
    var id: HealthMetricID
    var enabled: Bool
    var yamlKey: String
    var unit: MetricUnit
    var decimalPlaces: Int

    init(
        id: HealthMetricID,
        enabled: Bool,
        yamlKey: String,
        unit: MetricUnit,
        decimalPlaces: Int
    ) {
        self.id = id
        self.enabled = enabled
        self.yamlKey = yamlKey
        self.unit = unit
        self.decimalPlaces = decimalPlaces
    }

    static func `default`(for id: HealthMetricID) -> MetricWriteSettings {
        MetricWriteSettings(
            id: id,
            enabled: id.defaultEnabled,
            yamlKey: id.defaultYAMLKey,
            unit: id.defaultUnit,
            decimalPlaces: id.defaultDecimalPlaces
        )
    }

    enum CodingKeys: String, CodingKey {
        case id, enabled, yamlKey, unit, decimalPlaces
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(HealthMetricID.self, forKey: .id)
        enabled = try container.decodeIfPresent(Bool.self, forKey: .enabled) ?? id.defaultEnabled
        yamlKey = try container.decodeIfPresent(String.self, forKey: .yamlKey) ?? id.defaultYAMLKey
        if let rawUnit = try container.decodeIfPresent(String.self, forKey: .unit),
           let decoded = MetricUnit(rawValue: rawUnit),
           id.supportedUnits.contains(decoded)
        {
            unit = decoded
        } else {
            unit = id.defaultUnit
        }
        let places = try container.decodeIfPresent(Int.self, forKey: .decimalPlaces) ?? id.defaultDecimalPlaces
        decimalPlaces = (0...3).contains(places) ? places : id.defaultDecimalPlaces
    }
}

nonisolated struct NoteWriteSettings: Codable, Equatable, Sendable {
    static let currentSchemaVersion = 2
    static let defaultDirectoryTemplate = "Daily/{yyyy}/{MM}"
    static let defaultFileNameTemplate = "{yyyy}-{MM}-{dd}.md"
    static let previewDateComponents = DateComponents(year: 2026, month: 8, day: 31)

    var schemaVersion: Int
    var relativeDirectoryTemplate: String
    var fileNameTemplate: String
    var language: NoteLanguage
    var frontmatterEnabled: Bool
    var bodyTemplate: String
    var metrics: [HealthMetricID: MetricWriteSettings]

    static func `default`(language: NoteLanguage = .chinese) -> NoteWriteSettings {
        NoteWriteSettings(
            schemaVersion: currentSchemaVersion,
            relativeDirectoryTemplate: defaultDirectoryTemplate,
            fileNameTemplate: defaultFileNameTemplate,
            language: language,
            frontmatterEnabled: true,
            bodyTemplate: defaultBodyTemplate(for: language),
            metrics: defaultMetrics()
        )
    }

    static func defaultBodyTemplate(for language: NoteLanguage) -> String {
        switch language {
        case .english:
            """
            # Health · {{date}}

            {{analysis}}

            {{activity}}

            {{mobility}}

            {{heart}}

            {{hearing}}

            {{sleep}}

            {{body}}

            {{check_in}}

            {{warnings}}
            """
        case .chinese:
            """
            # 健康 · {{date}}

            {{analysis}}

            {{activity}}

            {{mobility}}

            {{heart}}

            {{hearing}}

            {{sleep}}

            {{body}}

            {{check_in}}

            {{warnings}}
            """
        }
    }

    static func legacyV1DefaultBodyTemplate(for language: NoteLanguage) -> String {
        switch language {
        case .english:
            """
            # Health · {{date}}

            {{activity}}

            {{mobility}}

            {{heart}}

            {{hearing}}

            {{sleep}}

            {{body}}

            {{check_in}}

            {{warnings}}
            """
        case .chinese:
            """
            # 健康 · {{date}}

            {{activity}}

            {{mobility}}

            {{heart}}

            {{hearing}}

            {{sleep}}

            {{body}}

            {{check_in}}

            {{warnings}}
            """
        }
    }

    static func defaultMetrics() -> [HealthMetricID: MetricWriteSettings] {
        var metrics: [HealthMetricID: MetricWriteSettings] = [:]
        for id in HealthMetricID.allCases {
            metrics[id] = .default(for: id)
        }
        return metrics
    }

    func metric(_ id: HealthMetricID) -> MetricWriteSettings {
        metrics[id] ?? .default(for: id)
    }

    mutating func setMetric(_ settings: MetricWriteSettings) {
        var copy = settings
        copy.id = settings.id
        metrics[settings.id] = copy
    }

    func applyingLanguage(_ newLanguage: NoteLanguage) -> NoteWriteSettings {
        var copy = self
        if copy.bodyTemplate == Self.defaultBodyTemplate(for: copy.language)
            || copy.bodyTemplate == Self.legacyV1DefaultBodyTemplate(for: copy.language)
        {
            copy.bodyTemplate = Self.defaultBodyTemplate(for: newLanguage)
        }
        copy.language = newLanguage
        return copy
    }

    func validate(calendar: Calendar = Calendar(identifier: .gregorian)) throws {
        let sampleDate = calendar.date(from: Self.previewDateComponents) ?? Date(timeIntervalSince1970: 1_788_163_200)
        _ = try DailyNotePathResolver.resolve(
            directoryTemplate: relativeDirectoryTemplate,
            fileNameTemplate: fileNameTemplate,
            date: sampleDate,
            calendar: calendar
        )
        try NoteBodyTemplate.validate(bodyTemplate)
        try validateMetrics()
    }

    static func isValidYAMLKey(_ key: String) -> Bool {
        key.range(of: "^[A-Za-z_][A-Za-z0-9_-]*$", options: .regularExpression) != nil
    }

    enum CodingKeys: String, CodingKey {
        case schemaVersion
        case relativeDirectoryTemplate
        case fileNameTemplate
        case language
        case frontmatterEnabled
        case bodyTemplate
        case metrics
    }

    init(
        schemaVersion: Int,
        relativeDirectoryTemplate: String,
        fileNameTemplate: String,
        language: NoteLanguage,
        frontmatterEnabled: Bool,
        bodyTemplate: String,
        metrics: [HealthMetricID: MetricWriteSettings]
    ) {
        self.schemaVersion = schemaVersion
        self.relativeDirectoryTemplate = relativeDirectoryTemplate
        self.fileNameTemplate = fileNameTemplate
        self.language = language
        self.frontmatterEnabled = frontmatterEnabled
        self.bodyTemplate = bodyTemplate
        self.metrics = metrics
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let decodedVersion = try container.decodeIfPresent(Int.self, forKey: .schemaVersion) ?? Self.currentSchemaVersion
        schemaVersion = max(decodedVersion, Self.currentSchemaVersion)
        relativeDirectoryTemplate = try container.decodeIfPresent(String.self, forKey: .relativeDirectoryTemplate)
            ?? Self.defaultDirectoryTemplate
        fileNameTemplate = try container.decodeIfPresent(String.self, forKey: .fileNameTemplate)
            ?? Self.defaultFileNameTemplate
        language = try container.decodeIfPresent(NoteLanguage.self, forKey: .language) ?? .chinese
        frontmatterEnabled = try container.decodeIfPresent(Bool.self, forKey: .frontmatterEnabled) ?? true
        let decodedTemplate = try container.decodeIfPresent(String.self, forKey: .bodyTemplate)
            ?? Self.defaultBodyTemplate(for: language)
        if decodedVersion < 2 && decodedTemplate == Self.legacyV1DefaultBodyTemplate(for: language) {
            bodyTemplate = Self.defaultBodyTemplate(for: language)
        } else {
            bodyTemplate = decodedTemplate
        }
        let storedMetrics = try container.decodeIfPresent([MetricWriteSettings].self, forKey: .metrics) ?? []
        metrics = Self.mergeMetrics(storedMetrics)
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(schemaVersion, forKey: .schemaVersion)
        try container.encode(relativeDirectoryTemplate, forKey: .relativeDirectoryTemplate)
        try container.encode(fileNameTemplate, forKey: .fileNameTemplate)
        try container.encode(language, forKey: .language)
        try container.encode(frontmatterEnabled, forKey: .frontmatterEnabled)
        try container.encode(bodyTemplate, forKey: .bodyTemplate)
        let metricList = HealthMetricID.allCases.map { metric($0) }
        try container.encode(metricList, forKey: .metrics)
    }

    private func validateMetrics() throws {
        var seen: [String: HealthMetricID] = [:]
        for id in HealthMetricID.allCases {
            let settings = metric(id)
            guard Self.isValidYAMLKey(settings.yamlKey) else {
                throw NoteWriteError.invalidYAMLKey(settings.yamlKey)
            }
            if let existing = seen[settings.yamlKey], existing != id {
                throw NoteWriteError.duplicateYAMLKey(settings.yamlKey)
            }
            seen[settings.yamlKey] = id
            guard (0...3).contains(settings.decimalPlaces) else {
                throw NoteWriteError.invalidDecimalPlaces
            }
            guard id.supportedUnits.contains(settings.unit) else {
                throw NoteWriteError.unsupportedUnit("\(id.settingsTitle) 仅支持 \(id.supportedUnits.map(\.rawValue).joined(separator: "/"))。")
            }
        }
    }

    static func mergeMetrics(_ stored: [MetricWriteSettings]) -> [HealthMetricID: MetricWriteSettings] {
        var merged: [HealthMetricID: MetricWriteSettings] = [:]
        for id in HealthMetricID.allCases {
            if let found = stored.first(where: { $0.id == id }) {
                merged[id] = sanitized(found, id: id)
            } else {
                merged[id] = .default(for: id)
            }
        }
        let keys = merged.values.map(\.yamlKey)
        if Set(keys).count != keys.count {
            for id in HealthMetricID.allCases {
                merged[id]?.yamlKey = id.defaultYAMLKey
            }
        }
        return merged
    }

    private static func sanitized(_ settings: MetricWriteSettings, id: HealthMetricID) -> MetricWriteSettings {
        var copy = settings
        copy.id = id
        if !isValidYAMLKey(copy.yamlKey) {
            copy.yamlKey = id.defaultYAMLKey
        }
        if !id.supportedUnits.contains(copy.unit) {
            copy.unit = id.defaultUnit
        }
        if !(0...3).contains(copy.decimalPlaces) {
            copy.decimalPlaces = id.defaultDecimalPlaces
        }
        return copy
    }
}

nonisolated enum NoteBodyTemplate {
    static let allowedTokens: Set<String> = [
        "date",
        "activity_date",
        "generated_at",
        "analysis",
        "activity",
        "mobility",
        "heart",
        "hearing",
        "sleep",
        "body",
        "check_in",
        "warnings"
    ]

    static func validate(_ template: String) throws {
        let trimmed = template.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            throw NoteWriteError.emptyTemplate
        }

        var index = template.startIndex
        while index < template.endIndex {
            if template[index...].hasPrefix("{{") {
                let nameStart = template.index(index, offsetBy: 2)
                guard nameStart < template.endIndex,
                      let close = template.range(of: "}}", range: nameStart..<template.endIndex)
                else {
                    throw NoteWriteError.unclosedToken
                }
                let name = String(template[nameStart..<close.lowerBound])
                guard allowedTokens.contains(name) else {
                    throw NoteWriteError.unknownToken(name)
                }
                index = close.upperBound
            } else {
                index = template.index(after: index)
            }
        }
    }

    static func render(_ template: String, values: [String: String]) -> String {
        var result = ""
        var index = template.startIndex
        while index < template.endIndex {
            if template[index...].hasPrefix("{{") {
                let nameStart = template.index(index, offsetBy: 2)
                if nameStart < template.endIndex,
                   let close = template.range(of: "}}", range: nameStart..<template.endIndex)
                {
                    let name = String(template[nameStart..<close.lowerBound])
                    result += values[name] ?? ""
                    index = close.upperBound
                    continue
                }
            }
            result.append(template[index])
            index = template.index(after: index)
        }
        return collapseExtraBlankLines(result)
    }

    static func collapseExtraBlankLines(_ text: String) -> String {
        let lines = text.split(separator: "\n", omittingEmptySubsequences: false)
        var collapsed: [Substring] = []
        var blankRun = 0
        for line in lines {
            if line.trimmingCharacters(in: .whitespaces).isEmpty {
                blankRun += 1
                if blankRun <= 1 {
                    collapsed.append("")
                }
            } else {
                blankRun = 0
                collapsed.append(line)
            }
        }
        return collapsed
            .joined(separator: "\n")
            .trimmingCharacters(in: .newlines)
    }
}
