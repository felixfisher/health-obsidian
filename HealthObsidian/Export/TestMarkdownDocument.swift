//
//  TestMarkdownDocument.swift
//  HealthObsidian
//

import Foundation

nonisolated enum TestMarkdownDocument {
    static let fileName = "HealthObsidian-Test.md"

    static func make(
        generatedAt: Date,
        timeZone: TimeZone = .autoupdatingCurrent
    ) -> String {
        let yamlTimestamp = ChineseDateFormatter.yamlTimestamp(
            generatedAt,
            timeZone: timeZone
        )
        let displayTime = ChineseDateFormatter.dateTime(
            generatedAt,
            timeZone: timeZone
        )

        return """
        ---
        title: HealthObsidian 写入测试
        source: HealthObsidian
        generated_at: \(yamlTimestamp)
        kind: write-test
        ---

        # HealthObsidian 写入测试

        这份文件由 HealthObsidian 在本机生成，用来确认 App 能够把 Markdown 写入你选择的 Obsidian Vault 或其 Health 子文件夹。

        生成时间：\(displayTime)

        这不是健康数据导出，也不包含任何 Apple Health 指标。如果文件夹里已经有同名测试文件 `\(fileName)`，本次写入会安全覆盖它。
        """
    }
}
