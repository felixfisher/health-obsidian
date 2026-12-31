//
//  DailyCheckInStore.swift
//  HealthObsidian
//

import Combine
import Foundation

@MainActor
protocol DailyCheckInProviding: AnyObject {
    func checkIn(for reportDate: Date, calendar: Calendar) -> DailyCheckIn?
}

@MainActor
final class DailyCheckInStore: ObservableObject, DailyCheckInProviding {
    private let defaults: UserDefaults
    private let storageKey: String
    private let calendar: Calendar
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    init(
        defaults: UserDefaults = .standard,
        calendar: Calendar = .autoupdatingCurrent,
        storageKey: String = "healthObsidian.dailyCheckIns"
    ) {
        self.defaults = defaults
        self.calendar = calendar
        self.storageKey = storageKey
    }

    func checkIn(for reportDate: Date, calendar: Calendar) -> DailyCheckIn? {
        loadAll()[DailyCheckIn.dayKey(for: reportDate, calendar: calendar)]
    }

    func checkIn(for reportDate: Date) -> DailyCheckIn? {
        checkIn(for: reportDate, calendar: calendar)
    }

    func allCheckIns() -> [String: DailyCheckIn] {
        loadAll()
    }

    func save(_ checkIn: DailyCheckIn) throws {
        let record = checkIn.normalized()
        var records = loadAll()
        records[record.dayKey] = record
        try persist(records)
    }

    func save(_ checkIn: DailyCheckIn, for reportDate: Date, calendar: Calendar? = nil) throws {
        let usedCalendar = calendar ?? self.calendar
        var record = checkIn
        record.dayKey = DailyCheckIn.dayKey(for: reportDate, calendar: usedCalendar)
        try save(record)
    }

    private func loadAll() -> [String: DailyCheckIn] {
        guard let data = defaults.data(forKey: storageKey) else {
            return [:]
        }
        return (try? decoder.decode([String: DailyCheckIn].self, from: data)) ?? [:]
    }

    private func persist(_ records: [String: DailyCheckIn]) throws {
        let data = try encoder.encode(records)
        defaults.set(data, forKey: storageKey)
    }
}
