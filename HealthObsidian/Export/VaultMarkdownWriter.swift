//
//  VaultMarkdownWriter.swift
//  HealthObsidian
//

import Foundation

nonisolated struct VaultWriteOutcome: Sendable {
    let fileName: String
    let folderName: String
    let relativePath: String
    let refreshedBookmarkData: Data?

    init(
        fileName: String,
        folderName: String,
        relativePath: String? = nil,
        refreshedBookmarkData: Data?
    ) {
        self.fileName = fileName
        self.folderName = folderName
        self.relativePath = relativePath ?? fileName
        self.refreshedBookmarkData = refreshedBookmarkData
    }
}

typealias VaultTestWriteOutcome = VaultWriteOutcome

nonisolated enum VaultMarkdownWriter {
    static func write(
        text: String,
        fileName: String,
        bookmarkData: Data?
    ) throws -> VaultWriteOutcome {
        guard let bookmarkData else {
            throw VaultError.folderNotSelected
        }

        let resolved: (url: URL, isStale: Bool)
        do {
            resolved = try VaultBookmarkStore.resolve(bookmarkData)
        } catch {
            throw VaultError.bookmarkUnavailable
        }

        var refreshedBookmarkData: Data?
        if resolved.isStale {
            do {
                refreshedBookmarkData = try SecurityScopedResource.accessing(resolved.url) { accessibleURL in
                    try VaultBookmarkStore.makeBookmarkData(from: accessibleURL)
                }
            } catch {
                throw VaultError.bookmarkStale
            }
        }

        let fileURL = try SecurityScopedResource.accessing(resolved.url) { directory in
            try MarkdownFileWriter.writeAtomically(
                text: text,
                toDirectory: directory,
                fileName: fileName
            )
        }

        return VaultWriteOutcome(
            fileName: fileURL.lastPathComponent,
            folderName: resolved.url.lastPathComponent,
            refreshedBookmarkData: refreshedBookmarkData
        )
    }
}
