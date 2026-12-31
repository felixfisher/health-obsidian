//
//  HealthAnalysisModels.swift
//  HealthObsidian
//

import Foundation

nonisolated struct MetricBaselineStats: Codable, Equatable, Sendable {
    var mean: Double
    var stdDev: Double?
    var sampleCount: Int
    var windowDays: Int
}

nonisolated struct HealthBaselineContext: Codable, Equatable, Sendable {
    static let defaultSleepTargetSeconds: TimeInterval = 7.5 * 3_600
    static let defaultWindowDays = 60

    var hrvBaseline: MetricBaselineStats?
    var restingHeartRateBaseline: MetricBaselineStats?
    var activeEnergyBaseline: MetricBaselineStats?
    var sleepDurationBaselineSeconds: MetricBaselineStats?
    var recentSleepDurationsSeconds: [TimeInterval]
    var sleepTargetSeconds: TimeInterval

    init(
        hrvBaseline: MetricBaselineStats? = nil,
        restingHeartRateBaseline: MetricBaselineStats? = nil,
        activeEnergyBaseline: MetricBaselineStats? = nil,
        sleepDurationBaselineSeconds: MetricBaselineStats? = nil,
        recentSleepDurationsSeconds: [TimeInterval] = [],
        sleepTargetSeconds: TimeInterval = HealthBaselineContext.defaultSleepTargetSeconds
    ) {
        self.hrvBaseline = hrvBaseline
        self.restingHeartRateBaseline = restingHeartRateBaseline
        self.activeEnergyBaseline = activeEnergyBaseline
        self.sleepDurationBaselineSeconds = sleepDurationBaselineSeconds
        self.recentSleepDurationsSeconds = recentSleepDurationsSeconds
        self.sleepTargetSeconds = sleepTargetSeconds
    }

    var maxSampleCount: Int {
        [
            hrvBaseline?.sampleCount ?? 0,
            restingHeartRateBaseline?.sampleCount ?? 0,
            activeEnergyBaseline?.sampleCount ?? 0,
            sleepDurationBaselineSeconds?.sampleCount ?? 0
        ].max() ?? 0
    }
}

nonisolated enum RecoveryStatus: String, Codable, CaseIterable, Sendable {
    case optimal
    case moderate
    case low

    func displayName(language: NoteLanguage) -> String {
        switch (self, language) {
        case (.optimal, .chinese): "高恢复"
        case (.optimal, .english): "Optimal"
        case (.moderate, .chinese): "适中恢复"
        case (.moderate, .english): "Moderate"
        case (.low, .chinese): "需休整"
        case (.low, .english): "Low"
        }
    }

    func guidance(language: NoteLanguage) -> String {
        switch (self, language) {
        case (.optimal, .chinese): "身体状态充沛，适合安排高强度训练或重点突破。"
        case (.optimal, .english): "Well recovered — good day to push intensity or tackle a key workout."
        case (.moderate, .chinese): "恢复状态平稳，建议维持常规节奏和中等强度活动。"
        case (.moderate, .english): "Steady readiness — aim for balanced training and sustainable effort."
        case (.low, .chinese): "恢复偏低，建议以轻松活动、拉伸和早睡为主。"
        case (.low, .english): "Recovery is suppressed — prioritize active recovery, mobility, and earlier sleep."
        }
    }
}

nonisolated enum StressLevel: String, Codable, CaseIterable, Sendable {
    case low
    case moderate
    case elevated
    case high

    func displayName(language: NoteLanguage) -> String {
        switch (self, language) {
        case (.low, .chinese): "低压力"
        case (.low, .english): "Low"
        case (.moderate, .chinese): "适中"
        case (.moderate, .english): "Moderate"
        case (.elevated, .chinese): "偏高"
        case (.elevated, .english): "Elevated"
        case (.high, .chinese): "高压力"
        case (.high, .english): "High"
        }
    }
}

nonisolated struct TargetExertionZone: Codable, Equatable, Sendable {
    var min: Double
    var max: Double

    func formattedText(locale: Locale = Locale(identifier: "en_US_POSIX")) -> String {
        let low = min.formatted(.number.precision(.fractionLength(1)).locale(locale))
        let high = max.formatted(.number.precision(.fractionLength(1)).locale(locale))
        return "\(low) – \(high)"
    }
}

