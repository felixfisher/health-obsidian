//
//  VaultBookmarkStore.swift
//  HealthObsidian
//

import Foundation

struct VaultBookmarkStore {
    private let defaults: UserDefaults
    private let bookmarkKey: String
    private let folderNameKey: String

    init(
        defaults: UserDefaults = .standard,
        bookmarkKey: String = "obsidian.vault.bookmark",
        folderNameKey: String = "obsidian.vault.folderName"
    ) {
        self.defaults = defaults
        self.bookmarkKey = bookmarkKey
        self.folderNameKey = folderNameKey
    }

    var bookmarkData: Data? {
        defaults.data(forKey: bookmarkKey)
    }

    var folderName: String? {
        defaults.string(forKey: folderNameKey)
    }

    func save(bookmarkData: Data, folderName: String) {
        defaults.set(bookmarkData, forKey: bookmarkKey)
        defaults.set(folderName, forKey: folderNameKey)
    }

    func clear() {
        defaults.removeObject(forKey: bookmarkKey)
        defaults.removeObject(forKey: folderNameKey)
    }

    nonisolated static func makeBookmarkData(from url: URL) throws -> Data {
        try url.bookmarkData(
            options: .minimalBookmark,
            includingResourceValuesForKeys: nil,
            relativeTo: nil
        )
    }

    nonisolated static func resolve(_ data: Data) throws -> (url: URL, isStale: Bool) {
        var isStale = false
        let url = try URL(
            resolvingBookmarkData: data,
            bookmarkDataIsStale: &isStale
        )
        return (url, isStale)
    }

    nonisolated static func dataToPersist(
        existing: Data,
        isStale: Bool,
        refreshed: () throws -> Data
    ) throws -> Data {
        if isStale {
            return try refreshed()
        }
        return existing
    }
}
