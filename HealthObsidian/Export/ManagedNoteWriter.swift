//
//  ManagedNoteWriter.swift
//  HealthObsidian
//

import Foundation

nonisolated enum ManagedNoteWriter {
    static func write(
        bookmarkData: Data?,
        relativePath: String,
        yamlInterior: String?,
        bodyInterior: String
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
            try write(
                inRoot: directory,
                relativePath: relativePath,
                yamlInterior: yamlInterior,
                bodyInterior: bodyInterior
            )
        }

        return VaultWriteOutcome(
            fileName: fileURL.lastPathComponent,
            folderName: resolved.url.lastPathComponent,
            relativePath: relativePath,
            refreshedBookmarkData: refreshedBookmarkData
        )
    }

    @discardableResult
    static func write(
        inRoot rootDirectory: URL,
        relativePath: String,
        yamlInterior: String?,
        bodyInterior: String
    ) throws -> URL {
        let resolved = try DailyNotePathResolver.validatedRelativePath(relativePath)
        let fileURL = try DailyNotePathResolver.absoluteURL(root: rootDirectory, relativePath: resolved)
        let parent = fileURL.deletingLastPathComponent().standardizedFileURL
        let rootPath = rootDirectory.standardizedFileURL.path
        let parentPath = parent.path
        let rootPrefix = rootPath.hasSuffix("/") ? rootPath : rootPath + "/"
        guard parentPath == rootPath || parentPath.hasPrefix(rootPrefix) else {
            throw NoteWriteError.pathEscapesRoot
        }

        var coordinationError: NSError?
        var operationError: Error?
        var writtenURL = fileURL

        NSFileCoordinator().coordinate(
            readingItemAt: fileURL,
            options: [],
            writingItemAt: fileURL,
            options: .forMerging,
            error: &coordinationError
        ) { readURL, writeURL in
            do {
                let existing = try readExistingText(at: readURL)
                let merged = try ManagedNoteMerger.merge(
                    existing: existing,
                    yamlInterior: yamlInterior,
                    bodyInterior: bodyInterior
                )
                guard let data = merged.data(using: .utf8) else {
                    throw VaultError.utf8EncodingFailed
                }
                try FileManager.default.createDirectory(
                    at: writeURL.deletingLastPathComponent(),
                    withIntermediateDirectories: true
                )
                try data.write(to: writeURL, options: [.atomic])
                writtenURL = writeURL
            } catch {
                operationError = error
            }
        }

        if let coordinationError {
            throw NoteWriteError.writeFailed(coordinationError.localizedDescription)
        }
        if let operationError {
            throw operationError
        }
        return writtenURL
    }

    private static func readExistingText(at url: URL) throws -> String? {
        guard FileManager.default.fileExists(atPath: url.path) else {
            return nil
        }
        do {
            return try String(contentsOf: url, encoding: .utf8)
        } catch {
            throw NoteWriteError.fileNotUTF8
        }
    }
}
