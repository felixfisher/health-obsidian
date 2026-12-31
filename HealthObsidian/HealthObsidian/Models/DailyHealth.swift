//
//  DailyHealth.swift
//  HealthObsidian
//

import Foundation

nonisolated struct DailyHealth: Equatable, Sendable {
    var reportDate: Date
    var activityDate: Date
    var generatedAt: Date
    var source: String
    var activity: ActivitySummary
    var mobility: MobilitySummary
    var heart: HeartSummary
    var hearing: HearingSummary
    var sleep: SleepSummary?
    var body: BodyMeasurement
    var checkIn: DailyCheckIn?
    var warnings: [String]

    init(
        reportDate: Date,
        activityDate: Date,
        generatedAt: Date,
        source: String = "Apple Health",
        activity: ActivitySummary = ActivitySummary(),
        mobility: MobilitySummary = MobilitySummary(),
        heart: HeartSummary = HeartSummary(),
        hearing: HearingSummary = HearingSummary(),
        sleep: SleepSummary? = nil,
        body: BodyMeasurement = BodyMeasurement(),
        checkIn: DailyCheckIn? = nil,
        warnings: [String] = []
    ) {
        self.reportDate = reportDate
        self.activityDate = activityDate
        self.generatedAt = generatedAt
        self.source = source
        self.activity = activity
        self.mobility = mobility
        self.heart = heart
        self.hearing = hearing
        self.sleep = sleep
        self.body = body
        self.checkIn = checkIn
        self.warnings = warnings
    }

    init(
        reportDate: Date,
        activityDate: Date,
        steps: Int?,
        generatedAt: Date,
        source: String = "Apple Health"
    ) {
        self.init(
            reportDate: reportDate,
            activityDate: activityDate,
            generatedAt: generatedAt,
            source: source,
            activity: ActivitySummary(steps: steps)
        )
    }

    var steps: Int? { activity.steps }
}

nonisolated struct ActivitySummary: Equatable, Sendable {
    var steps: Int?
    var walkingRunningDistanceKm: Double?
    var restingEnergyKcal: Double?
    var flightsClimbed: Int?
}

nonisolated struct MobilitySummary: Equatable, Sendable {
    var walkingStepLengthCm: Double?
    var walkingSpeedKmh: Double?
}

nonisolated struct HeartSummary: Equatable, Sendable {
    var heartRateMinBpm: Double?
    var heartRateAvgBpm: Double?
    var heartRateMaxBpm: Double?
    var restingHeartRateBpm: Double?
    var restingHeartRateMeasuredAt: Date?
}

nonisolated struct HearingSummary: Equatable, Sendable {
    var headphoneAudioExposureDb: Double?
}

nonisolated struct BodyMeasurement: Equatable, Sendable {
    var weightKg: Double?
    var measuredAt: Date?
}

nonisolated struct SleepSummary: Equatable, Sendable {
    var sleepStart: Date?
    var sleepEnd: Date?
    var totalSleepSeconds: TimeInterval?
    var coreSeconds: TimeInterval?
    var deepSeconds: TimeInterval?
    var remSeconds: TimeInterval?
    var awakeSeconds: TimeInterval?
    var unspecifiedSeconds: TimeInterval?
    var sourceLabel: String?
}

nonisolated struct YesterdayStepCount: Equatable, Sendable {
    var reportDate: Date
    var activityDate: Date
    var steps: Int?
}
