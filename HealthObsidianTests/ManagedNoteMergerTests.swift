//
//  ManagedNoteMergerTests.swift
//  HealthObsidianTests
//

import Foundation
import Testing
@testable import HealthObsidian

struct ManagedNoteMergerTests {
    private let yaml = "steps: 11243\nsleep_hours: 7.3"
    private let body = "# Health · 2026-08-31\n\n- Steps: 11,243"

    @Test func createsNewFileWithManagedYAMLAndBody() throws {
        let merged = try ManagedNoteMerger.merge(existing: nil, yamlInterior: yaml, bodyInterior: body)
        #expect(merged.contains(NoteMarkers.yamlStart))
        #expect(merged.contains(NoteMarkers.yamlEnd))
        #expect(merged.contains(NoteMarkers.bodyStart))
        #expect(merged.contains(NoteMarkers.bodyEnd))
        #expect(merged.contains("steps: 11243"))
        #expect(merged.contains("- Steps: 11,243"))
        #expect(merged.hasPrefix("---\n"))
    }

    @Test func emptyFileIsTreatedAsNewDocument() throws {
        let merged = try ManagedNoteMerger.merge(existing: "", yamlInterior: yaml, bodyInterior: body)
        let created = try ManagedNoteMerger.merge(existing: nil, yamlInterior: yaml, bodyInterior: body)
        #expect(merged == created)
    }

    @Test func appendsToExistingDailyNoteWithoutMarkersAndPreservesEveryCharacter() throws {
        let original = """
        ---
        tags: daily
        mood: calm
        ---
        # 日记

        - [ ] 买菜
        今天天气不错 🌸
        """
        let merged = try ManagedNoteMerger.merge(existing: original, yamlInterior: yaml, bodyInterior: body)
        #expect(merged.contains("tags: daily"))
        #expect(merged.contains("mood: calm"))
        #expect(merged.contains("# 日记"))
        #expect(merged.contains("- [ ] 买菜"))
        #expect(merged.contains("今天天气不错 🌸"))
        #expect(merged.contains(NoteMarkers.yamlStart))
        #expect(merged.contains(NoteMarkers.bodyStart))
        #expect(merged.contains("steps: 11243"))
        #expect(!original.contains(NoteMarkers.yamlStart))
        #expect(merged.contains("tags: daily\nmood: calm"))
        #expect(merged.contains("# 日记\n\n- [ ] 买菜\n今天天气不错 🌸"))
    }

    @Test func replacesOnlyManagedBlocksAndKeepsUserYAMLAndJournal() throws {
        let existing = """
        ---
        tags: daily
        \(NoteMarkers.yamlStart)
        steps: 1
        \(NoteMarkers.yamlEnd)
        custom: keep-me
        ---
        # 日记

        保留这段文字。

        \(NoteMarkers.bodyStart)
        old body
        \(NoteMarkers.bodyEnd)

        ## 待办
        - [ ] 跑步
        """
        let merged = try ManagedNoteMerger.merge(existing: existing, yamlInterior: yaml, bodyInterior: body)
        #expect(merged.contains("tags: daily"))
        #expect(merged.contains("custom: keep-me"))
        #expect(merged.contains("# 日记"))
        #expect(merged.contains("保留这段文字。"))
        #expect(merged.contains("## 待办"))
        #expect(merged.contains("- [ ] 跑步"))
        #expect(merged.contains("steps: 11243"))
        #expect(!managedYAMLLines(merged).contains("steps: 1"))
        #expect(!merged.contains("old body"))
        #expect(merged.components(separatedBy: NoteMarkers.yamlStart).count == 2)
        #expect(merged.components(separatedBy: NoteMarkers.bodyStart).count == 2)
    }

    @Test func writingTwiceWithSameInputIsIdempotent() throws {
        let first = try ManagedNoteMerger.merge(existing: nil, yamlInterior: yaml, bodyInterior: body)
        let second = try ManagedNoteMerger.merge(existing: first, yamlInterior: yaml, bodyInterior: body)
        #expect(first == second)
        #expect(second.components(separatedBy: NoteMarkers.bodyStart).count == 2)
    }

