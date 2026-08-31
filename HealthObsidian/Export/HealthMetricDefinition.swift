//
//  HealthMetricDefinition.swift
//  HealthObsidian
//

import Foundation

nonisolated enum NoteLanguage: String, Codable, CaseIterable, Sendable {
    case chinese
    case english

    var locale: Locale {
        switch self {
        case .chinese: Locale(identifier: "zh_CN")
        case .english: Locale(identifier: "en_US")
        }
    }

    var displayName: String {
        switch self {
        case .chinese: "中文"
        case .english: "English"
        }
    }

    var noDataText: String {
        switch self {
        case .chinese: "无数据"
        case .english: "No data"
        }
    }
}

nonisolated enum MetricUnit: String, Codable, CaseIterable, Sendable {
    case none
    case kilometer = "km"
    case mile = "mi"
    case centimeter = "cm"
    case inch = "in"
    case kilometerPerHour = "kmh"
    case kilocalorie = "kcal"
    case beatPerMinute = "bpm"
    case decibel = "db"
    case second = "s"
    case hour = "h"
    case kilogram = "kg"
    case pound = "lb"

    var displaySymbol: String {
        switch self {
        case .none: ""
        case .kilometer: "km"
        case .mile: "mi"
        case .centimeter: "cm"
        case .inch: "in"
        case .kilometerPerHour: "km/h"
        case .kilocalorie: "kcal"
        case .beatPerMinute: "bpm"
        case .decibel: "dB"
        case .second: "s"
        case .hour: "h"
        case .kilogram: "kg"
        case .pound: "lb"
        }
    }

    var usesDecimalPlaces: Bool {
        switch self {
        case .none, .second:
            false
        case .kilometer, .mile, .centimeter, .inch, .kilometerPerHour, .kilocalorie,
             .beatPerMinute, .decibel, .hour, .kilogram, .pound:
            true
        }
    }
}

nonisolated enum HealthMetricGroup: String, CaseIterable, Sendable {
    case metadata
    case activity
    case mobility
    case heart
    case hearing
    case sleep
    case body
    case checkIn
    case warnings

    var settingsTitle: String {
        switch self {
        case .metadata: "元数据"
        case .activity: "活动"
        case .mobility: "步态"
        case .heart: "心率"
        case .hearing: "听力"
        case .sleep: "睡眠"
        case .body: "体重"
        case .checkIn: "身体感受"
        case .warnings: "警告"
        }
    }

    func sectionTitle(language: NoteLanguage, activityDate: String) -> String {
        switch (self, language) {
        case (.activity, .english): "Activity · \(activityDate)"
        case (.activity, .chinese): "活动 · \(activityDate)"
        case (.mobility, .english): "Mobility"
        case (.mobility, .chinese): "步态"
        case (.heart, .english): "Heart"
        case (.heart, .chinese): "心率"
        case (.hearing, .english): "Hearing"
        case (.hearing, .chinese): "听力"
        case (.sleep, .english): "Sleep"
        case (.sleep, .chinese): "睡眠"
        case (.body, .english): "Body"
        case (.body, .chinese): "身体"
        case (.checkIn, .english): "Body Check-in"
        case (.checkIn, .chinese): "身体感受"
        case (.warnings, .english): "Warnings"
        case (.warnings, .chinese): "警告"
        case (.metadata, .english): "Metadata"
        case (.metadata, .chinese): "元数据"
        }
    }

    var metricIDs: [HealthMetricID] {
        HealthMetricID.allCases.filter { $0.group == self }
    }
}

