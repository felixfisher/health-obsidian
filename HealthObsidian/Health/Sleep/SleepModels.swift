//
//  SleepModels.swift
//  HealthObsidian
//

import Foundation

nonisolated enum SleepStage: String, Equatable, Sendable {
    case inBed
    case awake
    case unspecified
    case core
    case deep
    case rem

    var isAsleep: Bool {
        switch self {
        case .core, .deep, .rem, .unspecified:
            true
        case .inBed, .awake:
            false
        }
    }

    /// 同一来源内不同阶段重叠时，数字更大的阶段保留。
    /// 保守策略：Awake > Deep > REM > Core > Unspecified > InBed。
    /// 清醒与睡着重叠时记为清醒，避免把醒着的时间算进 total_sleep。
    /// InBed 永远不计入 total_sleep。
    var conflictPriority: Int {
        switch self {
        case .awake: 5
        case .deep: 4
        case .rem: 3
        case .core: 2
        case .unspecified: 1
        case .inBed: 0
        }
    }
}

nonisolated struct SleepSampleInput: Equatable, Sendable {
    var start: Date
    var end: Date
    var stage: SleepStage
    var sourceID: String
    var sourceLabel: String
    var isAppleWatch: Bool
}

nonisolated struct SleepSourceIdentity: Equatable, Sendable {
    var bundleIdentifier: String?
    var productType: String?
    var deviceName: String?
    var deviceModel: String?
    var manufacturer: String?

    var groupingID: String {
        [
            bundleIdentifier ?? "",
            productType ?? "",
            deviceModel ?? "",
            deviceName ?? ""
        ].joined(separator: "|")
    }

    var displayLabel: String {
        if let deviceName, !deviceName.isEmpty {
            return deviceName
        }
        if let productType, !productType.isEmpty {
            return productType
        }
        if let bundleIdentifier, !bundleIdentifier.isEmpty {
            return bundleIdentifier
        }
        return "Unknown"
    }
}

nonisolated enum AppleWatchSourceDetector {
    static func isAppleWatch(_ identity: SleepSourceIdentity) -> Bool {
        let product = identity.productType?.lowercased() ?? ""
        let model = identity.deviceModel?.lowercased() ?? ""
        let name = identity.deviceName?.lowercased() ?? ""
        let manufacturer = identity.manufacturer?.lowercased() ?? ""
        let bundle = identity.bundleIdentifier?.lowercased() ?? ""

        if product.hasPrefix("watch") {
            return true
        }
        if model == "watch" || model.hasPrefix("watch") {
            return true
        }
        if bundle.contains("nanosleep") {
            return true
        }
        if manufacturer.contains("apple") && (product.contains("watch") || model.contains("watch")) {
            return true
        }
        if bundle.hasPrefix("com.apple.") && product.hasPrefix("watch") {
            return true
        }
        // 不把本地化设备名当作充分条件，避免只靠 “Apple Watch” / “Apple 手表” 误判。
        _ = name
        return false
    }
}
