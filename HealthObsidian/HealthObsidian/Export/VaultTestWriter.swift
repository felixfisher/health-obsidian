//
//  VaultTestWriter.swift
//  HealthObsidian
//

import Foundation

nonisolated enum VaultTestWriter {
    static func writeTestMarkdown(
        bookmarkData: Data?,
        generatedAt: Date,
        timeZone: TimeZone
    ) throws -> VaultWriteOutcome {
        let markdown = TestMarkdownDocument.make(
            generatedAt: generatedAt,
            timeZone: timeZone
        )
        return try VaultMarkdownWriter.write(
            text: markdown,
            fileName: TestMarkdownDocument.fileName,
            bookmarkData: bookmarkData
        )
    }
}
