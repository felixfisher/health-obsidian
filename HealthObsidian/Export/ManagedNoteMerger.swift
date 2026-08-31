//
//  ManagedNoteMerger.swift
//  HealthObsidian
//

import Foundation

nonisolated enum NoteMarkers {
    static let yamlStart = "# health-obsidian:start version=1"
    static let yamlEnd = "# health-obsidian:end"
    static let yamlStartPrefix = "# health-obsidian:start"
    static let yamlEndPrefix = "# health-obsidian:end"
    static let bodyStart = "<!-- health-obsidian:start version=\"1\" id=\"daily-health\" -->"
    static let bodyEnd = "<!-- health-obsidian:end id=\"daily-health\" -->"
    static let bodyStartPrefix = "<!-- health-obsidian:start"
    static let bodyEndPrefix = "<!-- health-obsidian:end"
}

nonisolated enum ManagedNoteMerger {
    static func merge(
        existing: String?,
        yamlInterior: String?,
        bodyInterior: String
    ) throws -> String {
        guard let existing, !existing.isEmpty else {
            return makeNewDocument(yamlInterior: yamlInterior, bodyInterior: bodyInterior, newline: "\n")
        }

        let peeled = peelBOM(existing)
        let newline = detectNewline(peeled.rest)
        var text = peeled.rest

        if yamlInterior != nil {
            try assertYAMLMarkersAreUsable(in: text)
        }
        try assertBodyMarkersAreUsable(in: text)

        if let yamlInterior {
            text = try upsertYAML(
                in: text,
                yamlInterior: applyNewline(yamlInterior, newline: newline),
                newline: newline
            )
        }

        text = try upsertBody(
            in: text,
            bodyInterior: applyNewline(bodyInterior, newline: newline),
            newline: newline
        )
        return peeled.bom + text
    }

    static func makeNewDocument(
        yamlInterior: String?,
        bodyInterior: String,
        newline: String = "\n"
    ) -> String {
        let bodyBlock = wrapBody(applyNewline(bodyInterior, newline: newline), newline: newline)
        guard let yamlInterior else {
            return bodyBlock
        }
        let yamlBlock = wrapYAML(applyNewline(yamlInterior, newline: newline), newline: newline)
        return "---\(newline)\(yamlBlock)\(newline)---\(newline)\(newline)\(bodyBlock)"
    }

    private static func upsertYAML(in text: String, yamlInterior: String, newline: String) throws -> String {
        let yamlRanges = try yamlMarkerRanges(in: text)
        if let yamlRanges {
            return replaceInterior(
                in: text,
                start: yamlRanges.start,
                end: yamlRanges.end,
                newInterior: yamlInterior,
                newline: newline
            )
        }

        if let frontmatter = splitFrontmatter(text) {
            var yaml = frontmatter.yaml
            if !yaml.isEmpty, !yaml.hasSuffix("\n") {
                yaml += newline
            }
            if !yaml.isEmpty, !yaml.hasSuffix(newline + newline), !yaml.hasSuffix("\n\n"), !yaml.hasSuffix("\r\n\r\n") {
                // Keep a single separating newline before the managed block.
            }
            let insertion = wrapYAML(yamlInterior, newline: newline) + newline
            let newYAML: String
            if yaml.isEmpty {
                newYAML = insertion
            } else if yaml.hasSuffix("\n") {
                newYAML = yaml + insertion
            } else {
                newYAML = yaml + newline + insertion
            }
            return frontmatter.leading + newYAML + frontmatter.closing + frontmatter.body
        }

        let block = "---\(newline)\(wrapYAML(yamlInterior, newline: newline))\(newline)---\(newline)\(newline)"
        return block + text
    }

    private static func upsertBody(in text: String, bodyInterior: String, newline: String) throws -> String {
        if let ranges = try bodyMarkerRanges(in: text) {
            return replaceInterior(
                in: text,
                start: ranges.start,
                end: ranges.end,
                newInterior: bodyInterior,
                newline: newline
            )
        }

        let block = wrapBody(bodyInterior, newline: newline)
        if text.isEmpty {
            return block
        }
        if hasTrailingNewline(text) {
            let needsBlank = !hasTrailingBlankLine(text)
            return text + (needsBlank ? newline : "") + block
        }
        return text + newline + newline + block
    }

    private static func wrapYAML(_ interior: String, newline: String) -> String {
        "\(NoteMarkers.yamlStart)\(newline)\(interior)\(newline)\(NoteMarkers.yamlEnd)"
    }

    private static func wrapBody(_ interior: String, newline: String) -> String {
        "\(NoteMarkers.bodyStart)\(newline)\(interior)\(newline)\(NoteMarkers.bodyEnd)"
    }

    private static func replaceInterior(
        in text: String,
        start: Range<String.Index>,
        end: Range<String.Index>,
        newInterior: String,
        newline: String
    ) -> String {
        let prefix = String(text[..<start.upperBound])
        let suffix = String(text[end.lowerBound...])
        return prefix + newline + newInterior + newline + suffix
    }

    private static func assertYAMLMarkersAreUsable(in text: String) throws {
        let markers = try yamlLineMarkers(in: text)
        try assertPair(starts: markers.starts, ends: markers.ends, regionName: "YAML")

        if markers.starts.count == 1, let start = markers.starts.first, let end = markers.ends.first {
            guard let frontmatter = splitFrontmatter(text) else {
                throw NoteWriteError.malformedMarkers("YAML 健康标记必须写在 frontmatter 里。当前文件没有可用的 YAML 头，已停止写入。")
            }
            let yamlRange = frontmatter.yamlRange
            guard yamlRange.contains(start.lowerBound), yamlRange.contains(end.lowerBound) else {
                throw NoteWriteError.malformedMarkers("YAML 健康标记必须完整位于 frontmatter 内部。")
            }
        }
    }

    private static func assertBodyMarkersAreUsable(in text: String) throws {
        let startLikes = ranges(of: NoteMarkers.bodyStartPrefix, in: text)
        let endLikes = ranges(of: NoteMarkers.bodyEndPrefix, in: text)
        let exactStarts = ranges(of: NoteMarkers.bodyStart, in: text)
        let exactEnds = ranges(of: NoteMarkers.bodyEnd, in: text)

        if startLikes.count != exactStarts.count || endLikes.count != exactEnds.count {
            throw NoteWriteError.malformedMarkers("发现无法识别的正文健康标记版本。请只保留一对 `<!-- health-obsidian:start version=\"1\" id=\"daily-health\" -->` 与对应结束注释。")
        }
        try assertPair(starts: exactStarts, ends: exactEnds, regionName: "正文")

        if exactStarts.count == 1, let start = exactStarts.first, let end = exactEnds.first, let frontmatter = splitFrontmatter(text) {
            if frontmatter.yamlRange.contains(start.lowerBound) || frontmatter.yamlRange.contains(end.lowerBound) {
                throw NoteWriteError.malformedMarkers("正文健康标记出现在 frontmatter 中。请把它们移到正文后再导出。")
            }
        }
    }

    private static func assertPair(
        starts: [Range<String.Index>],
        ends: [Range<String.Index>],
        regionName: String
    ) throws {
        if starts.isEmpty && ends.isEmpty {
            return
        }
        if starts.count > 1 || ends.count > 1 {
            throw NoteWriteError.malformedMarkers("\(regionName)健康标记重复。请只保留一对起止标记后重试。")
        }
        if starts.count == 1 && ends.isEmpty {
            throw NoteWriteError.malformedMarkers("找到了\(regionName)开始标记，但没有对应的结束标记。")
        }
        if starts.isEmpty && ends.count == 1 {
            throw NoteWriteError.malformedMarkers("找到了\(regionName)结束标记，但没有对应的开始标记。")
        }
        guard let start = starts.first, let end = ends.first else {
            return
        }
        if end.lowerBound < start.upperBound {
            throw NoteWriteError.malformedMarkers("\(regionName)健康结束标记出现在开始标记之前。")
        }
        if start.overlaps(end) {
            throw NoteWriteError.malformedMarkers("\(regionName)健康起止标记重叠。")
        }
    }

    private static func yamlMarkerRanges(in text: String) throws -> (start: Range<String.Index>, end: Range<String.Index>)? {
        let markers = try yamlLineMarkers(in: text)
        guard let start = markers.starts.first, let end = markers.ends.first else {
            return nil
        }
        return (start, end)
    }

    private static func yamlLineMarkers(in text: String) throws -> (starts: [Range<String.Index>], ends: [Range<String.Index>]) {
        var starts: [Range<String.Index>] = []
        var ends: [Range<String.Index>] = []
        var searchStart = text.startIndex
        while searchStart < text.endIndex {
            let lineEnd = nextLineEnd(in: text, from: searchStart)
            let contentEnd = lineEnd?.lowerBound ?? text.endIndex
            let trimmed = text[searchStart..<contentEnd].trimmingCharacters(in: .whitespaces)
            if trimmed.hasPrefix(NoteMarkers.yamlStartPrefix) {
                guard trimmed == NoteMarkers.yamlStart,
                      let range = text.range(of: NoteMarkers.yamlStart, range: searchStart..<contentEnd)
                else {
                    throw NoteWriteError.malformedMarkers("发现无法识别的 YAML 健康标记版本。请只保留一对 `# health-obsidian:start version=1` 与 `# health-obsidian:end`。")
                }
                starts.append(range)
            } else if trimmed.hasPrefix(NoteMarkers.yamlEndPrefix) {
                guard trimmed == NoteMarkers.yamlEnd,
                      let range = text.range(of: NoteMarkers.yamlEnd, range: searchStart..<contentEnd)
                else {
                    throw NoteWriteError.malformedMarkers("发现无法识别的 YAML 健康标记版本。请只保留一对 `# health-obsidian:start version=1` 与 `# health-obsidian:end`。")
                }
                ends.append(range)
            }
            guard let lineEnd else {
                break
            }
            searchStart = lineEnd.upperBound
        }
        return (starts, ends)
    }

    private static func bodyMarkerRanges(in text: String) throws -> (start: Range<String.Index>, end: Range<String.Index>)? {
        let starts = ranges(of: NoteMarkers.bodyStart, in: text)
        let ends = ranges(of: NoteMarkers.bodyEnd, in: text)
        guard let start = starts.first, let end = ends.first else {
            return nil
        }
        return (start, end)
    }

    private static func nextLineEnd(in text: String, from start: String.Index) -> Range<String.Index>? {
        var index = start
        while index < text.endIndex {
            let character = text[index]
            if character == "\r\n" {
                return index..<text.index(after: index)
            }
            if character == "\r" {
                let next = text.index(after: index)
                if next < text.endIndex, text[next] == "\n" {
                    return index..<text.index(after: next)
                }
                return index..<next
            }
            if character == "\n" {
                return index..<text.index(after: index)
            }
            index = text.index(after: index)
        }
        return nil
    }

    private static func splitFrontmatter(_ text: String) -> FrontmatterSplit? {
        guard let firstLineEnd = nextLineEnd(in: text, from: text.startIndex) else {
            return nil
        }
        let firstLine = text[text.startIndex..<firstLineEnd.lowerBound]
        guard firstLine.trimmingCharacters(in: .whitespaces) == "---" else {
            return nil
        }

        var searchStart = firstLineEnd.upperBound
        while searchStart < text.endIndex {
            let lineEnd = nextLineEnd(in: text, from: searchStart)
            let contentEnd = lineEnd?.lowerBound ?? text.endIndex
            let line = text[searchStart..<contentEnd]
            if line.trimmingCharacters(in: .whitespaces) == "---" {
                let closingEnd = lineEnd?.upperBound ?? text.endIndex
                return FrontmatterSplit(
                    leading: String(text[text.startIndex..<firstLineEnd.upperBound]),
                    yaml: String(text[firstLineEnd.upperBound..<searchStart]),
                    yamlRange: firstLineEnd.upperBound..<searchStart,
                    closing: String(text[searchStart..<closingEnd]),
                    body: String(text[closingEnd...])
                )
            }
            guard let lineEnd else {
                return nil
            }
            searchStart = lineEnd.upperBound
        }
        return nil
    }

    private static func ranges(of needle: String, in haystack: String) -> [Range<String.Index>] {
        var result: [Range<String.Index>] = []
        var searchStart = haystack.startIndex
        while searchStart < haystack.endIndex,
              let range = haystack.range(of: needle, range: searchStart..<haystack.endIndex)
        {
            result.append(range)
            searchStart = range.upperBound
        }
        return result
    }

    private static func detectNewline(_ text: String) -> String {
        if text.contains("\r\n") {
            return "\r\n"
        }
        if text.contains("\r") {
            return "\r"
        }
        return "\n"
    }

    private static func applyNewline(_ text: String, newline: String) -> String {
        text
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
            .replacingOccurrences(of: "\n", with: newline)
    }

    private static func peelBOM(_ text: String) -> (bom: String, rest: String) {
        if text.first == "\u{FEFF}" {
            return ("\u{FEFF}", String(text.dropFirst()))
        }
        return ("", text)
    }

    private static func hasTrailingNewline(_ text: String) -> Bool {
        guard let last = text.last else {
            return false
        }
        return last == "\n" || last == "\r" || last == "\r\n"
    }

    private static func hasTrailingBlankLine(_ text: String) -> Bool {
        text.hasSuffix("\n\n") || text.hasSuffix("\r\n\r\n") || text.hasSuffix("\r\n\n") || text.hasSuffix("\n\r\n")
    }
}

private struct FrontmatterSplit {
    var leading: String
    var yaml: String
    var yamlRange: Range<String.Index>
    var closing: String
    var body: String
}
