//
//  VaultWriting.swift
//  HealthObsidian
//

import Foundation

@MainActor
protocol VaultWriting: AnyObject {
    var hasUsableFolder: Bool { get }
    var isBusy: Bool { get }
    var folderUnavailabilityMessage: String? { get }

    func writeFile(text: String, fileName: String) async throws -> VaultWriteOutcome
    func updateManagedNote(
        relativePath: String,
        yamlInterior: String?,
        bodyInterior: String
    ) async throws -> VaultWriteOutcome
}
