//
//  HealthAnalyticsEngineTests.swift
//  HealthObsidianTests
//

import Foundation
import Testing
@testable import HealthObsidian

struct HealthAnalyticsEngineTests {
    private func makeHealth(
        steps: Int? = nil,
        activeEnergy: Double? = nil,
        exerciseMinutes: Double? = nil,
        hrv: Double? = nil,
        rhr: Double? = nil,
        hrAvg: Double? = nil,
        hrMax: Double? = nil,
        sleepTotal: TimeInterval? = nil,
        deep: TimeInterval? = nil,
        rem: TimeInterval? = nil,
        core: TimeInterval? = nil,
        awake: TimeInterval? = nil,
        energyLevel: Int? = nil
    ) -> DailyHealth {
        let reportDate = Date(timeIntervalSince1970: 1_788_163_200)
        let activityDate = reportDate.addingTimeInterval(-86_400)
        let sleep: SleepSummary? = sleepTotal.map { total in
            SleepSummary(
                totalSleepSeconds: total,
                coreSeconds: core,
                deepSeconds: deep,
                remSeconds: rem,
                awakeSeconds: awake
            )
        }
        let checkIn: DailyCheckIn? = energyLevel.map {
            DailyCheckIn(dayKey: "2026-08-31", energyLevel: $0)
        }
        return DailyHealth(
            reportDate: reportDate,
            activityDate: activityDate,
            generatedAt: reportDate,
            activity: ActivitySummary(
                steps: steps,
                activeEnergyKcal: activeEnergy,
                exerciseMinutes: exerciseMinutes
            ),
            heart: HeartSummary(
                heartRateAvgBpm: hrAvg,
                heartRateMaxBpm: hrMax,
                restingHeartRateBpm: rhr,
                hrvMs: hrv
            ),
            sleep: sleep,
            checkIn: checkIn
        )
    }

    @Test func emptyHealthProducesNoFabricatedScores() {
        let health = makeHealth()
        let analysis = HealthAnalyticsEngine.analyze(health: health)

        #expect(!analysis.hasAnyMetric)
        #expect(analysis.recoveryScore == nil)
        #expect(analysis.recoveryStatus == nil)
        #expect(analysis.exertionScore == nil)
        #expect(analysis.targetExertionZone == nil)
        #expect(analysis.sleepScore == nil)
        #expect(analysis.bodyBattery == nil)
        #expect(analysis.stressScore == nil)
    }

    @Test func aboveBaselineHRVAndLowerRHRYieldOptimalRecoveryAndHighTargetZone() throws {
        let baseline = HealthBaselineContext(
            hrvBaseline: MetricBaselineStats(mean: 55.0, stdDev: 7.0, sampleCount: 30, windowDays: 60),
            restingHeartRateBaseline: MetricBaselineStats(mean: 60.0, stdDev: 2.0, sampleCount: 30, windowDays: 60),
            activeEnergyBaseline: MetricBaselineStats(mean: 500.0, stdDev: 100.0, sampleCount: 30, windowDays: 60),
            recentSleepDurationsSeconds: [27_000, 27_000, 27_600],
            sleepTargetSeconds: 27_000
        )
        let health = makeHealth(
            steps: 10_000,
            activeEnergy: 650,
            exerciseMinutes: 55,
            hrv: 68.0,
            rhr: 56.0,
            hrAvg: 66,
            hrMax: 158,
            sleepTotal: 27_600,
            deep: 5_400,
            rem: 6_000,
            core: 16_200,
            awake: 900
        )

        let analysis = HealthAnalyticsEngine.analyze(health: health, baseline: baseline)
        let recovery = try #require(analysis.recoveryScore)
        let zone = try #require(analysis.targetExertionZone)
        let exertion = try #require(analysis.exertionScore)
        let sleepScore = try #require(analysis.sleepScore)

        #expect(recovery >= 75)
        #expect(analysis.recoveryStatus == .optimal)
        #expect(zone.min >= 6.0)
        #expect(zone.max > zone.min && zone.max <= 9.5)
        #expect(exertion > 4.0 && exertion <= 10.0)
        #expect(sleepScore >= 85)
        #expect(analysis.sleepDebtMinutes == 0)
        #expect((analysis.hrvDeltaPct ?? 0) > 20)
        #expect((analysis.rhrDeltaBpm ?? 0) == -4.0)
        #expect(analysis.stressLevel == .low || analysis.stressLevel == .moderate)
        #expect((analysis.bodyBattery ?? 0) >= 75)
    }

