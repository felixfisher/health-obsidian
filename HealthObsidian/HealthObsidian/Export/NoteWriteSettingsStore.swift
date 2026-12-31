//
//  NoteWriteSettingsStore.swift
//  HealthObsidian
//

import Combine
import Foundation

@MainActor
final class NoteWriteSettingsStore: ObservableObject {
    nonisolated static let defaultStorageKey = "healthObsidian.noteWriteSettings"

    @Published private(set) var settings: NoteWriteSettings

    private let defaults: UserDefaults
    private let storageKey: String
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    init(
        defaults: UserDefaults = .standard,
        storageKey: String = NoteWriteSettingsStore.defaultStorageKey
    ) {
        self.defaults = defaults
        self.storageKey = storageKey
        self.settings = Self.load(defaults: defaults, storageKey: storageKey, decoder: decoder)
    }

    var storedData: Data? {
        defaults.data(forKey: storageKey)
    }

    func save(_ settings: NoteWriteSettings) throws {
        var copy = settings
        copy.schemaVersion = NoteWriteSettings.currentSchemaVersion
        try copy.validate()
        let data = try encoder.encode(copy)
        defaults.set(data, forKey: storageKey)
        self.settings = copy
    }

    func restoreDefaults() throws {
        try save(.default())
    }

    private static func load(
        defaults: UserDefaults,
        storageKey: String,
        decoder: JSONDecoder
    ) -> NoteWriteSettings {
        guard let data = defaults.data(forKey: storageKey) else {
            return .default()
        }
        do {
            return try decoder.decode(NoteWriteSettings.self, from: data)
        } catch {
            return .default()
        }
    }
}
