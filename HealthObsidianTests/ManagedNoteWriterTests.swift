//
//  ManagedNoteWriterTests.swift
//  HealthObsidianTests
//

import Foundation
import Testing
@testable import HealthObsidian

struct ManagedNoteWriterTests {
    @Test func createsIntermediateDirectoriesAndNewManagedNote() throws {
        let root = try makeRoot()
        defer { try? FileManager.default.removeItem(at: root) }
        let url = try ManagedNoteWriter.write(
            inRoot: root,
            relativePath: "Daily/2026/08/2026-08-31.md",
            yamlInterior: "steps: 10",
            bodyInterior: "- Steps: 10"
        )
        #expect(url.lastPathComponent == "2026-08-31.md")
        #expect(FileManager.default.fileExists(atPath: url.deletingLastPathComponent().path))
        let text = try String(contentsOf: url, encoding: .utf8)
        #expect(text.contains(NoteMarkers.yamlStart))
        #expect(text.contains("steps: 10"))
        #expect(text.contains(NoteMarkers.bodyStart))
    }

    @Test func appendsToExistingNoteThenReplacesIdempotently() throws {
        let root = try makeRoot()
        defer { try? FileManager.default.removeItem(at: root) }
        let relative = "Daily/2026/08/2026-08-31.md"
        let original = """
        ---
        tags: daily
        ---
        # 日记
        保留
        """
        let directory = root.appendingPathComponent("Daily/2026/08", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let fileURL = directory.appendingPathComponent("2026-08-31.md")
        try original.write(to: fileURL, atomically: true, encoding: .utf8)

        _ = try ManagedNoteWriter.write(
            inRoot: root,
            relativePath: relative,
            yamlInterior: "steps: 1",
            bodyInterior: "first"
        )
        let afterFirst = try String(contentsOf: fileURL, encoding: .utf8)
        #expect(afterFirst.contains("tags: daily"))
        #expect(afterFirst.contains("# 日记"))
        #expect(afterFirst.contains("保留"))
        #expect(afterFirst.contains("steps: 1"))

        _ = try ManagedNoteWriter.write(
            inRoot: root,
            relativePath: relative,
            yamlInterior: "steps: 2",
            bodyInterior: "second"
        )
        let afterSecond = try String(contentsOf: fileURL, encoding: .utf8)
        #expect(afterSecond.contains("steps: 2"))
        #expect(!afterSecond.contains("steps: 1"))
        #expect(afterSecond.contains("second"))
        #expect(!afterSecond.contains("first"))
        #expect(afterSecond.components(separatedBy: NoteMarkers.bodyStart).count == 2)

        _ = try ManagedNoteWriter.write(
            inRoot: root,
            relativePath: relative,
            yamlInterior: "steps: 2",
            bodyInterior: "second"
        )
        let afterThird = try String(contentsOf: fileURL, encoding: .utf8)
        #expect(afterThird == afterSecond)
    }

    @Test func malformedMarkersLeaveFileUnchanged() throws {
        let root = try makeRoot()
        defer { try? FileManager.default.removeItem(at: root) }
        let relative = "Daily/2026/08/2026-08-31.md"
        let directory = root.appendingPathComponent("Daily/2026/08", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let fileURL = directory.appendingPathComponent("2026-08-31.md")
        let original = """
        \(NoteMarkers.bodyStart)
        one
        \(NoteMarkers.bodyEnd)
        \(NoteMarkers.bodyStart)
        two
        \(NoteMarkers.bodyEnd)
        """
        try original.write(to: fileURL, atomically: true, encoding: .utf8)

        #expect(throws: NoteWriteError.self) {
            try ManagedNoteWriter.write(
                inRoot: root,
                relativePath: relative,
                yamlInterior: "steps: 9",
                bodyInterior: "should-not-write"
            )
        }
        let unchanged = try String(contentsOf: fileURL, encoding: .utf8)
        #expect(unchanged == original)
        #expect(!unchanged.contains("should-not-write"))
    }

    @Test func rejectsTraversalAndDoesNotCreateOutsideFiles() throws {
        let parent = FileManager.default.temporaryDirectory
            .appendingPathComponent("HealthObsidianWriterOuter-\(UUID().uuidString)", isDirectory: true)
        let root = parent.appendingPathComponent("vault", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: parent) }

        #expect(throws: NoteWriteError.self) {
            try ManagedNoteWriter.write(
                inRoot: root,
                relativePath: "../outside.md",
                yamlInterior: "steps: 1",
                bodyInterior: "nope"
            )
        }
        #expect(!FileManager.default.fileExists(atPath: parent.appendingPathComponent("outside.md").path))
    }

    private func makeRoot() throws -> URL {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("HealthObsidianWriter-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        return root
    }
}
