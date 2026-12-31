//
//  MarkdownFileWriter.swift
//  HealthObsidian
//

import Foundation

nonisolated enum MarkdownFileWriter {
    static func writeAtomically(
        text: String,
        toDirectory directory: URL,
        fileName: String = TestMarkdownDocument.fileName
    ) throws -> URL {
        guard let data = text.data(using: .utf8) else {
            throw VaultError.utf8EncodingFailed
        }

        let fileURL = directory.appendingPathComponent(fileName, isDirectory: false)
        var coordinationError: NSError?
        var writeError: Error?

        NSFileCoordinator().coordinate(
            writingItemAt: fileURL,
            options: .forReplacing,
            error: &coordinationError
        ) { coordinatedURL in
            do {
                try data.write(to: coordinatedURL, options: [.atomic])
            } catch {
                writeError = error
            }
        }

        if let coordinationError {
            throw VaultError.writeFailed(coordinationError.localizedDescription)
        }
        if let writeError {
            throw VaultError.writeFailed(writeError.localizedDescription)
        }

        return fileURL
    }
}
