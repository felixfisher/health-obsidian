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
    case minute = "min"
    case beatPerMinute = "bpm"
    case millisecond = "ms"
    case vo2Max = "ml_kg_min"
    case breathsPerMinute = "rpm"
    case percent = "pct"
    case score = "score"
    case decibel = "db"
    case second = "s"
    case hour = "h"
    case kilogram = "kg"
    case pound = "lb"

    var displaySymbol: String {
        switch self {
        case .none, .score: ""
        case .kilometer: "km"
        case .mile: "mi"
        case .centimeter: "cm"
        case .inch: "in"
        case .kilometerPerHour: "km/h"
        case .kilocalorie: "kcal"
        case .minute: "min"
        case .beatPerMinute: "bpm"
        case .millisecond: "ms"
        case .vo2Max: "mL/kg·min"
        case .breathsPerMinute: "br/min"
        case .percent: "%"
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
             .minute, .beatPerMinute, .millisecond, .vo2Max, .breathsPerMinute,
             .percent, .score, .decibel, .hour, .kilogram, .pound:
            true
        }
    }
}

nonisolated enum HealthMetricGroup: String, CaseIterable, Sendable {
    case metadata
    case analysis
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
        case .analysis: "健康分析"
        case .activity: "活动"
        case .mobility: "步态"
        case .heart: "心率与心肺"
        case .hearing: "听力"
        case .sleep: "睡眠"
        case .body: "体重"
        case .checkIn: "身体感受"
        case .warnings: "警告"
        }
    }

    func sectionTitle(language: NoteLanguage, activityDate: String) -> String {
        switch (self, language) {
        case (.analysis, .english): "Health Analysis"
        case (.analysis, .chinese): "健康分析"
        case (.activity, .english): "Activity · \(activityDate)"
        case (.activity, .chinese): "活动 · \(activityDate)"
        case (.mobility, .english): "Mobility"
        case (.mobility, .chinese): "步态"
        case (.heart, .english): "Heart"
        case (.heart, .chinese): "心率与心肺"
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

    // Athlytic-style analysis metrics
    case recoveryScore = "recovery_score"
    case recoveryStatus = "recovery_status"
    case exertionScore = "exertion_score"
    case targetExertionMin = "target_exertion_min"
    case targetExertionMax = "target_exertion_max"
    case sleepScore = "sleep_score"
    case sleepEfficiency = "sleep_efficiency"
    case restorativeSleep = "restorative_sleep"
    case sleepDebt = "sleep_debt"
    case bodyBattery = "body_battery"
    case stressScore = "stress_score"
    case stressLevel = "stress_level"
    case hrvBaseline = "hrv_baseline"
    case rhrBaseline = "rhr_baseline"

    // Activity
    case steps
    case walkingRunningDistance = "walking_running_distance"
    case activeEnergy = "active_energy"
    case exerciseMinutes = "exercise_minutes"
    case restingEnergy = "resting_energy"
    case flightsClimbed = "flights_climbed"

    // Mobility
    case walkingStepLength = "walking_step_length"
    case walkingSpeed = "walking_speed"

    // Heart & Cardio
    case heartRateMin = "heart_rate_min"
    case heartRateAvg = "heart_rate_avg"
    case heartRateMax = "heart_rate_max"
    case restingHeartRate = "resting_heart_rate"
    case restingHeartRateMeasuredAt = "resting_heart_rate_measured_at"
    case hrv
    case vo2Max = "vo2_max"
    case vo2MaxMeasuredAt = "vo2_max_measured_at"
    case respiratoryRate = "respiratory_rate"
    case bloodOxygen = "blood_oxygen"

    // Hearing
    case headphoneAudioExposure = "headphone_audio_exposure"

    // Sleep
    case sleepStart = "sleep_start"
    case sleepEnd = "sleep_end"
    case sleepTotal = "sleep_total"
    case sleepCore = "sleep_core"
    case sleepDeep = "sleep_deep"
    case sleepREM = "sleep_rem"
    case sleepAwake = "sleep_awake"
    case sleepUnspecified = "sleep_unspecified"
    case sleepSource = "sleep_source"

    // Body
    case bodyWeight = "body_weight"
    case bodyWeightMeasuredAt = "body_weight_measured_at"

    // Check-in
    case energyLevel = "energy_level"
    case mood
    case discomfort
    case discomfortNote = "discomfort_note"
    case alcohol
    case coffeeCups = "coffee_cups"
    case exerciseFeeling = "exercise_feeling"
    case dailyNote = "daily_note"

    // Warnings
    case warnings

    var group: HealthMetricGroup {
        switch self {
        case .date, .activityDate, .generatedAt, .source:
            .metadata
        case .recoveryScore, .recoveryStatus, .exertionScore, .targetExertionMin, .targetExertionMax,
             .sleepScore, .sleepEfficiency, .restorativeSleep, .sleepDebt,
             .bodyBattery, .stressScore, .stressLevel, .hrvBaseline, .rhrBaseline:
            .analysis
        case .steps, .walkingRunningDistance, .activeEnergy, .exerciseMinutes, .restingEnergy, .flightsClimbed:
            .activity
        case .walkingStepLength, .walkingSpeed:
            .mobility
        case .heartRateMin, .heartRateAvg, .heartRateMax, .restingHeartRate, .restingHeartRateMeasuredAt,
             .hrv, .vo2Max, .vo2MaxMeasuredAt, .respiratoryRate, .bloodOxygen:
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
        case .recoveryScore: "recovery_score"
        case .recoveryStatus: "recovery_status"
        case .exertionScore: "exertion_score"
        case .targetExertionMin: "target_exertion_min"
        case .targetExertionMax: "target_exertion_max"
        case .sleepScore: "sleep_score"
        case .sleepEfficiency: "sleep_efficiency_pct"
        case .restorativeSleep: "restorative_sleep_pct"
        case .sleepDebt: "sleep_debt_minutes"
        case .bodyBattery: "body_battery"
        case .stressScore: "stress_score"
        case .stressLevel: "stress_level"
        case .hrvBaseline: "hrv_baseline_ms"
        case .rhrBaseline: "rhr_baseline_bpm"
        case .steps: "steps"
        case .walkingRunningDistance: "walking_running_distance_km"
        case .activeEnergy: "active_energy_kcal"
        case .exerciseMinutes: "exercise_minutes"
        case .restingEnergy: "resting_energy_kcal"
        case .flightsClimbed: "flights_climbed"
        case .walkingStepLength: "walking_step_length_cm"
        case .walkingSpeed: "walking_speed_kmh"
        case .heartRateMin: "heart_rate_min_bpm"
        case .heartRateAvg: "heart_rate_avg_bpm"
        case .heartRateMax: "heart_rate_max_bpm"
        case .restingHeartRate: "resting_heart_rate_bpm"
        case .restingHeartRateMeasuredAt: "resting_heart_rate_measured_at"
        case .hrv: "hrv_ms"
        case .vo2Max: "vo2_max"
        case .vo2MaxMeasuredAt: "vo2_max_measured_at"
        case .respiratoryRate: "respiratory_rate_rpm"
        case .bloodOxygen: "blood_oxygen_pct"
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
        case .activeEnergy, .restingEnergy: .kilocalorie
        case .exerciseMinutes: .minute
        case .heartRateMin, .heartRateAvg, .heartRateMax, .restingHeartRate, .rhrBaseline: .beatPerMinute
        case .hrv, .hrvBaseline: .millisecond
        case .vo2Max: .vo2Max
        case .respiratoryRate: .breathsPerMinute
        case .bloodOxygen, .sleepEfficiency, .restorativeSleep: .percent
        case .exertionScore, .targetExertionMin, .targetExertionMax: .score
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
        case .activeEnergy, .restingEnergy: [.kilocalorie]
        case .exerciseMinutes: [.minute]
        case .heartRateMin, .heartRateAvg, .heartRateMax, .restingHeartRate, .rhrBaseline: [.beatPerMinute]
        case .hrv, .hrvBaseline: [.millisecond]
        case .vo2Max: [.vo2Max]
        case .respiratoryRate: [.breathsPerMinute]
        case .bloodOxygen, .sleepEfficiency, .restorativeSleep: [.percent]
        case .exertionScore, .targetExertionMin, .targetExertionMax: [.score]
        case .headphoneAudioExposure: [.decibel]
        default: [.none]
        }
    }

    var defaultDecimalPlaces: Int {
        switch self {
        case .walkingRunningDistance: 2
        case .activeEnergy, .restingEnergy: 1
        case .exerciseMinutes: 0
        case .walkingStepLength: 1
        case .walkingSpeed: 2
        case .heartRateMin, .heartRateAvg, .heartRateMax, .restingHeartRate, .rhrBaseline: 1
        case .hrv, .hrvBaseline: 1
        case .vo2Max: 1
        case .respiratoryRate: 1
        case .bloodOxygen: 1
        case .exertionScore, .targetExertionMin, .targetExertionMax: 1
        case .sleepEfficiency, .restorativeSleep: 1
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
        case .recoveryScore: "恢复度评分"
        case .recoveryStatus: "恢复状态"
        case .exertionScore: "运动负荷评分"
        case .targetExertionMin: "目标负荷下限"
        case .targetExertionMax: "目标负荷上限"
        case .sleepScore: "睡眠综合评分"
        case .sleepEfficiency: "睡眠效率"
        case .restorativeSleep: "修复性睡眠占比"
        case .sleepDebt: "近 7 日睡眠债"
        case .bodyBattery: "身体电量"
        case .stressScore: "静息压力评分"
        case .stressLevel: "静息压力等级"
        case .hrvBaseline: "HRV 60日基线"
        case .rhrBaseline: "静息心率 60日基线"
        case .steps: "步数"
        case .walkingRunningDistance: "步行+跑步距离"
        case .activeEnergy: "活动能量"
        case .exerciseMinutes: "锻炼时长"
        case .restingEnergy: "静息能量"
        case .flightsClimbed: "爬楼层数"
        case .walkingStepLength: "步长"
        case .walkingSpeed: "步行速度"
        case .heartRateMin: "最低心率"
        case .heartRateAvg: "平均心率"
        case .heartRateMax: "最高心率"
        case .restingHeartRate: "静息心率"
        case .restingHeartRateMeasuredAt: "静息心率测量时间"
        case .hrv: "心率变异性 (HRV)"
        case .vo2Max: "最大摄氧量 (VO₂ Max)"
        case .vo2MaxMeasuredAt: "VO₂ Max 测量时间"
        case .respiratoryRate: "呼吸频率"
        case .bloodOxygen: "血氧饱和度"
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
        case (.recoveryScore, .english): "Recovery"
        case (.recoveryScore, .chinese): "恢复度"
        case (.recoveryStatus, .english): "Recovery Status"
        case (.recoveryStatus, .chinese): "恢复状态"
        case (.exertionScore, .english): "Exertion"
        case (.exertionScore, .chinese): "运动负荷"
        case (.targetExertionMin, .english): "Target Exertion Min"
        case (.targetExertionMin, .chinese): "目标负荷下限"
        case (.targetExertionMax, .english): "Target Exertion Max"
        case (.targetExertionMax, .chinese): "目标负荷上限"
        case (.sleepScore, .english): "Sleep Score"
        case (.sleepScore, .chinese): "睡眠评分"
        case (.sleepEfficiency, .english): "Sleep Efficiency"
        case (.sleepEfficiency, .chinese): "睡眠效率"
        case (.restorativeSleep, .english): "Restorative Sleep (Deep+REM)"
        case (.restorativeSleep, .chinese): "修复性睡眠 (深睡+REM)"
        case (.sleepDebt, .english): "7-Day Sleep Debt"
        case (.sleepDebt, .chinese): "近 7 日睡眠债"
        case (.bodyBattery, .english): "Body Battery"
        case (.bodyBattery, .chinese): "身体电量"
        case (.stressScore, .english): "Resting Stress"
        case (.stressScore, .chinese): "静息压力"
        case (.stressLevel, .english): "Stress Level"
        case (.stressLevel, .chinese): "压力等级"
        case (.hrvBaseline, .english): "HRV 60-Day Baseline"
        case (.hrvBaseline, .chinese): "HRV 60日基线"
        case (.rhrBaseline, .english): "RHR 60-Day Baseline"
        case (.rhrBaseline, .chinese): "静息心率 60日基线"
        case (.steps, .english): "Steps"
        case (.steps, .chinese): "步数"
        case (.walkingRunningDistance, .english): "Walking + Running Distance"
        case (.walkingRunningDistance, .chinese): "步行 + 跑步距离"
        case (.activeEnergy, .english): "Active Energy"
        case (.activeEnergy, .chinese): "活动能量"
        case (.exerciseMinutes, .english): "Exercise"
        case (.exerciseMinutes, .chinese): "锻炼时长"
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
        case (.hrv, .english): "HRV"
        case (.hrv, .chinese): "HRV"
        case (.vo2Max, .english): "VO₂ Max"
        case (.vo2Max, .chinese): "VO₂ Max"
        case (.vo2MaxMeasuredAt, .english): "VO₂ Max Measured At"
        case (.vo2MaxMeasuredAt, .chinese): "VO₂ Max 测量时间"
        case (.respiratoryRate, .english): "Respiratory Rate"
        case (.respiratoryRate, .chinese): "呼吸频率"
        case (.bloodOxygen, .english): "Blood Oxygen"
        case (.bloodOxygen, .chinese): "血氧饱和度"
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
        case .recoveryScore:
            int(health.analysis?.recoveryScore)
        case .recoveryStatus:
            string(health.analysis?.recoveryStatus?.rawValue)
        case .exertionScore:
            double(health.analysis?.exertionScore)
        case .targetExertionMin:
            double(health.analysis?.targetExertionZone?.min)
        case .targetExertionMax:
            double(health.analysis?.targetExertionZone?.max)
        case .sleepScore:
            int(health.analysis?.sleepScore)
        case .sleepEfficiency:
            double(health.analysis?.sleepEfficiencyPct)
        case .restorativeSleep:
            double(health.analysis?.restorativeSleepPct)
        case .sleepDebt:
            int(health.analysis?.sleepDebtMinutes)
        case .bodyBattery:
            int(health.analysis?.bodyBattery)
        case .stressScore:
            int(health.analysis?.stressScore)
        case .stressLevel:
            string(health.analysis?.stressLevel?.rawValue)
        case .hrvBaseline:
            double(health.analysis?.hrvBaselineMs)
        case .rhrBaseline:
            double(health.analysis?.rhrBaselineBpm)
        case .steps:
            int(health.activity.steps)
        case .walkingRunningDistance:
            double(health.activity.walkingRunningDistanceKm)
        case .activeEnergy:
            double(health.activity.activeEnergyKcal)
        case .exerciseMinutes:
            double(health.activity.exerciseMinutes)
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
        case .hrv:
            double(health.heart.hrvMs)
        case .vo2Max:
            double(health.heart.vo2Max)
        case .vo2MaxMeasuredAt:
            date(health.heart.vo2MaxMeasuredAt)
        case .respiratoryRate:
            double(health.heart.respiratoryRateRpm)
        case .bloodOxygen:
            double(health.heart.bloodOxygenPct)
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
