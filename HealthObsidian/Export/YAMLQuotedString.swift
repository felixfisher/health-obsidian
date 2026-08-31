//
//  YAMLQuotedString.swift
//  HealthObsidian
//

import Foundation

nonisolated enum YAMLQuotedString {
    static func quote(_ value: String) -> String {
        var escaped = "\""
        escaped.reserveCapacity(value.count + 2)
        for character in value {
            switch character {
            case "\\":
                escaped.append("\\\\")
            case "\"":
                escaped.append("\\\"")
            case "\n":
                escaped.append("\\n")
            case "\r":
                escaped.append("\\r")
            case "\t":
                escaped.append("\\t")
            default:
                escaped.append(character)
            }
        }
        escaped.append("\"")
        return escaped
    }

    static func decimal(_ value: Double, maximumFractionDigits: Int = 6) -> String? {
        guard value.isFinite, value >= 0 else {
            return nil
        }

        let digits = min(max(maximumFractionDigits, 0), 16)
        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.numberStyle = .decimal
        formatter.usesGroupingSeparator = false
        formatter.minimumFractionDigits = 0
        formatter.maximumFractionDigits = digits
        formatter.decimalSeparator = "."
        formatter.roundingMode = .halfEven

        guard let text = formatter.string(from: NSNumber(value: value)), !text.isEmpty else {
            return nil
        }
        let normalized = text.lowercased()
        guard !normalized.contains("nan"), !normalized.contains("inf") else {
            return nil
        }
        return text
    }
}
