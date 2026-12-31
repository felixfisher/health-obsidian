//
//  HealthAnalyticsEngine.swift
//  HealthObsidian
//

import Foundation

nonisolated enum HealthAnalyticsEngine {
    static let minimumPersonalBaselineSamples = 3

    static func analyze(
        health: DailyHealth,
        baseline: HealthBaselineContext = HealthBaselineContext()
    ) -> DailyHealthAnalysis {
        let sleepMetrics = computeSleepMetrics(sleep: health.sleep, baseline: baseline)

        let hrvBaseline = baseline.hrvBaseline.flatMap { $0.sampleCount >= minimumPersonalBaselineSamples ? $0 : nil }
        let rhrBaseline = baseline.restingHeartRateBaseline.flatMap { $0.sampleCount >= minimumPersonalBaselineSamples ? $0 : nil }

        let hrvDeltaPct: Double? = {
            guard let hrv = health.heart.hrvMs, let base = hrvBaseline, base.mean > 0 else {
                return nil
            }
            return ((hrv - base.mean) / base.mean * 100.0).roundedTo(1)
        }()

        let rhrDeltaBpm: Double? = {
            guard let rhr = health.heart.restingHeartRateBpm, let base = rhrBaseline else {
                return nil
            }
            return (rhr - base.mean).roundedTo(1)
        }()

        let recovery = computeRecovery(
            heart: health.heart,
            sleepScore: sleepMetrics.score,
            hrvBaseline: hrvBaseline,
            rhrBaseline: rhrBaseline
        )

        let targetZone = recovery.score.map(computeTargetExertionZone(recoveryScore:))

        let exertion = computeExertion(
            activity: health.activity,
            heart: health.heart,
            baseline: baseline
        )

        let stress = computeStress(
            heart: health.heart,
            hrvBaseline: hrvBaseline,
            rhrBaseline: rhrBaseline
        )

        let bodyBattery = computeBodyBattery(
            recoveryScore: recovery.score,
            sleepScore: sleepMetrics.score,
            exertionScore: exertion,
            checkIn: health.checkIn
        )

        let sampleDays = baseline.maxSampleCount

        let insights = generateInsights(
            recoveryStatus: recovery.status,
            targetZone: targetZone,
            hrvDeltaPct: hrvDeltaPct,
            rhrDeltaBpm: rhrDeltaBpm,
            sleepDebtMinutes: sleepMetrics.debtMinutes,
            restorativeSleepPct: sleepMetrics.restorativePct,
            stressLevel: stress.level,
            baselineSampleDays: sampleDays,
            hasAnyScore: recovery.score != nil || sleepMetrics.score != nil || exertion != nil
        )

        return DailyHealthAnalysis(
            recoveryScore: recovery.score,
            recoveryStatus: recovery.status,
            exertionScore: exertion,
            targetExertionZone: targetZone,
            sleepScore: sleepMetrics.score,
            sleepEfficiencyPct: sleepMetrics.efficiencyPct,
            restorativeSleepPct: sleepMetrics.restorativePct,
            sleepDebtMinutes: sleepMetrics.debtMinutes,
            bodyBattery: bodyBattery,
            stressScore: stress.score,
            stressLevel: stress.level,
            hrvBaselineMs: hrvBaseline.map { $0.mean.roundedTo(1) },
            rhrBaselineBpm: rhrBaseline.map { $0.mean.roundedTo(1) },
            hrvDeltaPct: hrvDeltaPct,
            rhrDeltaBpm: rhrDeltaBpm,
            baselineSampleDays: sampleDays,
            insights: insights
        )
    }

    static func baselineStats(from values: [Double], windowDays: Int = HealthBaselineContext.defaultWindowDays) -> MetricBaselineStats? {
        let valid = values.filter { $0.isFinite && $0 > 0 }
        guard !valid.isEmpty else {
            return nil
        }
        let mean = valid.reduce(0, +) / Double(valid.count)
        let stdDev: Double?
        if valid.count >= 2 {
            let variance = valid.reduce(0) { partial, value in
                let diff = value - mean
                return partial + diff * diff
            } / Double(valid.count - 1)
            stdDev = sqrt(variance)
        } else {
            stdDev = nil
        }
        return MetricBaselineStats(
            mean: mean,
            stdDev: stdDev,
            sampleCount: valid.count,
            windowDays: windowDays
        )
    }

    // MARK: - Recovery (0–100%)

    private static func computeRecovery(
        heart: HeartSummary,
        sleepScore: Int?,
        hrvBaseline: MetricBaselineStats?,
        rhrBaseline: MetricBaselineStats?
    ) -> (score: Int?, status: RecoveryStatus?) {
        // Require at least one autonomic/cardiovascular recovery metric (HRV or RHR).
        guard heart.hrvMs != nil || heart.restingHeartRateBpm != nil else {
            return (nil, nil)
        }

        var weightedSum = 0.0
        var totalWeight = 0.0

        if let hrv = heart.hrvMs {
            let hrvComponent: Double
            if let base = hrvBaseline, base.mean > 0 {
                let effectiveStd = max(base.stdDev ?? (base.mean * 0.16), 5.0)
                let zScore = (hrv - base.mean) / effectiveStd
                // z = 0 -> 68, z = +1.5 -> 95, z = -1.5 -> 35
                hrvComponent = clamp(68.0 + zScore * 20.0, min: 5.0, max: 100.0)
            } else {
                // Cold-start physiological reference (log-scaled ~18–110 ms)
                let normalized = (log(max(hrv, 10.0)) - log(18.0)) / (log(110.0) - log(18.0))
                hrvComponent = clamp(20.0 + normalized * 75.0, min: 10.0, max: 98.0)
            }
            weightedSum += hrvComponent * 0.60
            totalWeight += 0.60
        }

        if let rhr = heart.restingHeartRateBpm {
            let rhrComponent: Double
            if let base = rhrBaseline, base.mean > 0 {
                let delta = rhr - base.mean
                // Lower RHR relative to personal baseline indicates stronger recovery.
                let adjustment = delta <= 0 ? (-delta * 4.5) : (-delta * 5.5)
                rhrComponent = clamp(68.0 + adjustment, min: 5.0, max: 100.0)
            } else {
                // Cold-start reference (45 bpm -> 90, 62 bpm -> 68, 85 bpm -> 30)
                let normalized = (85.0 - rhr) / 40.0
                rhrComponent = clamp(30.0 + normalized * 60.0, min: 15.0, max: 95.0)
            }
            weightedSum += rhrComponent * 0.25
            totalWeight += 0.25
        }

        if let sleepScore {
            weightedSum += Double(sleepScore) * 0.15
            totalWeight += 0.15
        }

        guard totalWeight > 0 else {
            return (nil, nil)
        }

        let finalScore = Int(clamp((weightedSum / totalWeight).rounded(), min: 0, max: 100))
        let status: RecoveryStatus
        if finalScore >= 67 {
            status = .optimal
        } else if finalScore >= 34 {
            status = .moderate
        } else {
            status = .low
        }
        return (finalScore, status)
    }

    // MARK: - Target Exertion Zone (0.0–10.0)

    static func computeTargetExertionZone(recoveryScore: Int) -> TargetExertionZone {
        let r = Double(clamp(Double(recoveryScore), min: 0, max: 100))
        let low: Double
        if r >= 67 {
            low = 6.0 + ((r - 67.0) / 33.0) * 1.2
        } else if r >= 34 {
            low = 3.5 + ((r - 34.0) / 33.0) * 2.2
        } else {
            low = 1.0 + (r / 34.0) * 1.8
        }
        let roundedLow = low.roundedTo(1)
        let roundedHigh = min(9.5, (roundedLow + 2.0)).roundedTo(1)
        return TargetExertionZone(min: roundedLow, max: roundedHigh)
    }

    // MARK: - Exertion (0.0–10.0)

    private static func computeExertion(
        activity: ActivitySummary,
        heart: HeartSummary,
        baseline: HealthBaselineContext
    ) -> Double? {
        var components: [(value: Double, weight: Double)] = []

        if let activeEnergy = activity.activeEnergyKcal {
            let reference = max(baseline.activeEnergyBaseline?.mean ?? 500.0, 250.0)
            let ratio = activeEnergy / reference
            components.append((ratio, 0.40))
        }

        if let exerciseMin = activity.exerciseMinutes {
            // 45 minutes ≈ 1.0 reference load unit
            components.append((exerciseMin / 45.0, 0.30))
        }

        if let maxHR = heart.heartRateMaxBpm {
            let resting = heart.restingHeartRateBpm ?? baseline.restingHeartRateBaseline?.mean ?? 60.0
            let estimatedReserve = max(190.0 - resting, 80.0)
            let peakReserveRatio = max(0, (maxHR - resting) / estimatedReserve)
            let avgBonus: Double
            if let avgHR = heart.heartRateAvgBpm {
                avgBonus = max(0, (avgHR - resting) / estimatedReserve) * 0.8
            } else {
                avgBonus = 0
            }
            components.append(((peakReserveRatio + avgBonus) * 1.15, 0.20))
        }

        if let steps = activity.steps {
            // 9,000 steps ≈ 1.0 reference load unit
            components.append((Double(steps) / 9_000.0, 0.10))
        }

        guard !components.isEmpty else {
            return nil
        }

        let totalWeight = components.reduce(0) { $0 + $1.weight }
        let normalizedLoad = components.reduce(0) { $0 + $1.value * $1.weight } / totalWeight

        // Asymptotic logarithmic strain curve similar to Athlytic (0.0 to 10.0).
        // normalizedLoad = 0.5 -> ~3.3, 1.0 -> ~5.5, 1.5 -> ~7.0, 2.2 -> ~8.3
        let rawScore = 10.0 * (1.0 - exp(-0.80 * max(0, normalizedLoad)))
        return clamp(rawScore, min: 0.0, max: 10.0).roundedTo(1)
    }

    // MARK: - Sleep Performance & Debt

    private struct SleepMetrics {
        var score: Int?
        var efficiencyPct: Double?
        var restorativePct: Double?
        var debtMinutes: Int?
    }

    private static func computeSleepMetrics(
        sleep: SleepSummary?,
        baseline: HealthBaselineContext
    ) -> SleepMetrics {
        let targetSeconds = max(baseline.sleepTargetSeconds, 4 * 3_600)

        var recentForDebt = baseline.recentSleepDurationsSeconds.filter { $0.isFinite && $0 > 0 }
        if recentForDebt.isEmpty, let currentTotal = sleep?.totalSleepSeconds, currentTotal > 0 {
            recentForDebt = [currentTotal]
        }

        let debtMinutes: Int? = {
            guard !recentForDebt.isEmpty else {
                return nil
            }
            // Rolling 7-day net sleep debt (surplus nights can offset prior debt, floored at 0).
            let window = Array(recentForDebt.suffix(7))
            let netDebtSeconds = window.reduce(0.0) { partial, duration in
                partial + (targetSeconds - duration)
            }
            return max(0, Int((netDebtSeconds / 60.0).rounded()))
        }()

        guard let sleep, let total = sleep.totalSleepSeconds, total > 0 else {
            return SleepMetrics(score: nil, efficiencyPct: nil, restorativePct: nil, debtMinutes: debtMinutes)
        }

        let awake = max(0, sleep.awakeSeconds ?? 0)
        let inWindowTotal = total + awake
        let efficiencyPct: Double? = inWindowTotal > 0
            ? clamp((total / inWindowTotal) * 100.0, min: 0, max: 100).roundedTo(1)
            : nil

        let deep = max(0, sleep.deepSeconds ?? 0)
        let rem = max(0, sleep.remSeconds ?? 0)
        let hasStages = (sleep.deepSeconds ?? 0) > 0 || (sleep.remSeconds ?? 0) > 0 || (sleep.coreSeconds ?? 0) > 0
        let restorativePct: Double? = hasStages
            ? clamp(((deep + rem) / total) * 100.0, min: 0, max: 100).roundedTo(1)
            : nil

        var weightedSum = 0.0
        var totalWeight = 0.0

        // Duration attainment (55%): hitting 100% of target = 96 pts, small surplus caps at 100.
        let durationRatio = total / targetSeconds
        let durationComponent: Double
        if durationRatio >= 1.0 {
            durationComponent = min(100.0, 96.0 + (durationRatio - 1.0) * 20.0)
        } else {
            durationComponent = clamp(durationRatio * 96.0, min: 0, max: 96.0)
        }
        weightedSum += durationComponent * 0.55
        totalWeight += 0.55

        // Restorative sleep (Deep + REM, 25%): 38%+ yields ~95–100.
        if let restorativePct {
            let restorativeComponent = clamp((restorativePct / 40.0) * 98.0, min: 15.0, max: 100.0)
            weightedSum += restorativeComponent * 0.25
            totalWeight += 0.25
        }

        // Sleep efficiency (20%): 90%+ yields ~95–100, 75% yields ~65.
        if let efficiencyPct {
            let efficiencyComponent = clamp(((efficiencyPct - 60.0) / 35.0) * 100.0, min: 10.0, max: 100.0)
            weightedSum += efficiencyComponent * 0.20
            totalWeight += 0.20
        }

        let score = totalWeight > 0
            ? Int(clamp((weightedSum / totalWeight).rounded(), min: 0, max: 100))
            : nil

        return SleepMetrics(
            score: score,
            efficiencyPct: efficiencyPct,
            restorativePct: restorativePct,
            debtMinutes: debtMinutes
        )
    }

    // MARK: - Cardiovascular Stress (0–100)

    private static func computeStress(
        heart: HeartSummary,
        hrvBaseline: MetricBaselineStats?,
        rhrBaseline: MetricBaselineStats?
    ) -> (score: Int?, level: StressLevel?) {
        var components: [(value: Double, weight: Double)] = []

        if let hrv = heart.hrvMs {
            if let base = hrvBaseline, base.mean > 0 {
                let effectiveStd = max(base.stdDev ?? (base.mean * 0.16), 5.0)
                let z = (hrv - base.mean) / effectiveStd
                // Lower HRV than baseline -> higher autonomic stress
                let stressVal = clamp(38.0 - z * 22.0, min: 5.0, max: 98.0)
                components.append((stressVal, 0.55))
            } else {
                let normalized = (log(max(hrv, 10.0)) - log(18.0)) / (log(110.0) - log(18.0))
                let stressVal = clamp(80.0 - normalized * 60.0, min: 10.0, max: 90.0)
                components.append((stressVal, 0.55))
            }
        }

        if let rhr = heart.restingHeartRateBpm {
            if let base = rhrBaseline, base.mean > 0 {
                let delta = rhr - base.mean
                let stressVal = clamp(35.0 + delta * 6.0, min: 5.0, max: 98.0)
                components.append((stressVal, 0.30))
            } else {
                let stressVal = clamp((rhr - 45.0) * 2.0, min: 10.0, max: 90.0)
                components.append((stressVal, 0.30))
            }
        }

        if let avgHR = heart.heartRateAvgBpm, let rhr = heart.restingHeartRateBpm ?? rhrBaseline?.mean {
            let elevation = max(0, avgHR - rhr)
            // Elevation 10 bpm ≈ low (~25), 25 bpm ≈ elevated (~62), 35+ bpm ≈ high (~88)
            let stressVal = clamp(elevation * 2.5, min: 5.0, max: 95.0)
            components.append((stressVal, 0.15))
        }

        guard !components.isEmpty else {
            return (nil, nil)
        }

        let totalWeight = components.reduce(0) { $0 + $1.weight }
        let score = Int(clamp((components.reduce(0) { $0 + $1.value * $1.weight } / totalWeight).rounded(), min: 0, max: 100))

        let level: StressLevel
        switch score {
        case ...25: level = .low
        case 26...50: level = .moderate
        case 51...75: level = .elevated
        default: level = .high
        }
        return (score, level)
    }

    // MARK: - Body Battery (0–100%)

    private static func computeBodyBattery(
        recoveryScore: Int?,
        sleepScore: Int?,
        exertionScore: Double?,
        checkIn: DailyCheckIn?
    ) -> Int? {
        guard recoveryScore != nil || sleepScore != nil else {
            return nil
        }

        var weightedSum = 0.0
        var totalWeight = 0.0

        if let recoveryScore {
            weightedSum += Double(recoveryScore) * 0.55
            totalWeight += 0.55
        }
        if let sleepScore {
            weightedSum += Double(sleepScore) * 0.30
            totalWeight += 0.30
        }
        if let exertionScore {
            // High prior-day exertion slightly drains starting battery unless fully recovered.
            let freshness = clamp(100.0 - exertionScore * 7.5, min: 15.0, max: 100.0)
            weightedSum += freshness * 0.08
            totalWeight += 0.08
        }
        if let energy = checkIn?.normalized().energyLevel {
            let subjectivePct = Double(energy - 1) / 4.0 * 80.0 + 15.0
            weightedSum += subjectivePct * 0.07
            totalWeight += 0.07
        }

        guard totalWeight > 0 else {
            return nil
        }
        return Int(clamp((weightedSum / totalWeight).rounded(), min: 5, max: 100))
    }

    // MARK: - Actionable Insights

    private static func generateInsights(
        recoveryStatus: RecoveryStatus?,
        targetZone: TargetExertionZone?,
        hrvDeltaPct: Double?,
        rhrDeltaBpm: Double?,
        sleepDebtMinutes: Int?,
        restorativeSleepPct: Double?,
        stressLevel: StressLevel?,
        baselineSampleDays: Int,
        hasAnyScore: Bool
    ) -> [AnalysisInsight] {
        var insights: [AnalysisInsight] = []

        if let status = recoveryStatus, let zone = targetZone {
            switch status {
            case .optimal:
                insights.append(.recoveryOptimal(zone: zone))
            case .moderate:
                insights.append(.recoveryModerate(zone: zone))
            case .low:
                insights.append(.recoveryLow(zone: zone))
            }
        }

        if let hrvDeltaPct {
            if hrvDeltaPct >= 10 {
                insights.append(.hrvAboveBaseline(deltaPct: hrvDeltaPct))
            } else if hrvDeltaPct <= -10 {
                insights.append(.hrvBelowBaseline(deltaPct: hrvDeltaPct))
            }
        }

        if let rhrDeltaBpm {
            if rhrDeltaBpm >= 3.0 {
                insights.append(.rhrElevated(deltaBpm: rhrDeltaBpm))
            } else if rhrDeltaBpm <= -2.5 {
                insights.append(.rhrLowered(deltaBpm: rhrDeltaBpm))
            }
        }

        if let debt = sleepDebtMinutes, debt >= 60 {
            insights.append(.sleepDebtHigh(minutes: debt))
        } else if let restorative = restorativeSleepPct, restorative >= 38 {
            insights.append(.restorativeSleepStrong(percent: restorative))
        }

        if let stressLevel, stressLevel == .elevated || stressLevel == .high {
            insights.append(.stressElevated(level: stressLevel))
        }

        if hasAnyScore, baselineSampleDays < 7 {
            insights.append(.baselineCalibrating(sampleDays: baselineSampleDays))
        }

        return Array(insights.prefix(4))
    }

    private static func clamp(_ value: Double, min lower: Double, max upper: Double) -> Double {
        Swift.min(Swift.max(value, lower), upper)
    }
}

private extension Double {
    nonisolated func roundedTo(_ digits: Int) -> Double {
        let factor = pow(10.0, Double(digits))
        return (self * factor).rounded() / factor
    }
}
