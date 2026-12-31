//
//  LifestyleImpactAnalyzer.swift
//  HealthObsidian
//

import Foundation

nonisolated enum LifestyleImpactAnalyzer {
    static func analyze(
        checkIns: [String: DailyCheckIn],
        snapshots: [String: DailyAnalysisSnapshot]
    ) -> [LifestyleImpactItem] {
        let paired: [(DailyCheckIn, DailyAnalysisSnapshot)] = checkIns.compactMap { dayKey, rawCheckIn in
            guard let snapshot = snapshots[dayKey] else {
                return nil
            }
            return (rawCheckIn.normalized(), snapshot)
        }

        return LifestyleFactorKind.allCases.map { factor in
            evaluate(factor: factor, paired: paired)
        }
    }

    private static func evaluate(
        factor: LifestyleFactorKind,
        paired: [(DailyCheckIn, DailyAnalysisSnapshot)]
    ) -> LifestyleImpactItem {
        var exposed: [DailyAnalysisSnapshot] = []
        var control: [DailyAnalysisSnapshot] = []

        for (checkIn, snapshot) in paired {
            guard let isExposed = classify(factor: factor, checkIn: checkIn) else {
                continue
            }
            if isExposed {
                exposed.append(snapshot)
            } else {
                control.append(snapshot)
            }
        }

        let recoveryDelta = meanDelta(
            exposed: exposed.compactMap { $0.recoveryScore.map(Double.init) },
            control: control.compactMap { $0.recoveryScore.map(Double.init) }
        )
        let sleepDelta = meanDelta(
            exposed: exposed.compactMap { $0.sleepScore.map(Double.init) },
            control: control.compactMap { $0.sleepScore.map(Double.init) }
        )
        let hrvDelta = meanDelta(
            exposed: exposed.compactMap(\.hrvMs),
            control: control.compactMap(\.hrvMs)
        )

        return LifestyleImpactItem(
            factor: factor,
            exposedDays: exposed.count,
            controlDays: control.count,
            recoveryDelta: recoveryDelta,
            sleepScoreDelta: sleepDelta,
            hrvDeltaMs: hrvDelta
        )
    }

    private static func classify(factor: LifestyleFactorKind, checkIn: DailyCheckIn) -> Bool? {
        switch factor {
        case .alcohol:
            guard let alcohol = checkIn.alcohol else { return nil }
            return alcohol == .yes
        case .highCaffeine:
            guard let cups = checkIn.coffeeCups else { return nil }
            return cups >= 2
        case .discomfort:
            guard let discomfort = checkIn.discomfort else { return nil }
            return discomfort == .present
        case .greatWorkout:
            guard let feeling = checkIn.exerciseFeeling else { return nil }
            switch feeling {
            case .excellent, .good:
                return true
            case .average, .poor, .veryBad:
                return false
            case .noExercise:
                return nil
            }
        }
    }

    private static func meanDelta(exposed: [Double], control: [Double]) -> Double? {
        guard exposed.count >= LifestyleImpactItem.minimumGroupSamples,
              control.count >= LifestyleImpactItem.minimumGroupSamples
        else {
            return nil
        }
        let exposedMean = exposed.reduce(0, +) / Double(exposed.count)
        let controlMean = control.reduce(0, +) / Double(control.count)
        let diff = exposedMean - controlMean
        return (diff * 10.0).rounded() / 10.0
    }
}