nonisolated enum HealthMetricID: String, Codable, CaseIterable, Sendable {
    case date
    case activityDate = "activity_date"
    case generatedAt = "generated_at"
    case source
    case steps
    case walkingRunningDistance = "walking_running_distance"
    case restingEnergy = "resting_energy"
    case flightsClimbed = "flights_climbed"
    case walkingStepLength = "walking_step_length"
    case walkingSpeed = "walking_speed"
    case heartRateMin = "heart_rate_min"
    case heartRateAvg = "heart_rate_avg"
    case heartRateMax = "heart_rate_max"
    case restingHeartRate = "resting_heart_rate"
    case restingHeartRateMeasuredAt = "resting_heart_rate_measured_at"
    case headphoneAudioExposure = "headphone_audio_exposure"
    case sleepStart = "sleep_start"
    case sleepEnd = "sleep_end"
    case sleepTotal = "sleep_total"
    case sleepCore = "sleep_core"
    case sleepDeep = "sleep_deep"
    case sleepREM = "sleep_rem"
    case sleepAwake = "sleep_awake"
    case sleepUnspecified = "sleep_unspecified"
    case sleepSource = "sleep_source"
    case bodyWeight = "body_weight"
    case bodyWeightMeasuredAt = "body_weight_measured_at"
    case energyLevel = "energy_level"
    case mood
    case discomfort
    case discomfortNote = "discomfort_note"
    case alcohol
    case coffeeCups = "coffee_cups"
    case exerciseFeeling = "exercise_feeling"
    case dailyNote = "daily_note"
    case warnings

    var group: HealthMetricGroup {
        switch self {
        case .date, .activityDate, .generatedAt, .source:
            .metadata
        case .steps, .walkingRunningDistance, .restingEnergy, .flightsClimbed:
            .activity
        case .walkingStepLength, .walkingSpeed:
            .mobility
        case .heartRateMin, .heartRateAvg, .heartRateMax, .restingHeartRate, .restingHeartRateMeasuredAt:
            .heart
        case .headphoneAudioExposure:
            .hearing
        case .sleepStart, .sleepEnd, .sleepTotal, .sleepCore, .sleepDeep, .sleepREM, .sleepAwake, .sleepUnspecified, .sleepSource:
            .sleep
        case .bodyWeight, .bodyWeightMeasuredAt:
            .body
        case .energyLevel, .mood, .discomfort, .discomfortNote, .alcohol, .coffeeCups, .exerciseFeeling, .dailyNote:
            .checkIn
        case .warnings:
            .warnings
        }
    }

    var defaultYAMLKey: String {
        switch self {
        case .date: "date"
        case .activityDate: "activity_date"
        case .generatedAt: "generated_at"
        case .source: "source"
        case .steps: "steps"
        case .walkingRunningDistance: "walking_running_distance_km"
        case .restingEnergy: "resting_energy_kcal"
        case .flightsClimbed: "flights_climbed"
        case .walkingStepLength: "walking_step_length_cm"
        case .walkingSpeed: "walking_speed_kmh"
        case .heartRateMin: "heart_rate_min_bpm"
        case .heartRateAvg: "heart_rate_avg_bpm"
        case .heartRateMax: "heart_rate_max_bpm"
        case .restingHeartRate: "resting_heart_rate_bpm"
        case .restingHeartRateMeasuredAt: "resting_heart_rate_measured_at"
        case .headphoneAudioExposure: "headphone_audio_exposure_db"
        case .sleepStart: "sleep_start"
        case .sleepEnd: "sleep_end"
        case .sleepTotal: "sleep_total_seconds"
        case .sleepCore: "sleep_core_seconds"
        case .sleepDeep: "sleep_deep_seconds"
        case .sleepREM: "sleep_rem_seconds"
        case .sleepAwake: "sleep_awake_seconds"
        case .sleepUnspecified: "sleep_asleep_unspecified_seconds"
        case .sleepSource: "sleep_source"
        case .bodyWeight: "body_weight_kg"
        case .bodyWeightMeasuredAt: "body_weight_measured_at"
        case .energyLevel: "energy_level"
        case .mood: "mood"
        case .discomfort: "discomfort"
        case .discomfortNote: "discomfort_note"
        case .alcohol: "alcohol"
        case .coffeeCups: "coffee_cups"
        case .exerciseFeeling: "exercise_feeling"
        case .dailyNote: "daily_note"
        case .warnings: "warnings"
        }
    }

    var canonicalUnit: MetricUnit {
        switch self {
        case .walkingRunningDistance: .kilometer
        case .walkingStepLength: .centimeter
        case .walkingSpeed: .kilometerPerHour
        case .restingEnergy: .kilocalorie
        case .heartRateMin, .heartRateAvg, .heartRateMax, .restingHeartRate: .beatPerMinute
        case .headphoneAudioExposure: .decibel
        case .sleepTotal, .sleepCore, .sleepDeep, .sleepREM, .sleepAwake, .sleepUnspecified: .second
        case .bodyWeight: .kilogram
        default: .none
        }
    }

    var defaultUnit: MetricUnit { canonicalUnit }

    var supportedUnits: [MetricUnit] {
        switch self {
        case .walkingRunningDistance: [.kilometer, .mile]
        case .walkingStepLength: [.centimeter, .inch]
        case .bodyWeight: [.kilogram, .pound]
        case .sleepTotal, .sleepCore, .sleepDeep, .sleepREM, .sleepAwake, .sleepUnspecified:
            [.second, .hour]
        case .walkingSpeed: [.kilometerPerHour]
        case .restingEnergy: [.kilocalorie]
        case .heartRateMin, .heartRateAvg, .heartRateMax, .restingHeartRate: [.beatPerMinute]
        case .headphoneAudioExposure: [.decibel]
        default: [.none]
        }
    }

    var defaultDecimalPlaces: Int {
        switch self {
        case .walkingRunningDistance: 2
        case .restingEnergy: 1
        case .walkingStepLength: 1
        case .walkingSpeed: 2
        case .heartRateMin, .heartRateAvg, .heartRateMax, .restingHeartRate: 1
        case .headphoneAudioExposure: 1
        case .bodyWeight: 2
        case .sleepTotal, .sleepCore, .sleepDeep, .sleepREM, .sleepAwake, .sleepUnspecified: 1
        default: 0
        }
    }

    var defaultEnabled: Bool { true }

    var settingsTitle: String {
        switch self {
        case .date: "日报日期"
        case .activityDate: "活动日期"
        case .generatedAt: "生成时间"
        case .source: "数据来源"
        case .steps: "步数"
        case .walkingRunningDistance: "步行+跑步距离"
        case .restingEnergy: "静息能量"
        case .flightsClimbed: "爬楼层数"
        case .walkingStepLength: "步长"
        case .walkingSpeed: "步行速度"
        case .heartRateMin: "最低心率"
        case .heartRateAvg: "平均心率"
        case .heartRateMax: "最高心率"
        case .restingHeartRate: "静息心率"
        case .restingHeartRateMeasuredAt: "静息心率测量时间"
        case .headphoneAudioExposure: "耳机音频暴露"
        case .sleepStart: "入睡时间"
        case .sleepEnd: "醒来时间"
        case .sleepTotal: "总睡眠"
        case .sleepCore: "核心睡眠"
        case .sleepDeep: "深度睡眠"
        case .sleepREM: "REM"
        case .sleepAwake: "清醒"
        case .sleepUnspecified: "未分类睡眠"
        case .sleepSource: "睡眠来源"
        case .bodyWeight: "体重"
        case .bodyWeightMeasuredAt: "体重测量时间"
        case .energyLevel: "精力"
        case .mood: "心情"
        case .discomfort: "不适"
        case .discomfortNote: "不适备注"
        case .alcohol: "饮酒"
        case .coffeeCups: "咖啡"
        case .exerciseFeeling: "运动感受"
        case .dailyNote: "当日备注"
        case .warnings: "警告"
        }
    }

    func bodyLabel(language: NoteLanguage) -> String {
        switch (self, language) {
        case (.steps, .english): "Steps"
        case (.steps, .chinese): "步数"
        case (.walkingRunningDistance, .english): "Walking + Running Distance"
        case (.walkingRunningDistance, .chinese): "步行 + 跑步距离"
        case (.restingEnergy, .english): "Resting Energy"
        case (.restingEnergy, .chinese): "静息能量"
        case (.flightsClimbed, .english): "Flights Climbed"
        case (.flightsClimbed, .chinese): "爬楼层数"
        case (.walkingStepLength, .english): "Walking Step Length"
        case (.walkingStepLength, .chinese): "步长"
        case (.walkingSpeed, .english): "Walking Speed"
        case (.walkingSpeed, .chinese): "步行速度"
        case (.heartRateMin, .english): "Heart Rate Min"
        case (.heartRateMin, .chinese): "最低心率"
        case (.heartRateAvg, .english): "Heart Rate Avg"
        case (.heartRateAvg, .chinese): "平均心率"
        case (.heartRateMax, .english): "Heart Rate Max"
        case (.heartRateMax, .chinese): "最高心率"
        case (.restingHeartRate, .english): "Resting Heart Rate"
        case (.restingHeartRate, .chinese): "静息心率"
        case (.restingHeartRateMeasuredAt, .english): "Resting Heart Rate Measured At"
        case (.restingHeartRateMeasuredAt, .chinese): "静息心率测量时间"
        case (.headphoneAudioExposure, .english): "Headphone Audio Exposure"
        case (.headphoneAudioExposure, .chinese): "耳机音频暴露"
        case (.sleepStart, .english): "Sleep Start"
        case (.sleepStart, .chinese): "入睡"
        case (.sleepEnd, .english): "Sleep End"
        case (.sleepEnd, .chinese): "醒来"
        case (.sleepTotal, .english): "Total"
        case (.sleepTotal, .chinese): "总计"
        case (.sleepCore, .english): "Core"
        case (.sleepCore, .chinese): "核心"
        case (.sleepDeep, .english): "Deep"
        case (.sleepDeep, .chinese): "深睡"
        case (.sleepREM, .english): "REM"
        case (.sleepREM, .chinese): "REM"
        case (.sleepAwake, .english): "Awake"
        case (.sleepAwake, .chinese): "清醒"
        case (.sleepUnspecified, .english): "Unspecified"
        case (.sleepUnspecified, .chinese): "未分类"
        case (.sleepSource, .english): "Source"
        case (.sleepSource, .chinese): "来源"
        case (.bodyWeight, .english): "Weight"
        case (.bodyWeight, .chinese): "体重"
        case (.bodyWeightMeasuredAt, .english): "Weight Measured At"
        case (.bodyWeightMeasuredAt, .chinese): "体重测量时间"
        case (.energyLevel, .english): "Energy"
        case (.energyLevel, .chinese): "精力"
        case (.mood, .english): "Mood"
        case (.mood, .chinese): "心情"
        case (.discomfort, .english): "Discomfort"
        case (.discomfort, .chinese): "不适"
        case (.discomfortNote, .english): "Discomfort note"
        case (.discomfortNote, .chinese): "不适说明"
        case (.alcohol, .english): "Alcohol"
        case (.alcohol, .chinese): "饮酒"
        case (.coffeeCups, .english): "Coffee"
        case (.coffeeCups, .chinese): "咖啡"
        case (.exerciseFeeling, .english): "Exercise feeling"
        case (.exerciseFeeling, .chinese): "运动感受"
        case (.dailyNote, .english): "Note"
        case (.dailyNote, .chinese): "备注"
        default:
            settingsTitle
        }
    }
}

