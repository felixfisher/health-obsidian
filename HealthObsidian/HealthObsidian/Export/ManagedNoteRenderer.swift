//
//  ManagedNoteRenderer.swift
//  HealthObsidian
//

import Foundation

nonisolated struct RenderedManagedNote: Equatable, Sendable {
    var yamlInterior: String
    var bodyInterior: String
}

nonisolated enum ManagedNoteRenderer {
    static func render(
        _ health: DailyHealth,
        settings: NoteWriteSettings,
        calendar: Calendar
    ) -> RenderedManagedNote {
        let language = settings.language
        let locale = language.locale
        let date = HealthDateRange.dayStamp(health.reportDate, calendar: calendar)
        let activityDate = HealthDateRange.dayStamp(health.activityDate, calendar: calendar)
        let generatedAt = ChineseDateFormatter.yamlTimestamp(health.generatedAt, timeZone: calendar.timeZone)
        let generatedDisplay = displayTimestamp(health.generatedAt, language: language, timeZone: calendar.timeZone)

        let yaml = yamlInterior(
            health,
            settings: settings,
            date: date,
            activityDate: activityDate,
            generatedAt: generatedAt,
            calendar: calendar
        )
        let values: [String: String] = [
            "date": date,
            "activity_date": activityDate,
            "generated_at": generatedDisplay,
            "analysis": section(.analysis, health: health, settings: settings, language: language, locale: locale, calendar: calendar, activityDate: activityDate),
            "activity": section(.activity, health: health, settings: settings, language: language, locale: locale, calendar: calendar, activityDate: activityDate),
            "mobility": section(.mobility, health: health, settings: settings, language: language, locale: locale, calendar: calendar, activityDate: activityDate),
            "heart": section(.heart, health: health, settings: settings, language: language, locale: locale, calendar: calendar, activityDate: activityDate),
            "hearing": section(.hearing, health: health, settings: settings, language: language, locale: locale, calendar: calendar, activityDate: activityDate),
            "sleep": section(.sleep, health: health, settings: settings, language: language, locale: locale, calendar: calendar, activityDate: activityDate),
            "body": section(.body, health: health, settings: settings, language: language, locale: locale, calendar: calendar, activityDate: activityDate),
            "check_in": section(.checkIn, health: health, settings: settings, language: language, locale: locale, calendar: calendar, activityDate: activityDate),
            "warnings": section(.warnings, health: health, settings: settings, language: language, locale: locale, calendar: calendar, activityDate: activityDate)
        ]
        let body = NoteBodyTemplate.render(settings.bodyTemplate, values: values)
        return RenderedManagedNote(yamlInterior: yaml, bodyInterior: body)
    }

    static func sampleHealth(calendar: Calendar) -> DailyHealth {
        let reportDate = calendar.date(from: DateComponents(year: 2026, month: 8, day: 31))
            ?? Date(timeIntervalSince1970: 1_788_163_200)
        let activityDate = calendar.date(byAdding: .day, value: -1, to: calendar.startOfDay(for: reportDate))
            ?? reportDate
        let generatedAt = calendar.date(from: DateComponents(year: 2026, month: 8, day: 31, hour: 9, minute: 31))
            ?? reportDate
        let sleepStart = calendar.date(from: DateComponents(year: 2026, month: 8, day: 30, hour: 23, minute: 10))
        let sleepEnd = calendar.date(from: DateComponents(year: 2026, month: 8, day: 31, hour: 6, minute: 40))
        let measuredAt = calendar.date(from: DateComponents(year: 2026, month: 8, day: 30, hour: 7, minute: 0))

        var health = DailyHealth(
            reportDate: reportDate,
            activityDate: activityDate,
            generatedAt: generatedAt,
            activity: ActivitySummary(
                steps: 11_243,
                walkingRunningDistanceKm: 8.13,
                activeEnergyKcal: 642.5,
                exerciseMinutes: 52,
                restingEnergyKcal: 711.2,
                flightsClimbed: 12
            ),
            mobility: MobilitySummary(
                walkingStepLengthCm: 72.0,
                walkingSpeedKmh: 4.5
            ),
            heart: HeartSummary(
                heartRateMinBpm: 48,
                heartRateAvgBpm: 62.5,
                heartRateMaxBpm: 148,
                restingHeartRateBpm: 58,
                restingHeartRateMeasuredAt: generatedAt,
                hrvMs: 65.0,
                vo2Max: 46.2,
                vo2MaxMeasuredAt: measuredAt,
                respiratoryRateRpm: 14.2,
                bloodOxygenPct: 98.4
            ),
            hearing: HearingSummary(headphoneAudioExposureDb: 68.4),
            sleep: SleepSummary(
                sleepStart: sleepStart,
                sleepEnd: sleepEnd,
                totalSleepSeconds: 26_400,
                coreSeconds: 15_000,
                deepSeconds: 3_600,
                remSeconds: 6_000,
                awakeSeconds: 1_200,
                unspecifiedSeconds: 1_800,
                sourceLabel: "Watch6,4"
            ),
            body: BodyMeasurement(weightKg: 70.12, measuredAt: measuredAt),
            checkIn: DailyCheckIn(
                dayKey: "2026-08-31",
                energyLevel: 4,
                mood: .good,
                discomfort: DailyCheckIn.DiscomfortPresence.none,
                alcohol: .no,
                coffeeCups: 1,
                exerciseFeeling: .excellent,
                dailyNote: "示例预览"
            ),
            warnings: ["heart_rate: 查询失败"]
        )

        let sampleBaseline = HealthBaselineContext(
            hrvBaseline: MetricBaselineStats(mean: 58.2, stdDev: 7.4, sampleCount: 45, windowDays: 60),
            restingHeartRateBaseline: MetricBaselineStats(mean: 59.5, stdDev: 2.1, sampleCount: 48, windowDays: 60),
            activeEnergyBaseline: MetricBaselineStats(mean: 520.0, stdDev: 110.0, sampleCount: 48, windowDays: 60),
            sleepDurationBaselineSeconds: MetricBaselineStats(mean: 26_100, stdDev: 1_800, sampleCount: 7, windowDays: 7),
            recentSleepDurationsSeconds: [25_800, 26_400, 27_000, 26_100, 27_600, 26_700, 26_400],
            sleepTargetSeconds: 27_000
        )
        health.analysis = HealthAnalyticsEngine.analyze(health: health, baseline: sampleBaseline)
        return health
    }

    private static func yamlInterior(
        _ health: DailyHealth,
        settings: NoteWriteSettings,
        date: String,
        activityDate: String,
        generatedAt: String,
        calendar: Calendar
    ) -> String {
        var lines: [String] = []
        for id in HealthMetricID.allCases {
            let metric = settings.metric(id)
            guard metric.enabled else {
                continue
            }
            switch id {
            case .date:
                lines.append("\(metric.yamlKey): \(date)")
            case .activityDate:
                lines.append("\(metric.yamlKey): \(activityDate)")
            case .generatedAt:
                lines.append("\(metric.yamlKey): \(generatedAt)")
            default:
                lines.append(contentsOf: yamlLines(id: id, health: health, metric: metric, calendar: calendar))
            }
        }
        return lines.joined(separator: "\n")
    }

    private static func yamlLines(
        id: HealthMetricID,
        health: DailyHealth,
        metric: MetricWriteSettings,
        calendar: Calendar
    ) -> [String] {
        switch HealthMetricValue.raw(id, from: health) {
        case .missing:
            return ["\(metric.yamlKey):"]
        case let .int(value):
            return ["\(metric.yamlKey): \(value)"]
        case let .double(value):
            if let formatted = formattedYAMLNumber(value, id: id, metric: metric) {
                return ["\(metric.yamlKey): \(formatted)"]
            }
            return ["\(metric.yamlKey):"]
        case let .string(value):
            return ["\(metric.yamlKey): \(YAMLQuotedString.quote(value))"]
        case let .date(value):
            return ["\(metric.yamlKey): \(ChineseDateFormatter.yamlTimestamp(value, timeZone: calendar.timeZone))"]
        case let .list(values):
            if values.isEmpty {
                return ["\(metric.yamlKey):"]
            }
            return ["\(metric.yamlKey):"] + values.map { "  - \(YAMLQuotedString.quote($0))" }
        }
    }

    private static func section(
        _ group: HealthMetricGroup,
        health: DailyHealth,
        settings: NoteWriteSettings,
        language: NoteLanguage,
        locale: Locale,
        calendar: Calendar,
        activityDate: String
    ) -> String {
        let enabled = group.metricIDs.filter { settings.metric($0).enabled }
        guard !enabled.isEmpty else {
            return ""
        }

        if group == .warnings {
            guard settings.metric(.warnings).enabled, !health.warnings.isEmpty else {
                return ""
            }
            let items = health.warnings.map { "- \($0)" }.joined(separator: "\n")
            return "## \(group.sectionTitle(language: language, activityDate: activityDate))\n\n\(items)"
        }

        var skip = Set<HealthMetricID>()
        var lines: [String] = []

        if group == .analysis {
            if enabled.contains(.recoveryScore) && enabled.contains(.recoveryStatus) {
                skip.insert(.recoveryStatus)
            }
            if enabled.contains(.exertionScore) && enabled.contains(.targetExertionMin) && enabled.contains(.targetExertionMax) {
                skip.insert(.targetExertionMin)
                skip.insert(.targetExertionMax)
            }
            if enabled.contains(.stressScore) && enabled.contains(.stressLevel) {
                skip.insert(.stressLevel)
            }
        }

        if group == .heart {
            let rateIDs: [HealthMetricID] = [.heartRateMin, .heartRateAvg, .heartRateMax]
            if Set(rateIDs).isSubset(of: Set(enabled)) {
                lines.append(heartRateLine(health.heart, language: language, locale: locale))
                skip.formUnion(rateIDs)
            }
        }

        if group == .sleep {
            let startEnabled = enabled.contains(.sleepStart)
            let endEnabled = enabled.contains(.sleepEnd)
            if startEnabled && endEnabled {
                lines.append(sleepRangeLine(health.sleep, language: language, calendar: calendar))
                skip.insert(.sleepStart)
                skip.insert(.sleepEnd)
            }
        }

        for id in enabled where !skip.contains(id) {
            if id == .restingHeartRateMeasuredAt, enabled.contains(.restingHeartRate) {
                continue
            }
            if id == .vo2MaxMeasuredAt, enabled.contains(.vo2Max) {
                continue
            }
            if id == .bodyWeightMeasuredAt, enabled.contains(.bodyWeight) {
                continue
            }
            lines.append(bodyLine(
                id: id,
                health: health,
                settings: settings,
                language: language,
                locale: locale,
                calendar: calendar
            ))
        }

        if group == .analysis, let insights = health.analysis?.insights, !insights.isEmpty {
            let label = language == .chinese ? "洞察建议" : "Insights"
            lines.append("- \(label):")
            for insight in insights {
                lines.append("  - \(insight.text(language: language))")
            }
        }

        guard !lines.isEmpty else {
            return ""
        }
        return "## \(group.sectionTitle(language: language, activityDate: activityDate))\n\n\(lines.joined(separator: "\n"))"
    }

    private static func bodyLine(
        id: HealthMetricID,
        health: DailyHealth,
        settings: NoteWriteSettings,
        language: NoteLanguage,
        locale: Locale,
        calendar: Calendar
    ) -> String {
        let metric = settings.metric(id)
        let label = id.bodyLabel(language: language)
        let value = bodyValue(
            id: id,
            health: health,
            metric: metric,
            language: language,
            locale: locale,
            calendar: calendar
        )
        if id == .recoveryScore,
           settings.metric(.recoveryStatus).enabled,
           let status = health.analysis?.recoveryStatus,
           health.analysis?.recoveryScore != nil
        {
            let statusText = status.displayName(language: language)
            return language == .chinese
                ? "- \(label): \(value)（\(statusText)）"
                : "- \(label): \(value) (\(statusText))"
        }
        if id == .exertionScore,
           settings.metric(.targetExertionMin).enabled,
           settings.metric(.targetExertionMax).enabled,
           let zone = health.analysis?.targetExertionZone
        {
            let zoneText = zone.formattedText(locale: locale)
            if health.analysis?.exertionScore != nil {
                return language == .chinese
                    ? "- \(label): \(value)（目标区间: \(zoneText)）"
                    : "- \(label): \(value) (Target zone: \(zoneText))"
            } else {
                return language == .chinese
                    ? "- \(label): \(value)（推荐目标区间: \(zoneText)）"
                    : "- \(label): \(value) (Target zone: \(zoneText))"
            }
        }
        if id == .stressScore,
           settings.metric(.stressLevel).enabled,
           let level = health.analysis?.stressLevel,
           health.analysis?.stressScore != nil
        {
            let levelText = level.displayName(language: language)
            return language == .chinese
                ? "- \(label): \(value)（\(levelText)）"
                : "- \(label): \(value) (\(levelText))"
        }
        if id == .hrvBaseline,
           let delta = health.analysis?.hrvDeltaPct,
           health.analysis?.hrvBaselineMs != nil
        {
            let sign = delta >= 0 ? "+" : ""
            let formatted = formatBodyDouble(delta, digits: 1, locale: locale) ?? "\(delta)"
            return language == .chinese
                ? "- \(label): \(value)（今日 \(sign)\(formatted)%）"
                : "- \(label): \(value) (today \(sign)\(formatted)%)"
        }
        if id == .rhrBaseline,
           let delta = health.analysis?.rhrDeltaBpm,
           health.analysis?.rhrBaselineBpm != nil
        {
            let sign = delta >= 0 ? "+" : ""
            let formatted = formatBodyDouble(delta, digits: 1, locale: locale) ?? "\(delta)"
            return language == .chinese
                ? "- \(label): \(value)（今日 \(sign)\(formatted) bpm）"
                : "- \(label): \(value) (today \(sign)\(formatted) bpm)"
        }
        if id == .restingHeartRate, settings.metric(.restingHeartRateMeasuredAt).enabled,
           let measured = health.heart.restingHeartRateMeasuredAt,
           health.heart.restingHeartRateBpm != nil
        {
            return "- \(label): \(value) · \(displayTimestamp(measured, language: language, timeZone: calendar.timeZone))"
        }
        if id == .vo2Max, settings.metric(.vo2MaxMeasuredAt).enabled,
           let measured = health.heart.vo2MaxMeasuredAt,
           health.heart.vo2Max != nil
        {
            return "- \(label): \(value) · \(displayTimestamp(measured, language: language, timeZone: calendar.timeZone))"
        }
        if id == .bodyWeight, settings.metric(.bodyWeightMeasuredAt).enabled,
           let measured = health.body.measuredAt,
           health.body.weightKg != nil
        {
            return "- \(label): \(value) · \(displayTimestamp(measured, language: language, timeZone: calendar.timeZone))"
        }
        return "- \(label): \(value)"
    }

    private static func bodyValue(
        id: HealthMetricID,
        health: DailyHealth,
        metric: MetricWriteSettings,
        language: NoteLanguage,
        locale: Locale,
        calendar: Calendar
    ) -> String {
        if id == .coffeeCups, let cups = health.checkIn?.normalized().coffeeCups {
            return coffeeText(cups, language: language, locale: locale)
        }
        if let checkInText = checkInDisplay(id: id, health: health, language: language) {
            return checkInText
        }
        if id == .recoveryStatus {
            return health.analysis?.recoveryStatus?.displayName(language: language) ?? language.noDataText
        }
        if id == .stressLevel {
            return health.analysis?.stressLevel?.displayName(language: language) ?? language.noDataText
        }
        if id == .sleepDebt {
            guard let minutes = health.analysis?.sleepDebtMinutes else {
                return language.noDataText
            }
            return durationText(Double(minutes * 60), language: language)
        }
        if id == .recoveryScore || id == .sleepScore || id == .bodyBattery {
            if case let .int(value) = HealthMetricValue.raw(id, from: health) {
                return "\(value)%"
            }
            return language.noDataText
        }
        if id == .exertionScore {
            if case let .double(value) = HealthMetricValue.raw(id, from: health),
               let number = formattedBodyNumber(value, id: id, metric: metric, locale: locale)
            {
                return "\(number) / 10"
            }
            return language.noDataText
        }

        switch HealthMetricValue.raw(id, from: health) {
        case .missing:
            return language.noDataText
        case let .int(value):
            return value.formatted(.number.grouping(.automatic).locale(locale))
        case let .double(value):
            if metric.unit == .second, id.canonicalUnit == .second {
                return durationText(value, language: language)
            }
            guard let number = formattedBodyNumber(value, id: id, metric: metric, locale: locale) else {
                return language.noDataText
            }
            let unit = metric.unit.displaySymbol
            if unit == "%" {
                return "\(number)%"
            }
            return unit.isEmpty ? number : "\(number) \(unit)"
        case let .string(value):
            if id == .discomfortNote || id == .dailyNote {
                return singleLine(value)
            }
            return value
        case let .date(value):
            return displayTimestamp(value, language: language, timeZone: calendar.timeZone)
        case let .list(values):
            return values.isEmpty ? language.noDataText : values.joined(separator: ", ")
        }
    }

    private static func checkInDisplay(id: HealthMetricID, health: DailyHealth, language: NoteLanguage) -> String? {
        let record = health.checkIn?.normalized()
        switch id {
        case .mood:
            return record?.mood.map { $0.displayName(language: language) } ?? language.noDataText
        case .discomfort:
            return record?.discomfort.map { $0.displayName(language: language) } ?? language.noDataText
        case .alcohol:
            return record?.alcohol.map { $0.displayName(language: language) } ?? language.noDataText
        case .exerciseFeeling:
            return record?.exerciseFeeling.map { $0.displayName(language: language) } ?? language.noDataText
        case .discomfortNote:
            return singleLine(record?.discomfortNote, fallback: language.noDataText)
        case .dailyNote:
            return singleLine(record?.dailyNote, fallback: language.noDataText)
        default:
            return nil
        }
    }

    private static func heartRateLine(_ heart: HeartSummary, language: NoteLanguage, locale: Locale) -> String {
        let label = language == .chinese ? "心率" : "Heart Rate"
        guard heart.heartRateMinBpm != nil || heart.heartRateAvgBpm != nil || heart.heartRateMaxBpm != nil else {
            return "- \(label): \(language.noDataText)"
        }
        let min = heart.heartRateMinBpm.flatMap { formatBodyDouble($0, digits: 1, locale: locale) } ?? language.noDataText
        let avg = heart.heartRateAvgBpm.flatMap { formatBodyDouble($0, digits: 1, locale: locale) } ?? language.noDataText
        let max = heart.heartRateMaxBpm.flatMap { formatBodyDouble($0, digits: 1, locale: locale) } ?? language.noDataText
        return "- \(label): \(min) / \(avg) / \(max) bpm"
    }

    private static func sleepRangeLine(_ sleep: SleepSummary?, language: NoteLanguage, calendar: Calendar) -> String {
        let label = language == .chinese ? "睡眠时段" : "Sleep"
        let start = sleep?.sleepStart.map { displayTimestamp($0, language: language, timeZone: calendar.timeZone) } ?? language.noDataText
        let end = sleep?.sleepEnd.map { displayTimestamp($0, language: language, timeZone: calendar.timeZone) } ?? language.noDataText
        return "- \(label): \(start) → \(end)"
    }

    private static func coffeeText(_ cups: Int, language: NoteLanguage, locale: Locale) -> String {
        let number = cups.formatted(.number.grouping(.automatic).locale(locale))
        switch language {
        case .chinese:
            return "\(number) 杯"
        case .english:
            return cups == 1 ? "\(number) cup" : "\(number) cups"
        }
    }

    private static func durationText(_ seconds: Double, language: NoteLanguage) -> String {
        guard let total = HealthValueNormalizer.intDurationSeconds(seconds) else {
            return language.noDataText
        }
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        switch language {
        case .english:
            if hours > 0 {
                return "\(hours)h \(minutes)m"
            }
            return "\(minutes)m"
        case .chinese:
            if hours > 0 {
                return "\(hours)小时\(minutes)分钟"
            }
            return "\(minutes)分钟"
        }
    }

    private static func formattedYAMLNumber(_ value: Double, id: HealthMetricID, metric: MetricWriteSettings) -> String? {
        let converted: Double?
        if metric.unit == id.canonicalUnit || metric.unit == .none {
            converted = value
        } else {
            converted = HealthMetricValue.convert(value, from: id.canonicalUnit, to: metric.unit)
        }
        guard let converted else {
            return nil
        }
        if metric.unit == .second {
            return HealthValueNormalizer.intDurationSeconds(converted).map(String.init)
        }
        return YAMLQuotedString.decimal(converted, maximumFractionDigits: metric.decimalPlaces)
    }

    private static func formattedBodyNumber(
        _ value: Double,
        id: HealthMetricID,
        metric: MetricWriteSettings,
        locale: Locale
    ) -> String? {
        let converted: Double?
        if metric.unit == id.canonicalUnit || metric.unit == .none {
            converted = value
        } else {
            converted = HealthMetricValue.convert(value, from: id.canonicalUnit, to: metric.unit)
        }
        guard let converted else {
            return nil
        }
        return formatBodyDouble(converted, digits: metric.decimalPlaces, locale: locale)
    }

    private static func formatBodyDouble(_ value: Double, digits: Int, locale: Locale) -> String? {
        guard value.isFinite else {
            return nil
        }
        return value.formatted(.number.precision(.fractionLength(0...max(digits, 0))).locale(locale))
    }

    private static func displayTimestamp(_ date: Date, language: NoteLanguage, timeZone: TimeZone) -> String {
        switch language {
        case .chinese:
            return ChineseDateFormatter.dateTime(date, timeZone: timeZone)
        case .english:
            var style = Date.FormatStyle(date: .long, time: .shortened).locale(NoteLanguage.english.locale)
            style.timeZone = timeZone
            return date.formatted(style)
        }
    }

    private static func singleLine(_ value: String?, fallback: String = "No data") -> String {
        guard let value, !value.isEmpty else {
            return fallback
        }
        return value
            .replacingOccurrences(of: "\r\n", with: " ")
            .replacingOccurrences(of: "\n", with: " ")
            .replacingOccurrences(of: "\r", with: " ")
    }
}
