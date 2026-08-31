//
//  DailyCheckIn.swift
//  HealthObsidian
//

import Foundation

nonisolated struct DailyCheckIn: Codable, Equatable, Sendable {
    static let energyRange = 1...5
    static let coffeeRange = 0...20

    var dayKey: String
    var energyLevel: Int?
    var mood: Mood?
    var discomfort: DiscomfortPresence?
    var discomfortNote: String?
    var alcohol: AlcoholIntake?
    var coffeeCups: Int?
    var exerciseFeeling: ExerciseFeeling?
    var dailyNote: String?

    nonisolated enum Mood: String, Codable, Equatable, Sendable, CaseIterable {
        case veryBad = "very_bad"
        case poor = "poor"
        case average = "average"
        case good = "good"
        case excellent = "excellent"

        var chineseName: String {
            switch self {
            case .veryBad: "很差"
            case .poor: "较差"
            case .average: "一般"
            case .good: "不错"
            case .excellent: "很好"
            }
        }

        var markdownText: String {
            switch self {
            case .veryBad: "Very bad"
            case .poor: "Poor"
            case .average: "Average"
            case .good: "Good"
            case .excellent: "Excellent"
            }
        }

        func displayName(language: NoteLanguage) -> String {
            language == .chinese ? chineseName : markdownText
        }
    }

    nonisolated enum DiscomfortPresence: String, Codable, Equatable, Sendable, CaseIterable {
        case none
        case present

        var chineseName: String {
            switch self {
            case .none: "无"
            case .present: "有"
            }
        }

        var markdownText: String {
            switch self {
            case .none: "None"
            case .present: "Present"
            }
        }

        func displayName(language: NoteLanguage) -> String {
            language == .chinese ? chineseName : markdownText
        }
    }

    nonisolated enum AlcoholIntake: String, Codable, Equatable, Sendable, CaseIterable {
        case no
        case yes

        var chineseName: String {
            switch self {
            case .no: "否"
            case .yes: "是"
            }
        }

        var markdownText: String {
            switch self {
            case .no: "No"
            case .yes: "Yes"
            }
        }

        func displayName(language: NoteLanguage) -> String {
            language == .chinese ? chineseName : markdownText
        }
    }

    nonisolated enum ExerciseFeeling: String, Codable, Equatable, Sendable, CaseIterable {
        case noExercise = "no_exercise"
        case veryBad = "very_bad"
        case poor = "poor"
        case average = "average"
        case good = "good"
        case excellent = "excellent"

        var chineseName: String {
            switch self {
            case .noExercise: "未运动"
            case .veryBad: "很差"
            case .poor: "较差"
            case .average: "一般"
            case .good: "不错"
            case .excellent: "很好"
            }
        }

        var markdownText: String {
            switch self {
            case .noExercise: "No exercise"
            case .veryBad: "Very bad"
            case .poor: "Poor"
            case .average: "Average"
            case .good: "Good"
            case .excellent: "Excellent"
            }
        }

        func displayName(language: NoteLanguage) -> String {
            language == .chinese ? chineseName : markdownText
        }
    }

    static func dayKey(for date: Date, calendar: Calendar) -> String {
        HealthDateRange.dayStamp(calendar.startOfDay(for: date), calendar: calendar)
    }

    var hasRecordedContent: Bool {
        let record = normalized()
        return record.energyLevel != nil
            || record.mood != nil
            || record.discomfort != nil
            || record.alcohol != nil
            || record.coffeeCups != nil
            || record.exerciseFeeling != nil
            || record.dailyNote != nil
    }

    func normalized() -> DailyCheckIn {
        var record = self
        if let energy = energyLevel, !Self.energyRange.contains(energy) {
            record.energyLevel = nil
        }
        if let cups = coffeeCups {
            if cups < Self.coffeeRange.lowerBound {
                record.coffeeCups = nil
            } else if cups > Self.coffeeRange.upperBound {
                record.coffeeCups = Self.coffeeRange.upperBound
            }
        }
        record.dailyNote = trimmedOrNil(dailyNote)
        if record.discomfort == .present {
            record.discomfortNote = trimmedOrNil(discomfortNote)
        } else {
            record.discomfortNote = nil
        }
        return record
    }

    private func trimmedOrNil(_ value: String?) -> String? {
        guard let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty else {
            return nil
        }
        return trimmed
    }
}