    @Test func suppressedHRVAndElevatedRHRYieldLowRecoveryAndRestGuidance() throws {
        let baseline = HealthBaselineContext(
            hrvBaseline: MetricBaselineStats(mean: 65.0, stdDev: 6.0, sampleCount: 40, windowDays: 60),
            restingHeartRateBaseline: MetricBaselineStats(mean: 56.0, stdDev: 2.0, sampleCount: 40, windowDays: 60),
            recentSleepDurationsSeconds: [21_600, 22_000, 21_000],
            sleepTargetSeconds: 27_000
        )
        let health = makeHealth(
            hrv: 44.0,
            rhr: 65.0,
            hrAvg: 78.0,
            sleepTotal: 20_400,
            deep: 2_400,
            rem: 3_000,
            core: 15_000,
            awake: 3_600
        )

        let analysis = HealthAnalyticsEngine.analyze(health: health, baseline: baseline)
        let recovery = try #require(analysis.recoveryScore)
        let zone = try #require(analysis.targetExertionZone)

        #expect(recovery <= 35)
        #expect(analysis.recoveryStatus == .low)
        #expect(zone.max <= 4.8)
        #expect((analysis.stressScore ?? 0) >= 65)
        #expect(analysis.stressLevel == .elevated || analysis.stressLevel == .high)
        #expect((analysis.sleepDebtMinutes ?? 0) >= 200)
        #expect(analysis.insights.contains { insight in
            if case .recoveryLow = insight { return true }
            return false
        })
    }

    @Test func recoveryRequiresAtLeastOneAutonomicSignal() {
        let sleepOnly = makeHealth(
            sleepTotal: 27_000,
            deep: 4_500,
            rem: 6_000,
            core: 16_500,
            awake: 900
        )
        let analysis = HealthAnalyticsEngine.analyze(health: sleepOnly)

        #expect(analysis.recoveryScore == nil)
        #expect(analysis.recoveryStatus == nil)
        #expect(analysis.sleepScore != nil)
        #expect(analysis.bodyBattery != nil)
    }

    @Test func sleepDebtCalculatesRollingSevenDayNetDeficitFlooredAtZero() throws {
        // Target = 7.5h (27,000s = 450m).
        // 3 nights short by 60m each (+180m), 1 catch-up night +90m -> net debt = 90m.
        let baseline = HealthBaselineContext(
            recentSleepDurationsSeconds: [23_400, 23_400, 23_400, 32_400],
            sleepTargetSeconds: 27_000
        )
        let health = makeHealth(sleepTotal: 32_400, awake: 600)
        let analysis = HealthAnalyticsEngine.analyze(health: health, baseline: baseline)

        #expect(analysis.sleepDebtMinutes == 90)

        // Surplus exceeding deficit floors at 0.
        let wellRestedBaseline = HealthBaselineContext(
            recentSleepDurationsSeconds: [28_800, 28_800, 28_800],
            sleepTargetSeconds: 27_000
        )
        let restedAnalysis = HealthAnalyticsEngine.analyze(health: health, baseline: wellRestedBaseline)
        #expect(restedAnalysis.sleepDebtMinutes == 0)
    }

    @Test func exertionCurveIncreasesMonotonicallyAndCapsAtTen() throws {
        let light = HealthAnalyticsEngine.analyze(health: makeHealth(steps: 3_000, activeEnergy: 180, exerciseMinutes: 10))
        let moderate = HealthAnalyticsEngine.analyze(health: makeHealth(steps: 9_000, activeEnergy: 500, exerciseMinutes: 45, rhr: 58, hrAvg: 72, hrMax: 145))
        let hard = HealthAnalyticsEngine.analyze(health: makeHealth(steps: 22_000, activeEnergy: 1_500, exerciseMinutes: 130, rhr: 58, hrAvg: 95, hrMax: 186))

        let s1 = try #require(light.exertionScore)
        let s2 = try #require(moderate.exertionScore)
        let s3 = try #require(hard.exertionScore)

        #expect(s1 < s2)
        #expect(s2 < s3)
        #expect(s3 <= 10.0)
    }

    @Test func coldStartIncludesBaselineCalibratingInsight() {
        let health = makeHealth(hrv: 60, rhr: 58, sleepTotal: 26_400)
        let baseline = HealthBaselineContext(
            hrvBaseline: MetricBaselineStats(mean: 58, stdDev: nil, sampleCount: 2, windowDays: 60)
        )
        let analysis = HealthAnalyticsEngine.analyze(health: health, baseline: baseline)

        #expect(analysis.recoveryScore != nil)
        #expect(analysis.hrvBaselineMs == nil) // fewer than 3 samples
        #expect(analysis.insights.contains(.baselineCalibrating(sampleDays: 2)))
    }

    @Test func baselineStatsComputesMeanAndSampleStdDev() throws {
        let stats = try #require(HealthAnalyticsEngine.baselineStats(from: [50, 60, 70]))
        #expect(stats.mean == 60.0)
        #expect(stats.stdDev == 10.0)
        #expect(stats.sampleCount == 3)
        #expect(HealthAnalyticsEngine.baselineStats(from: [-5, 0, .nan]) == nil)
    }
}
