//
//  VaultExportTests.swift
//  HealthObsidianTests
//

import Foundation
import Testing
@testable import HealthObsidian

struct VaultExportTests {

    @Test func chineseLongDateDoesNotMixEnglishMonthNames() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "Asia/Shanghai"))

        let date = try #require(calendar.date(from: DateComponents(
            year: 2026,
            month: 8,
            day: 28,
            hour: 17,
            minute: 30
        )))

        let formatted = ChineseDateFormatter.longDate(date, timeZone: calendar.timeZone)

        #expect(formatted.contains("2026"))
        #expect(formatted.contains("8"))
        #expect(formatted.contains("28"))
        #expect(formatted.contains("年"))
        #expect(formatted.contains("月"))
        #expect(formatted.contains("日"))
        #expect(!formatted.contains("August"))
        #expect(!formatted.contains("Aug"))
    }

    @Test func yamlTimestampUsesISO8601WithOffset() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "Asia/Shanghai"))

        let date = try #require(calendar.date(from: DateComponents(
            year: 2026,
            month: 8,
            day: 28,
            hour: 17,
            minute: 30
        )))

        let timestamp = ChineseDateFormatter.yamlTimestamp(date, timeZone: calendar.timeZone)

        #expect(timestamp == "2026-08-28T17:30:00+08:00")
    }

    @Test func testMarkdownContainsFrontmatterGenerationTimeAndOverwriteNote() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "Asia/Shanghai"))

        let date = try #require(calendar.date(from: DateComponents(
            year: 2026,
            month: 8,
            day: 28,
            hour: 17,
            minute: 30
        )))

        let markdown = TestMarkdownDocument.make(generatedAt: date, timeZone: calendar.timeZone)
        let lines = markdown.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)

        #expect(lines.first == "---")
        #expect(lines.contains("title: HealthObsidian 写入测试"))
        #expect(lines.contains("source: HealthObsidian"))
        #expect(lines.contains("generated_at: 2026-08-28T17:30:00+08:00"))
        #expect(lines.contains("kind: write-test"))
        #expect(lines.dropFirst().contains("---"))
        #expect(markdown.contains("生成时间："))
        #expect(markdown.contains("2026年8月28日"))
        #expect(markdown.contains("会安全覆盖"))
        #expect(markdown.contains(TestMarkdownDocument.fileName))
        #expect(!markdown.contains("steps:"))
        #expect(!markdown.contains("Apple Health 指标：0"))
    }

    @Test func bookmarkStoreSavesAndRestoresSettings() throws {
        let suiteName = "HealthObsidianTests.VaultBookmarkStore.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defaults.removePersistentDomain(forName: suiteName)
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let store = VaultBookmarkStore(defaults: defaults)
        #expect(store.bookmarkData == nil)
        #expect(store.folderName == nil)

        let bookmark = Data([0xCA, 0xFE, 0xBA, 0xBE])
        store.save(bookmarkData: bookmark, folderName: "Health")

        #expect(store.bookmarkData == bookmark)
        #expect(store.folderName == "Health")

        store.clear()
        #expect(store.bookmarkData == nil)
        #expect(store.folderName == nil)
    }

    @Test func staleBookmarkDataIsReplacedAndFreshDataIsKept() throws {
        let existing = Data("old-bookmark".utf8)
        let refreshed = Data("new-bookmark".utf8)

        let kept = try VaultBookmarkStore.dataToPersist(
            existing: existing,
            isStale: false
        ) {
            Issue.record("fresh bookmark should not be rebuilt")
            return refreshed
        }
        #expect(kept == existing)

        let replaced = try VaultBookmarkStore.dataToPersist(
            existing: existing,
            isStale: true
        ) {
            refreshed
        }
        #expect(replaced == refreshed)
    }

    @Test func staleBookmarkRefreshFailureSurfaces() {
        let existing = Data("old-bookmark".utf8)

        #expect(throws: VaultError.bookmarkStale) {
            try VaultBookmarkStore.dataToPersist(
                existing: existing,
                isStale: true
            ) {
                throw VaultError.bookmarkStale
            }
        }
    }

    @Test func markdownWriterCreatesAndOverwritesUTF8File() throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("HealthObsidianTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }

        let first = "第一次写入：测试覆盖。"
        let firstURL = try MarkdownFileWriter.writeAtomically(text: first, toDirectory: directory)
        #expect(firstURL.lastPathComponent == TestMarkdownDocument.fileName)

        let firstData = try Data(contentsOf: firstURL)
        #expect(String(data: firstData, encoding: .utf8) == first)

        let second = "第二次写入：中文、emoji ✅ 和 YAML --- 都要保留。"
        let secondURL = try MarkdownFileWriter.writeAtomically(text: second, toDirectory: directory)
        #expect(secondURL == firstURL)

        let secondData = try Data(contentsOf: secondURL)
        #expect(String(data: secondData, encoding: .utf8) == second)
        #expect(String(data: secondData, encoding: .utf8) != first)
    }

    @Test func vaultErrorMessagesAreSpecific() {
        #expect(VaultError.folderNotSelected.localizedDescription.contains("还没有选择"))
        #expect(VaultError.bookmarkUnavailable.localizedDescription.contains("无效"))
        #expect(VaultError.bookmarkStale.localizedDescription.contains("重新选择"))
        #expect(VaultError.securityScopeUnavailable.localizedDescription.contains("访问权限"))
        #expect(VaultError.writeFailed("磁盘已满").localizedDescription == "写入失败：磁盘已满")
    }

    @Test func missingBookmarkFailsBeforeTouchingTheFilesystem() {
        #expect(throws: VaultError.folderNotSelected) {
            try VaultTestWriter.writeTestMarkdown(
                bookmarkData: nil,
                generatedAt: Date(timeIntervalSince1970: 0),
                timeZone: .gmt
            )
        }
    }

    @Test @MainActor func writingWithoutSelectedFolderFailsWithClearMessage() async throws {
        let suiteName = "HealthObsidianTests.VaultManager.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defaults.removePersistentDomain(forName: suiteName)
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let vault = VaultManager(store: VaultBookmarkStore(defaults: defaults))
        #expect(vault.folderName == nil)
        #expect(vault.writeState == .idle)

        await vault.writeTestMarkdown()

        guard case let .failed(message) = vault.writeState else {
            Issue.record("未选择文件夹时应当进入失败状态，而不是停留在写入中")
            return
        }
        #expect(message == VaultError.folderNotSelected.localizedDescription)
        #expect(vault.writeState != .writing)
    }

    @Test @MainActor func concurrentWritesAreIgnoredWhileBusy() async throws {
        let suiteName = "HealthObsidianTests.VaultManagerConcurrent.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defaults.removePersistentDomain(forName: suiteName)
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let vault = VaultManager(store: VaultBookmarkStore(defaults: defaults))

        async let first: Void = vault.writeTestMarkdown()
        async let second: Void = vault.writeTestMarkdown()
        _ = await (first, second)

        guard case let .failed(message) = vault.writeState else {
            Issue.record("并发写入在未选择文件夹时应只留下一次失败状态")
            return
        }
        #expect(message == VaultError.folderNotSelected.localizedDescription)
    }

    @Test @MainActor func pickerFailureAndEmptySelectionAreReported() throws {
        let suiteName = "HealthObsidianTests.VaultManagerPicker.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defaults.removePersistentDomain(forName: suiteName)
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let vault = VaultManager(store: VaultBookmarkStore(defaults: defaults))

        vault.handlePickedFolder(.success([]))
        #expect(vault.selectionError == VaultError.folderNotSelected.localizedDescription)

        vault.handlePickedFolder(.failure(VaultError.pickerFailed("用户取消以外的系统错误")))
        #expect(vault.selectionError?.contains("选择文件夹失败") == true)
    }
}
