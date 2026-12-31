//
//  LifestyleImpactAnalyzerTests.swift
//  HealthObsidianTests
//

import Foundation
import Testing
@testable import HealthObsidian

struct LifestyleImpactAnalyzerTests {
    private func snap(_ day: String, rec: Int, sleep: Int, hrv: Double) -> DailyAnalysisSnapshot {
        DailyAnalysisSnapshot(
            dayKey: day,
            recoveryScore: rec,
            exertionScore: 5.5,
            sleepScore: sleep,
            bodyBattery: rec,
            stressScore: 30,
            hrvMs: hrv,
            restingHeartRateBpm: 58,
            sleepTotalSeconds: 26_000,
            updatedAt: Date()
        )
    }

    @Test func computesQuantifiedImpactWhenBothGroupsHaveAtLeastTwoDays() throws {
        let checkIns: [String: DailyCheckIn] = [
            "2026-08-25": DailyCheckIn(dayKey: "2026-08-25", discomfort: DailyCheckIn.DiscomfortPresence.none, alcohol: .yes, coffeeCups: 3, exerciseFeeling: .poor),
            "2026-08-26": DailyCheckIn(dayKey: "2026-08-26", discomfort: DailyCheckIn.DiscomfortPresence.none, alcohol: .yes, coffeeCups: 2, exerciseFeeling: .average),
            "2026-08-27": DailyCheckIn(dayKey: "2026-08-27", discomfort: DailyCheckIn.DiscomfortPresence.none, alcohol: .no, coffeeCups: 1, exerciseFeeling: .excellent),
            "2026-08-28": DailyCheckIn(dayKey: "2026-08-28", discomfort: DailyCheckIn.DiscomfortPresence.none, alcohol: .no, coffeeCups: 0, exerciseFeeling: .good)
        ]

        let snapshots: [String: DailyAnalysisSnapshot] = [
            "2026-08-25": snap("2026-08-25", rec: 50, sleep: 65, hrv: 45),
            "2026-08-26": snap("2026-08-26", rec: 60, sleep: 75, hrv: 55),
            "2026-08-27": snap("2026-08-27", rec: 80, sleep: 90, hrv: 65),
            "2026-08-28": snap("2026-08-28", rec: 90, sleep: 90, hrv: 75)
        ]

        let results = LifestyleImpactAnalyzer.analyze(checkIns: checkIns, snapshots: snapshots)
        let alcohol = try #require(results.first(where: { $0.factor == .alcohol }))
        let coffee = try #require(results.first(where: { $0.factor == .highCaffeine }))
        let discomfort = try #require(results.first(where: { $0.factor == .discomfort }))
        let workout = try #require(results.first(where: { $0.factor == .greatWorkout }))

        // Alcohol: exposed mean rec = 55, control = 85 -> -30.0
        #expect(alcohol.hasSufficientData)
        #expect(alcohol.exposedDays == 2)
        #expect(alcohol.controlDays == 2)
        #expect(alcohol.recoveryDelta == -30.0)
        #expect(alcohol.sleepScoreDelta == -20.0)
        #expect(alcohol.hrvDeltaMs == -20.0)

        #expect(coffee.hasSufficientData)
        #expect(coffee.recoveryDelta == -30.0)

        // Discomfort has 0 exposed days -> insufficient
        #expect(!discomfort.hasSufficientData)
        #expect(discomfort.recoveryDelta == nil)

        // Great workout: exposed mean rec = 85, control = 55 -> +30.0
        #expect(workout.hasSufficientData)
        #expect(workout.recoveryDelta == 30.0)
    }

    @Test func unrecordedCheckInFieldsAreNotCountedInControlGroup() throws {
        let checkIns: [String: DailyCheckIn] = [
            "2026-08-25": DailyCheckIn(dayKey: "2026-08-25", alcohol: .yes),
            "2026-08-26": DailyCheckIn(dayKey: "2026-08-26", alcohol: .yes),
            "2026-08-27": DailyCheckIn(dayKey: "2026-08-27"), // alcohol nil
            "2026-08-28": DailyCheckIn(dayKey: "2026-08-28")  // alcohol nil
        ]
        let snapshots: [String: DailyAnalysisSnapshot] = [
            "2026-08-25": snap("2026-08-25", rec: 50, sleep: 65, hrv: 45),
            "2026-08-26": snap("2026-08-26", rec: 60, sleep: 75, hrv: 55),
            "2026-08-27": snap("2026-08-27", rec: 80, sleep: 90, hrv: 65),
            "2026-08-28": snap("2026-08-28", rec: 90, sleep: 90, hrv: 75)
        ]

        let results = LifestyleImpactAnalyzer.analyze(checkIns: checkIns, snapshots: snapshots)
        let alcohol = try #require(results.first(where: { $0.factor == .alcohol }))
        #expect(alcohol.exposedDays == 2)
        #expect(alcohol.controlDays == 0)
        #expect(!alcohol.hasSufficientData)
        #expect(alcohol.recoveryDelta == nil)
    }
}
