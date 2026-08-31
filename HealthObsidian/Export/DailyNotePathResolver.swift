//
//  DailyNotePathResolver.swift
//  HealthObsidian
//

import Foundation

nonisolated struct DailyNoteResolvedPath: Equatable, Sendable {
    let relativePath: String
    let directoryRelativePath: String
    let fileName: String
    let components: [String]
}

nonisolated enum DailyNotePathResolver {
    static func resolve(
        directoryTemplate: String,
        fileNameTemplate: String,
        date: Date,
        calendar: Calendar
    ) throws -> DailyNoteResolvedPath {
        try validateTemplateSyntax(directoryTemplate, allowsSlash: true, field: "相对目录")
        try validateTemplateSyntax(fileNameTemplate, allowsSlash: false, field: "文件名")

        let expandedDirectory = try expandDateTokens(directoryTemplate, date: date, calendar: calendar)
        let expandedFileName = try expandDateTokens(fileNameTemplate, date: date, calendar: calendar)
        return try validatedRelativePath(directory: expandedDirectory, fileName: expandedFileName)
    }

    static func resolve(
        settings: NoteWriteSettings,
        date: Date,
        calendar: Calendar
    ) throws -> DailyNoteResolvedPath {
        try resolve(
            directoryTemplate: settings.relativeDirectoryTemplate,
            fileNameTemplate: settings.fileNameTemplate,
            date: date,
            calendar: calendar
        )
    }

    static func validatedRelativePath(_ relativePath: String) throws -> DailyNoteResolvedPath {
        let trimmed = relativePath.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            throw NoteWriteError.invalidPath("路径不能为空。")
        }
        guard !trimmed.hasPrefix("/") else {
            throw NoteWriteError.invalidPath("不能使用绝对路径。")
        }
        let normalized = trimmed.replacingOccurrences(of: "\\", with: "/")
        let parts = normalized.split(separator: "/", omittingEmptySubsequences: false).map(String.init)
        guard let fileName = parts.last, !fileName.isEmpty else {
            throw NoteWriteError.invalidPath("文件名不能为空。")
        }
        let directories = Array(parts.dropLast())
        return try makeResolvedPath(directories: directories, fileName: fileName)
    }

    static func absoluteURL(root: URL, relativePath: DailyNoteResolvedPath) throws -> URL {
        let rootURL = root.standardizedFileURL
        var url = rootURL
        for component in relativePath.components {
            url.appendPathComponent(component, isDirectory: false)
        }
        let standardized = url.standardizedFileURL
        let rootPath = rootURL.path
        let prefix = rootPath.hasSuffix("/") ? rootPath : rootPath + "/"
        guard standardized.path.hasPrefix(prefix), standardized.path != rootPath else {
            throw NoteWriteError.pathEscapesRoot
        }
        return standardized
    }

    private static func validatedRelativePath(directory: String, fileName: String) throws -> DailyNoteResolvedPath {
        if fileName.contains("/") || fileName.contains("\\") {
            throw NoteWriteError.invalidPath("文件名不能包含斜杠。")
        }
        let directoryParts = splitPath(directory)
        try directoryParts.forEach { try validateComponent($0, field: "相对目录") }
        try validateComponent(fileName, field: "文件名")
        return try makeResolvedPath(directories: directoryParts, fileName: fileName)
    }

    private static func makeResolvedPath(directories: [String], fileName: String) throws -> DailyNoteResolvedPath {
        try directories.forEach { try validateComponent($0, field: "相对目录") }
        try validateComponent(fileName, field: "文件名")
        let components = directories + [fileName]
        let relativePath = components.joined(separator: "/")
        return DailyNoteResolvedPath(
            relativePath: relativePath,
            directoryRelativePath: directories.joined(separator: "/"),
            fileName: fileName,
            components: components
        )
    }

    private static func splitPath(_ path: String) -> [String] {
        let trimmed = path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        guard !trimmed.isEmpty else {
            return []
        }
        return trimmed.split(separator: "/", omittingEmptySubsequences: false).map(String.init)
    }

    private static func validateTemplateSyntax(_ template: String, allowsSlash: Bool, field: String) throws {
        if template.contains("\0") {
            throw NoteWriteError.invalidPath("\(field)不能包含空字符。")
        }
        if template.hasPrefix("/") || template.hasPrefix("~") {
            throw NoteWriteError.invalidPath("\(field)不能使用绝对路径。")
        }
        if template.contains("\\") || template.contains(":") {
            throw NoteWriteError.invalidPath("\(field)不能包含 \\ 或 :。")
        }
        if !allowsSlash, template.contains("/") {
            throw NoteWriteError.invalidPath("文件名不能包含斜杠。")
        }

        var index = template.startIndex
        while index < template.endIndex {
            if template[index] == "{" {
                let nameStart = template.index(after: index)
                guard nameStart < template.endIndex,
                      let close = template.range(of: "}", range: nameStart..<template.endIndex)
                else {
                    throw NoteWriteError.invalidPath("\(field)含有未闭合的日期标记。只支持 {yyyy}、{MM}、{dd}。")
                }
                let token = String(template[index...close.lowerBound])
                guard ["{yyyy}", "{MM}", "{dd}"].contains(token) else {
                    throw NoteWriteError.invalidPath("\(field)含有无法识别的日期标记。只支持 {yyyy}、{MM}、{dd}。")
                }
                index = close.upperBound
            } else {
                index = template.index(after: index)
            }
        }
    }

    private static func expandDateTokens(_ template: String, date: Date, calendar: Calendar) throws -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        guard let year = parts.year, let month = parts.month, let day = parts.day else {
            throw NoteWriteError.invalidPath("无法从所选日历生成日期。")
        }
        return template
            .replacingOccurrences(of: "{yyyy}", with: String(format: "%04d", year))
            .replacingOccurrences(of: "{MM}", with: String(format: "%02d", month))
            .replacingOccurrences(of: "{dd}", with: String(format: "%02d", day))
    }

    private static func validateComponent(_ component: String, field: String) throws {
        if component.isEmpty {
            throw NoteWriteError.invalidPath("\(field)不能包含空路径段。")
        }
        if component == "." || component == ".." {
            throw NoteWriteError.invalidPath("\(field)不能使用 . 或 ..。")
        }
        if component.contains("\0") || component.contains(":") {
            throw NoteWriteError.invalidPath("\(field)含有非法字符。")
        }
    }
}
