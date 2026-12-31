//
//  VaultManager.swift
//  HealthObsidian
//

import Combine
import Foundation

@MainActor
final class VaultManager: ObservableObject, VaultWriting {
    enum WriteState: Equatable {
        case idle
        case writing
        case succeeded(fileName: String, writtenAt: Date)
        case failed(message: String)

        var isBusy: Bool {
            self == .writing
        }
    }

    @Published private(set) var folderName: String?
    @Published private(set) var selectionError: String?
    @Published private(set) var writeState: WriteState = .idle
    @Published private(set) var isPerformingIO = false

    private let store: VaultBookmarkStore
    private let now: () -> Date
    private let timeZone: TimeZone

    init(
        store: VaultBookmarkStore? = nil,
        now: @escaping () -> Date = { .now },
        timeZone: TimeZone = .autoupdatingCurrent
    ) {
        self.store = store ?? VaultBookmarkStore()
        self.now = now
        self.timeZone = timeZone
        restoreBookmarkOnLaunch()
    }

    var hasUsableFolder: Bool {
        store.bookmarkData != nil && selectionError == nil
    }

    var isBusy: Bool {
        writeState.isBusy || isPerformingIO
    }

    var folderUnavailabilityMessage: String? {
        if let selectionError {
            return selectionError
        }
        if store.bookmarkData == nil {
            return VaultError.folderNotSelected.localizedDescription
        }
        return nil
    }

    func handlePickedFolder(_ result: Result<[URL], Error>) {
        switch result {
        case let .failure(error):
            selectionError = VaultError.pickerFailed(error.localizedDescription).localizedDescription
        case let .success(urls):
            guard let url = urls.first else {
                selectionError = VaultError.folderNotSelected.localizedDescription
                return
            }

            do {
                try persistPickedFolder(url)
                selectionError = nil
                writeState = .idle
            } catch {
                selectionError = error.localizedDescription
            }
        }
    }

    func writeTestMarkdown() async {
        guard !isBusy else {
            return
        }

        writeState = .writing

        do {
            let generatedAt = now()
            let markdown = TestMarkdownDocument.make(
                generatedAt: generatedAt,
                timeZone: timeZone
            )
            let outcome = try await writeFile(
                text: markdown,
                fileName: TestMarkdownDocument.fileName
            )
            writeState = .succeeded(
                fileName: outcome.fileName,
                writtenAt: generatedAt
            )
        } catch {
            writeState = .failed(message: error.localizedDescription)
        }
    }

    func writeFile(text: String, fileName: String) async throws -> VaultWriteOutcome {
        try await performVaultIO {
            try VaultMarkdownWriter.write(
                text: text,
                fileName: fileName,
                bookmarkData: $0
            )
        }
    }

    func updateManagedNote(
        relativePath: String,
        yamlInterior: String?,
        bodyInterior: String
    ) async throws -> VaultWriteOutcome {
        try await performVaultIO {
            try ManagedNoteWriter.write(
                bookmarkData: $0,
                relativePath: relativePath,
                yamlInterior: yamlInterior,
                bodyInterior: bodyInterior
            )
        }
    }

    private func performVaultIO(
        _ work: @escaping @Sendable (Data?) throws -> VaultWriteOutcome
    ) async throws -> VaultWriteOutcome {
        guard !isPerformingIO else {
            throw VaultError.writeFailed("正在写入，请稍后再试。")
        }

        isPerformingIO = true
        defer { isPerformingIO = false }

        let bookmarkData = store.bookmarkData
        let outcome = try await Task.detached(priority: .userInitiated) {
            try work(bookmarkData)
        }.value

        if let refreshedBookmarkData = outcome.refreshedBookmarkData {
            store.save(
                bookmarkData: refreshedBookmarkData,
                folderName: outcome.folderName
            )
            folderName = outcome.folderName
            selectionError = nil
        }

        return outcome
    }

    private func restoreBookmarkOnLaunch() {
        folderName = store.folderName

        guard store.bookmarkData != nil else {
            return
        }

        do {
            _ = try resolvedDirectoryURL()
            selectionError = nil
        } catch {
            selectionError = error.localizedDescription
        }
    }

    private func persistPickedFolder(_ url: URL) throws {
        try SecurityScopedResource.accessing(url) { accessibleURL in
            guard isDirectory(accessibleURL) else {
                throw VaultError.notADirectory
            }

            let bookmarkData = try VaultBookmarkStore.makeBookmarkData(from: accessibleURL)
            let name = accessibleURL.lastPathComponent
            store.save(bookmarkData: bookmarkData, folderName: name)
            folderName = name
        }
    }

    private func resolvedDirectoryURL() throws -> URL {
        guard let existing = store.bookmarkData else {
            throw VaultError.folderNotSelected
        }

        let resolved: (url: URL, isStale: Bool)
        do {
            resolved = try VaultBookmarkStore.resolve(existing)
        } catch {
            throw VaultError.bookmarkUnavailable
        }

        do {
            let dataToStore = try VaultBookmarkStore.dataToPersist(
                existing: existing,
                isStale: resolved.isStale
            ) {
                try refreshBookmarkData(from: resolved.url)
            }

            if dataToStore != existing {
                store.save(
                    bookmarkData: dataToStore,
                    folderName: resolved.url.lastPathComponent
                )
                folderName = resolved.url.lastPathComponent
            }
        } catch {
            if resolved.isStale {
                throw VaultError.bookmarkStale
            }
            throw error
        }

        return resolved.url
    }

    private func refreshBookmarkData(from url: URL) throws -> Data {
        try SecurityScopedResource.accessing(url) { accessibleURL in
            try VaultBookmarkStore.makeBookmarkData(from: accessibleURL)
        }
    }

    private func isDirectory(_ url: URL) -> Bool {
        let values = try? url.resourceValues(forKeys: [.isDirectoryKey])
        return values?.isDirectory ?? url.hasDirectoryPath
    }
}