nonisolated enum AnalysisInsight: Codable, Equatable, Sendable {
    case recoveryOptimal(zone: TargetExertionZone)
    case recoveryModerate(zone: TargetExertionZone)
    case recoveryLow(zone: TargetExertionZone)
    case hrvAboveBaseline(deltaPct: Double)
    case hrvBelowBaseline(deltaPct: Double)
    case rhrElevated(deltaBpm: Double)
    case rhrLowered(deltaBpm: Double)
    case sleepDebtHigh(minutes: Int)
    case restorativeSleepStrong(percent: Double)
    case stressElevated(level: StressLevel)
    case baselineCalibrating(sampleDays: Int)

    func text(language: NoteLanguage) -> String {
        switch (self, language) {
        case let (.recoveryOptimal(zone), .chinese):
            return "今日恢复度良好，推荐目标负荷区间 \(zone.formattedText())，适合安排高强度训练。"
        case let (.recoveryOptimal(zone), .english):
            return "Strong recovery today. Target exertion zone is \(zone.formattedText()) — ready for harder effort."
        case let (.recoveryModerate(zone), .chinese):
            return "今日恢复度适中，推荐目标负荷区间 \(zone.formattedText())，保持稳健训练节奏。"
        case let (.recoveryModerate(zone), .english):
            return "Moderate recovery today. Target exertion zone is \(zone.formattedText()) — aim for steady maintenance."
        case let (.recoveryLow(zone), .chinese):
            return "今日恢复偏低，建议将负荷控制在 \(zone.formattedText()) 内，优先休息与放松。"
        case let (.recoveryLow(zone), .english):
            return "Recovery is low today. Keep exertion within \(zone.formattedText()) and focus on rest."
        case let (.hrvAboveBaseline(delta), .chinese):
            return "HRV 高于个人基线 +\(Int(delta.rounded()))%，自主神经恢复信号积极。"
        case let (.hrvAboveBaseline(delta), .english):
            return "HRV is +\(Int(delta.rounded()))% above your baseline, indicating strong autonomic readiness."
        case let (.hrvBelowBaseline(delta), .chinese):
            return "HRV 低于个人基线 \(Int(delta.rounded()))%，注意排查熬夜、饮酒或训练过载。"
        case let (.hrvBelowBaseline(delta), .english):
            return "HRV is \(Int(delta.rounded()))% below your baseline — watch for fatigue, late sleep, or overload."
        case let (.rhrElevated(delta), .chinese):
            return String(format: "静息心率高于基线 +%.1f bpm，身体可能仍在消化压力或疲劳。", delta)
        case let (.rhrElevated(delta), .english):
            return String(format: "Resting HR is +%.1f bpm above baseline, suggesting lingering strain or stress.", delta)
        case let (.rhrLowered(delta), .chinese):
            return String(format: "静息心率低于基线 %.1f bpm，心血管恢复效率表现良好。", delta)
        case let (.rhrLowered(delta), .english):
            return String(format: "Resting HR is %.1f bpm below baseline, reflecting efficient cardiovascular recovery.", delta)
        case let (.sleepDebtHigh(minutes), .chinese):
            let hours = minutes / 60
            let mins = minutes % 60
            if hours > 0 {
                return "近 7 日累计睡眠债约 \(hours)小时\(mins)分钟，建议今晚提前 30–60 分钟入睡。"
            }
            return "近 7 日累计睡眠债约 \(mins)分钟，建议注意补觉。"
        case let (.sleepDebtHigh(minutes), .english):
            let hours = minutes / 60
            let mins = minutes % 60
            let formatted = hours > 0 ? "\(hours)h \(mins)m" : "\(mins)m"
            return "7-day sleep debt is \(formatted) — consider turning in 30–60 minutes earlier tonight."
        case let (.restorativeSleepStrong(percent), .chinese):
            return "深睡 + REM 修复性睡眠占比达 \(Int(percent.rounded()))%，夜间修复质量出色。"
        case let (.restorativeSleepStrong(percent), .english):
            return "Restorative sleep (Deep + REM) reached \(Int(percent.rounded()))%, supporting high-quality overnight recovery."
        case let (.stressElevated(level), .chinese):
            return "静息心血管压力处于\(level.displayName(language: .chinese))状态，建议穿插短暂深呼吸或散步减压。"
        case let (.stressElevated(level), .english):
            return "Cardiovascular stress is \(level.displayName(language: .english).lowercased()) — consider brief breathing breaks or light decompression."
        case let (.baselineCalibrating(days), .chinese):
            return "个人滚动基线校准中（已采样 \(days) 天），累计满 7 天后评分将更贴合你的个体体质。"
        case let (.baselineCalibrating(days), .english):
            return "Personal rolling baseline is calibrating (\(days) day(s) sampled); scores adapt more closely after 7+ days."
        }
    }
}