    @Test func missingStartMarkerFailsClosed() {
        let existing = "hello\n\(NoteMarkers.bodyEnd)\n"
        #expect(throws: NoteWriteError.self) {
            try ManagedNoteMerger.merge(existing: existing, yamlInterior: yaml, bodyInterior: body)
        }
    }

    @Test func invertedMarkersFailClosed() {
        let existing = """
        \(NoteMarkers.bodyEnd)
        interior
        \(NoteMarkers.bodyStart)
        """
        #expect(throws: NoteWriteError.self) {
            try ManagedNoteMerger.merge(existing: existing, yamlInterior: yaml, bodyInterior: body)
        }
    }

    @Test func duplicateBodyMarkersFailClosed() {
        let existing = """
        \(NoteMarkers.bodyStart)
        one
        \(NoteMarkers.bodyEnd)
        \(NoteMarkers.bodyStart)
        two
        \(NoteMarkers.bodyEnd)
        """
        #expect(throws: NoteWriteError.self) {
            try ManagedNoteMerger.merge(existing: existing, yamlInterior: yaml, bodyInterior: body)
        }
    }

    @Test func nestedLikeDuplicateStartsFailClosed() {
        let existing = """
        \(NoteMarkers.bodyStart)
        \(NoteMarkers.bodyStart)
        interior
        \(NoteMarkers.bodyEnd)
        """
        #expect(throws: NoteWriteError.self) {
            try ManagedNoteMerger.merge(existing: existing, yamlInterior: yaml, bodyInterior: body)
        }
    }

    @Test func unknownMarkerVersionFailsClosed() {
        let existing = """
        <!-- health-obsidian:start version="2" id="daily-health" -->
        old
        <!-- health-obsidian:end id="daily-health" -->
        """
        #expect(throws: NoteWriteError.self) {
            try ManagedNoteMerger.merge(existing: existing, yamlInterior: yaml, bodyInterior: body)
        }
    }

    @Test func preservesCRLFNoTrailingNewlineChineseAndEmoji() throws {
        let original = "---\r\ntags: 日记\r\n---\r\n今天 ✅ 没有换行"
        #expect(!original.hasSuffix("\n"))
        let merged = try ManagedNoteMerger.merge(existing: original, yamlInterior: yaml, bodyInterior: body)
        #expect(merged.contains("\r\n"))
        #expect(merged.contains("tags: 日记"))
        #expect(merged.contains("今天 ✅ 没有换行"))
        #expect(merged.contains(NoteMarkers.yamlStart))
        #expect(merged.contains("steps: 11243"))
        let again = try ManagedNoteMerger.merge(existing: merged, yamlInterior: yaml, bodyInterior: body)
        #expect(again == merged)
    }

    @Test func createsFrontmatterWhenMissingAndKeepsBody() throws {
        let original = "只是一段中文日记"
        let merged = try ManagedNoteMerger.merge(existing: original, yamlInterior: yaml, bodyInterior: body)
        #expect(merged.contains("只是一段中文日记"))
        #expect(merged.hasPrefix("---\n"))
        #expect(merged.contains(NoteMarkers.bodyStart))
    }

    @Test func frontmatterDisabledLeavesYAMLUntouched() throws {
        let original = """
        ---
        tags: daily
        ---
        Hello
        """
        let merged = try ManagedNoteMerger.merge(existing: original, yamlInterior: nil, bodyInterior: body)
        #expect(merged.contains("tags: daily"))
        #expect(!merged.contains(NoteMarkers.yamlStart))
        #expect(merged.contains(NoteMarkers.bodyStart))
        #expect(merged.contains("Hello"))
    }

    @Test func frontmatterDisabledKeepsValidYAMLMarkersAndStillUpdatesBody() throws {
        let original = """
        ---
        tags: daily
        \(NoteMarkers.yamlStart)
        steps: 1
        \(NoteMarkers.yamlEnd)
        ---
        Hello

        \(NoteMarkers.bodyStart)
        old body
        \(NoteMarkers.bodyEnd)
        """
        let merged = try ManagedNoteMerger.merge(existing: original, yamlInterior: nil, bodyInterior: body)
        #expect(merged.contains("tags: daily"))
        #expect(merged.contains(NoteMarkers.yamlStart))
        #expect(merged.contains("steps: 1"))
        #expect(managedYAMLLines(merged) == ["steps: 1"])
        #expect(merged.contains(body))
        #expect(!merged.contains("old body"))
        #expect(merged.contains("Hello"))
        #expect(merged.components(separatedBy: NoteMarkers.yamlStart).count == 2)
    }

    @Test func frontmatterDisabledFailsClosedOnDuplicateYAMLMarkersAndDoesNotTouchBody() {
        let original = """
        ---
        \(NoteMarkers.yamlStart)
        steps: 1
        \(NoteMarkers.yamlEnd)
        \(NoteMarkers.yamlStart)
        steps: 2
        \(NoteMarkers.yamlEnd)
        ---
        Hello
        """
        #expect(throws: NoteWriteError.self) {
            try ManagedNoteMerger.merge(existing: original, yamlInterior: nil, bodyInterior: "should-not-write")
        }
    }

    @Test func frontmatterDisabledFailsClosedOnYAMLMarkersOutsideFrontmatter() {
        let original = """
        Hello
        \(NoteMarkers.yamlStart)
        steps: 1
        \(NoteMarkers.yamlEnd)
        """
        #expect(throws: NoteWriteError.self) {
            try ManagedNoteMerger.merge(existing: original, yamlInterior: nil, bodyInterior: "should-not-write")
        }
    }

    @Test func frontmatterDisabledFailsClosedOnMissingYAMLEnd() {
        let original = """
        ---
        \(NoteMarkers.yamlStart)
        steps: 1
        ---
        Hello
        """
        #expect(throws: NoteWriteError.self) {
            try ManagedNoteMerger.merge(existing: original, yamlInterior: nil, bodyInterior: "should-not-write")
        }
    }

    @Test func failedMergeDoesNotNeedToMutateCallerString() {
        let existing = "\(NoteMarkers.bodyEnd)\nonly-end"
        let snapshot = existing
        _ = try? ManagedNoteMerger.merge(existing: existing, yamlInterior: yaml, bodyInterior: body)
        #expect(existing == snapshot)
    }
}