nonisolated enum MetricRawValue: Equatable, Sendable {
    case missing
    case int(Int)
    case double(Double)
    case string(String)
    case date(Date)
    case list([String])
}

nonisolated enum HealthMetricValue {
    static func raw(_ id: HealthMetricID, from health: DailyHealth) -> MetricRawValue {
        switch id {
        case .date, .activityDate, .generatedAt:
            .missing
        case .source:
            string(health.source)
        case .steps:
            int(health.activity.steps)
        case .walkingRunningDistance:
            double(health.activity.walkingRunningDistanceKm)
        case .restingEnergy:
            double(health.activity.restingEnergyKcal)
        case .flightsClimbed:
            int(health.activity.flightsClimbed)
        case .walkingStepLength:
            double(health.mobility.walkingStepLengthCm)
        case .walkingSpeed:
            double(health.mobility.walkingSpeedKmh)
        case .heartRateMin:
            double(health.heart.heartRateMinBpm)
        case .heartRateAvg:
            double(health.heart.heartRateAvgBpm)
        case .heartRateMax:
            double(health.heart.heartRateMaxBpm)
        case .restingHeartRate:
            double(health.heart.restingHeartRateBpm)
        case .restingHeartRateMeasuredAt:
            date(health.heart.restingHeartRateMeasuredAt)
        case .headphoneAudioExposure:
            double(health.hearing.headphoneAudioExposureDb)
        case .sleepStart:
            date(health.sleep?.sleepStart)
        case .sleepEnd:
            date(health.sleep?.sleepEnd)
        case .sleepTotal:
            duration(health.sleep?.totalSleepSeconds)
        case .sleepCore:
            duration(health.sleep?.coreSeconds)
        case .sleepDeep:
            duration(health.sleep?.deepSeconds)
        case .sleepREM:
            duration(health.sleep?.remSeconds)
        case .sleepAwake:
            duration(health.sleep?.awakeSeconds)
        case .sleepUnspecified:
            duration(health.sleep?.unspecifiedSeconds)
        case .sleepSource:
            string(health.sleep?.sourceLabel)
        case .bodyWeight:
            double(health.body.weightKg)
        case .bodyWeightMeasuredAt:
            date(health.body.measuredAt)
        case .energyLevel:
            int(health.checkIn?.normalized().energyLevel)
        case .mood:
            string(health.checkIn?.normalized().mood?.rawValue)
        case .discomfort:
            string(health.checkIn?.normalized().discomfort?.rawValue)
        case .discomfortNote:
            string(health.checkIn?.normalized().discomfortNote)
        case .alcohol:
            string(health.checkIn?.normalized().alcohol?.rawValue)
        case .coffeeCups:
            int(health.checkIn?.normalized().coffeeCups)
        case .exerciseFeeling:
            string(health.checkIn?.normalized().exerciseFeeling?.rawValue)
        case .dailyNote:
            string(health.checkIn?.normalized().dailyNote)
        case .warnings:
            .list(health.warnings)
        }
    }

    static func convert(_ value: Double, from canonical: MetricUnit, to unit: MetricUnit) -> Double? {
        guard let valid = HealthValueNormalizer.nonNegativeFinite(value) else {
            return nil
        }
        if canonical == unit {
            return valid
        }
        let converted: Double?
        switch (canonical, unit) {
        case (.kilometer, .mile):
            converted = valid / 1.609344
        case (.centimeter, .inch):
            converted = valid / 2.54
        case (.kilogram, .pound):
            converted = valid * 2.2046226218487757
        case (.second, .hour):
            converted = valid / 3_600
        default:
            return nil
        }
        guard let converted, converted.isFinite, converted >= 0 else {
            return nil
        }
        return converted
    }

    private static func int(_ value: Int?) -> MetricRawValue {
        guard let value else {
            return .missing
        }
        return .int(value)
    }

    private static func double(_ value: Double?) -> MetricRawValue {
        guard let value, YAMLQuotedString.decimal(value) != nil else {
            return .missing
        }
        return .double(value)
    }

    private static func duration(_ value: TimeInterval?) -> MetricRawValue {
        guard let total = HealthValueNormalizer.intDurationSeconds(value) else {
            return .missing
        }
        return .double(Double(total))
    }

    private static func string(_ value: String?) -> MetricRawValue {
        guard let value, !value.isEmpty else {
            return .missing
        }
        return .string(value)
    }

    private static func date(_ value: Date?) -> MetricRawValue {
        guard let value else {
            return .missing
        }
        return .date(value)
    }
}