nonisolated struct DailyHealthAnalysis: Codable, Equatable, Sendable {
    var recoveryScore: Int?
    var recoveryStatus: RecoveryStatus?
    var exertionScore: Double?
    var targetExertionZone: TargetExertionZone?
    var sleepScore: Int?
    var sleepEfficiencyPct: Double?
    var restorativeSleepPct: Double?
    var sleepDebtMinutes: Int?
    var bodyBattery: Int?
    var stressScore: Int?
    var stressLevel: StressLevel?
    var hrvBaselineMs: Double?
    var rhrBaselineBpm: Double?
    var hrvDeltaPct: Double?
    var rhrDeltaBpm: Double?
    var baselineSampleDays: Int
    var insights: [AnalysisInsight]

    init(
        recoveryScore: Int? = nil,
        recoveryStatus: RecoveryStatus? = nil,
        exertionScore: Double? = nil,
        targetExertionZone: TargetExertionZone? = nil,
        sleepScore: Int? = nil,
        sleepEfficiencyPct: Double? = nil,
        restorativeSleepPct: Double? = nil,
        sleepDebtMinutes: Int? = nil,
        bodyBattery: Int? = nil,
        stressScore: Int? = nil,
        stressLevel: StressLevel? = nil,
        hrvBaselineMs: Double? = nil,
        rhrBaselineBpm: Double? = nil,
        hrvDeltaPct: Double? = nil,
        rhrDeltaBpm: Double? = nil,
        baselineSampleDays: Int = 0,
        insights: [AnalysisInsight] = []
    ) {
        self.recoveryScore = recoveryScore
        self.recoveryStatus = recoveryStatus
        self.exertionScore = exertionScore
        self.targetExertionZone = targetExertionZone
        self.sleepScore = sleepScore
        self.sleepEfficiencyPct = sleepEfficiencyPct
        self.restorativeSleepPct = restorativeSleepPct
        self.sleepDebtMinutes = sleepDebtMinutes
        self.bodyBattery = bodyBattery
        self.stressScore = stressScore
        self.stressLevel = stressLevel
        self.hrvBaselineMs = hrvBaselineMs
        self.rhrBaselineBpm = rhrBaselineBpm
        self.hrvDeltaPct = hrvDeltaPct
        self.rhrDeltaBpm = rhrDeltaBpm
        self.baselineSampleDays = baselineSampleDays
        self.insights = insights
    }

    var hasAnyMetric: Bool {
        recoveryScore != nil
            || exertionScore != nil
            || sleepScore != nil
            || sleepEfficiencyPct != nil
            || restorativeSleepPct != nil
            || sleepDebtMinutes != nil
            || bodyBattery != nil
            || stressScore != nil
            || hrvBaselineMs != nil
            || rhrBaselineBpm != nil
    }
}

nonisolated struct DailyAnalysisSnapshot: Codable, Equatable, Sendable, Identifiable {
    var dayKey: String
    var recoveryScore: Int?
    var exertionScore: Double?
    var sleepScore: Int?
    var bodyBattery: Int?
    var stressScore: Int?
    var hrvMs: Double?
    var restingHeartRateBpm: Double?
    var sleepTotalSeconds: TimeInterval?
    var updatedAt: Date

    var id: String { dayKey }
}

nonisolated enum LifestyleFactorKind: String, Codable, CaseIterable, Sendable, Identifiable {
    case alcohol
    case highCaffeine
    case discomfort
    case greatWorkout

    var id: String { rawValue }

    func title(language: NoteLanguage) -> String {
        switch (self, language) {
        case (.alcohol, .chinese): "饮酒"
        case (.alcohol, .english): "Alcohol"
        case (.highCaffeine, .chinese): "咖啡 ≥ 2 杯"
        case (.highCaffeine, .english): "Coffee ≥ 2 cups"
        case (.discomfort, .chinese): "身体不适"
        case (.discomfort, .english): "Discomfort"
        case (.greatWorkout, .chinese): "运动状态佳"
        case (.greatWorkout, .english): "Great Workout"
        }
    }

    var systemImage: String {
        switch self {
        case .alcohol: "wineglass"
        case .highCaffeine: "cup.and.saucer"
        case .discomfort: "bandage"
        case .greatWorkout: "figure.run"
        }
    }
}

nonisolated struct LifestyleImpactItem: Equatable, Sendable, Identifiable {
    static let minimumGroupSamples = 2

    var factor: LifestyleFactorKind
    var exposedDays: Int
    var controlDays: Int
    var recoveryDelta: Double?
    var sleepScoreDelta: Double?
    var hrvDeltaMs: Double?

    var id: LifestyleFactorKind { factor }

    var hasSufficientData: Bool {
        exposedDays >= Self.minimumGroupSamples && controlDays >= Self.minimumGroupSamples
    }
}
