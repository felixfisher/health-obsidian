//
//  DailyHealthProviding.swift
//  HealthObsidian
//

import Foundation

@MainActor
protocol DailyHealthProviding: AnyObject {
    func requestExportAuthorization() async throws
    func fetchDailyHealth(snapshot: HealthTimeSnapshot) async throws -> DailyHealth
}

@MainActor
protocol YesterdayStepProviding: AnyObject {
    func fetchYesterdaySteps() async throws -> YesterdayStepCount
}
