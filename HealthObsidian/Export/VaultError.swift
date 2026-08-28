//
//  VaultError.swift
//  HealthObsidian
//

import Foundation

nonisolated enum VaultError: LocalizedError, Equatable, Sendable {
    case folderNotSelected
    case notADirectory
    case bookmarkUnavailable
    case bookmarkStale
    case securityScopeUnavailable
    case utf8EncodingFailed
    case pickerFailed(String)
    case writeFailed(String)

    var errorDescription: String? {
        switch self {
        case .folderNotSelected:
            "还没有选择 Obsidian 文件夹。"
        case .notADirectory:
            "请选择 Obsidian Vault 或其 Health 子文件夹，而不是单个文件。"
        case .bookmarkUnavailable:
            "保存的文件夹权限无效，请重新选择。"
        case .bookmarkStale:
            "文件夹位置已变化，无法继续访问。请重新选择。"
        case .securityScopeUnavailable:
            "无法获得该文件夹的访问权限，请重新选择。"
        case .utf8EncodingFailed:
            "无法把测试内容编码为 UTF-8。"
        case let .pickerFailed(message):
            "选择文件夹失败：\(message)"
        case let .writeFailed(message):
            "写入失败：\(message)"
        }
    }
}
