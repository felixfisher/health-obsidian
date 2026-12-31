//
//  NoteWriteError.swift
//  HealthObsidian
//

import Foundation

nonisolated enum NoteWriteError: LocalizedError, Equatable, Sendable {
    case invalidPath(String)
    case pathEscapesRoot
    case emptyTemplate
    case unclosedToken
    case unknownToken(String)
    case invalidYAMLKey(String)
    case duplicateYAMLKey(String)
    case invalidDecimalPlaces
    case unsupportedUnit(String)
    case malformedMarkers(String)
    case fileNotUTF8
    case writeFailed(String)

    var errorDescription: String? {
        switch self {
        case let .invalidPath(detail):
            return "路径模板无效：\(detail)"
        case .pathEscapesRoot:
            return "解析后的文件路径会离开所选 Vault 根目录，已拒绝写入。"
        case .emptyTemplate:
            return "正文模板不能为空。"
        case .unclosedToken:
            return "正文模板有未闭合的 {{token}}，请补全后再保存。"
        case let .unknownToken(token):
            let name = token.isEmpty ? "空标记" : token
            return "正文模板含有未知标记 {{\(name)}}。v1 只支持 date、activity_date、generated_at、activity、mobility、heart、hearing、sleep、body、check_in、warnings。"
        case let .invalidYAMLKey(key):
            return "YAML key「\(key)」无效。需要非空、且符合 [A-Za-z_][A-Za-z0-9_-]*。"
        case let .duplicateYAMLKey(key):
            return "YAML key「\(key)」重复。每个指标必须使用唯一 key。"
        case .invalidDecimalPlaces:
            return "小数位必须是 0 到 3。"
        case let .unsupportedUnit(detail):
            return "该指标不支持这个单位。\(detail)"
        case let .malformedMarkers(detail):
            return "已停止写入，以免覆盖日记内容。\(detail)"
        case .fileNotUTF8:
            return "目标笔记不是合法 UTF-8 文本，已停止写入。"
        case let .writeFailed(message):
            return "写入失败：\(message)"
        }
    }
}
