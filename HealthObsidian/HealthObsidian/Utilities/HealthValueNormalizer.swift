//
//  HealthValueNormalizer.swift
//  HealthObsidian
//

import Foundation

nonisolated enum HealthValueNormalizer {
    static func stepCount(from value: Double) -> Int? {
        intCount(from: value)
    }

    static func intCount(from value: Double) -> Int? {
        guard let valid = nonNegativeFinite(value) else {
            return nil
        }
        let rounded = valid.rounded()
        guard rounded.isFinite else {
            return nil
        }
        return Int(exactly: rounded)
    }

    static func nonNegativeFinite(_ value: Double) -> Double? {
        guard value.isFinite, value >= 0 else {
            return nil
        }
        return value
    }

    static func rounded(_ value: Double, scale: Int) -> Double? {
        guard let valid = nonNegativeFinite(value) else {
            return nil
        }
        let factor = pow(10.0, Double(scale))
        guard factor.isFinite, factor > 0 else {
            return nil
        }
        let scaled = valid * factor
        guard scaled.isFinite else {
            return nil
        }
        let roundedScaled = scaled.rounded()
        guard roundedScaled.isFinite else {
            return nil
        }
        let result = roundedScaled / factor
        guard result.isFinite else {
            return nil
        }
        return result
    }

    static func metersToKilometers(_ meters: Double) -> Double? {
        guard let valid = nonNegativeFinite(meters) else {
            return nil
        }
        let kilometers = valid / 1_000
        guard kilometers.isFinite else {
            return nil
        }
        return rounded(kilometers, scale: 3)
    }

    static func metersToCentimeters(_ meters: Double) -> Double? {
        guard let valid = nonNegativeFinite(meters) else {
            return nil
        }
        let centimeters = valid * 100
        guard centimeters.isFinite else {
            return nil
        }
        return rounded(centimeters, scale: 1)
    }

    static func metersPerSecondToKilometersPerHour(_ metersPerSecond: Double) -> Double? {
        guard let valid = nonNegativeFinite(metersPerSecond) else {
            return nil
        }
        let kilometersPerHour = valid * 3.6
        guard kilometersPerHour.isFinite else {
            return nil
        }
        return rounded(kilometersPerHour, scale: 2)
    }

    static func kilocalories(_ value: Double) -> Double? {
        rounded(value, scale: 1)
    }

    static func exerciseMinutes(_ value: Double) -> Double? {
        guard let valid = rounded(value, scale: 1), valid <= 1_440 else {
            return nil
        }
        return valid
    }

    static func decibels(_ value: Double) -> Double? {
        rounded(value, scale: 1)
    }

    static func heartRateBPM(_ value: Double) -> Double? {
        guard let valid = rounded(value, scale: 1), valid > 0, valid < 400 else {
            return nil
        }
        return valid
    }

    static func hrvMilliseconds(_ value: Double) -> Double? {
        guard let valid = rounded(value, scale: 1), valid > 0, valid < 500 else {
            return nil
        }
        return valid
    }

    static func vo2Max(_ value: Double) -> Double? {
        guard let valid = rounded(value, scale: 1), valid > 0, valid < 120 else {
            return nil
        }
        return valid
    }

    static func respiratoryRate(_ value: Double) -> Double? {
        guard let valid = rounded(value, scale: 1), valid > 0, valid < 80 else {
            return nil
        }
        return valid
    }

    static func bloodOxygenPercent(fromFraction fraction: Double) -> Double? {
        guard let validFraction = nonNegativeFinite(fraction) else {
            return nil
        }
        let percentage = validFraction <= 1.0 ? validFraction * 100.0 : validFraction
        guard let valid = rounded(percentage, scale: 1), valid >= 50, valid <= 100 else {
            return nil
        }
        return valid
    }

    static func weightKilograms(_ value: Double) -> Double? {
        guard let valid = rounded(value, scale: 2), valid > 0, valid < 500 else {
            return nil
        }
        return valid
    }

    static func durationSeconds(_ value: TimeInterval) -> TimeInterval? {
        guard let valid = nonNegativeFinite(value) else {
            return nil
        }
        let rounded = valid.rounded()
        guard rounded.isFinite else {
            return nil
        }
        return rounded
    }

    static func intDurationSeconds(_ value: TimeInterval?) -> Int? {
        guard let value else {
            return nil
        }
        return intCount(from: value)
    }

    static func hoursMinutes(_ seconds: TimeInterval?) -> String {
        guard let total = intDurationSeconds(seconds) else {
            return "No data"
        }
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        if hours > 0 {
            return "\(hours)h \(minutes)m"
        }
        return "\(minutes)m"
    }
}
