//
//  HealthAnalysisView.swift
//  HealthObsidian
//

import Charts
import SwiftUI

struct HealthAnalysisView: View {
    @ObservedObject var analysisManager: HealthAnalysisManager
    @ObservedObject var historyStore: HealthAnalysisHistoryStore
    @Binding var reportDate: Date

    @State private var selectedTrendMetric: TrendMetric = .recovery
    @State private var showSamplePreview = false

    private var calendar: Calendar { .autoupdatingCurrent }

    private enum TrendMetric: String, CaseIterable, Identifiable {
        case recovery = "恢复度"
        case sleep = "睡眠"
        case exertion = "负荷"

        var id: String { rawValue }
    }

    private var displayedHealth: DailyHealth? {
        if showSamplePreview {
            return ManagedNoteRenderer.sampleHealth(calendar: calendar)
        }
        return analysisManager.currentHealth
    }

    private var displayedTrend: [DailyAnalysisSnapshot] {
        if showSamplePreview {
            return Self.sampleTrendSnapshots(endingAt: reportDate, calendar: calendar)
        }
        return analysisManager.recentTrend
    }

    private var displayedImpacts: [LifestyleImpactItem] {
        if showSamplePreview {
            return Self.sampleLifestyleImpacts
        }
        return analysisManager.lifestyleImpacts
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    dateAndActionHeader

                    if showSamplePreview {
                        sampleBanner
                    }

                    if case let .failed(message) = analysisManager.state, !showSamplePreview {
                        errorBanner(message)
                    }

                    if let health = displayedHealth, let analysis = health.analysis {
                        coreGaugesCard(health: health, analysis: analysis)
                        batteryAndStressRow(analysis: analysis)
                        if !analysis.insights.isEmpty {
                            insightsCard(analysis: analysis)
                        }
                        vitalsBaselineCard(health: health, analysis: analysis)
                    } else {
                        emptyAnalysisCard
                    }

                    trendChartCard
                    lifestyleImpactCard
                    sleepTargetCard
                }
                .padding(20)
            }
            .navigationTitle("健康分析")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showSamplePreview.toggle()
                    } label: {
                        Text(showSamplePreview ? "退出示例" : "示例预览")
                            .font(.subheadline)
                    }
                }
            }
            .onAppear {
                reportDate = HealthDateRange.clampedReportDate(reportDate, now: .now, calendar: calendar)
                analysisManager.refreshDerivedCaches(for: reportDate)
            }
            .onChange(of: reportDate) { _, newValue in
                let clamped = HealthDateRange.clampedReportDate(newValue, now: .now, calendar: calendar)
                if clamped != newValue {
                    reportDate = clamped
                    return
                }
                analysisManager.refreshDerivedCaches(for: clamped)
            }
        }
    }

    // MARK: - Header & Banners

    private var dateAndActionHeader: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                DatePicker(
                    "分析日期",
                    selection: $reportDate,
                    in: ...Date.now,
                    displayedComponents: .date
                )
                .datePickerStyle(.compact)

                Spacer(minLength: 8)

                Button {
                    showSamplePreview = false
                    Task {
                        await analysisManager.loadAnalysis(for: reportDate)
                    }
                } label: {
                    HStack(spacing: 6) {
                        if analysisManager.state.isBusy {
                            ProgressView()
                                .controlSize(.small)
                        } else {
                            Image(systemName: "arrow.clockwise")
                        }
                        Text(analysisManager.state.isBusy ? "分析中…" : "读取分析")
                            .fontWeight(.semibold)
                    }
                }
                .buttonStyle(.borderedProminent)
                .tint(.green)
                .disabled(analysisManager.state.isBusy)
            }

            Text("基于 Apple Health 60 天个人滚动基线，计算恢复度、运动负荷、睡眠质量、身体电量与压力状态。")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .padding(16)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18))
    }

    private var sampleBanner: some View {
        HStack(spacing: 10) {
            Image(systemName: "sparkles")
                .foregroundStyle(.blue)
            Text("当前正在展示示例数据预览，点击「读取分析」可加载你的真实 Apple Health 数据。")
                .font(.footnote)
                .foregroundStyle(.secondary)
            Spacer(minLength: 0)
        }
        .padding(12)
        .background(.blue.opacity(0.1), in: RoundedRectangle(cornerRadius: 12))
    }

    private func errorBanner(_ message: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
            Text(message)
                .font(.footnote)
            Spacer(minLength: 0)
        }
        .padding(12)
        .background(.orange.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
    }

    private var emptyAnalysisCard: some View {
        VStack(spacing: 14) {
            Image(systemName: "waveform.path.ecg")
                .font(.system(size: 40))
                .foregroundStyle(.green)

            Text("查看你的今日身体状态")
                .font(.headline)

            Text("点击上方「读取分析」读取 Apple Health 与 60 天个人基线，生成恢复度、目标负荷区间与睡眠分析。")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            Button {
                showSamplePreview = true
            } label: {
                Text("先看示例效果")
                    .fontWeight(.medium)
            }
            .buttonStyle(.bordered)
        }
        .padding(24)
        .frame(maxWidth: .infinity)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18))
    }

    // MARK: - Core Athlytic-Style Dashboard

    private func coreGaugesCard(health: DailyHealth, analysis: DailyHealthAnalysis) -> some View {
        VStack(spacing: 18) {
            HStack(alignment: .top, spacing: 12) {
                RingGaugeView(
                    title: "恢复度",
                    valueText: analysis.recoveryScore.map { "\($0)%" } ?? "--",
                    subtitle: analysis.recoveryStatus?.displayName(language: .chinese) ?? "无数据",
                    progress: analysis.recoveryScore.map { Double($0) / 100.0 } ?? 0,
                    color: recoveryColor(analysis.recoveryStatus)
                )

                RingGaugeView(
                    title: "睡眠",
                    valueText: analysis.sleepScore.map { "\($0)%" } ?? "--",
                    subtitle: HealthValueNormalizer.hoursMinutes(health.sleep?.totalSleepSeconds),
                    progress: analysis.sleepScore.map { Double($0) / 100.0 } ?? 0,
                    color: .indigo
                )

                RingGaugeView(
                    title: "运动负荷",
                    valueText: analysis.exertionScore.map { String(format: "%.1f", $0) } ?? "--",
                    subtitle: "/ 10",
                    progress: analysis.exertionScore.map { $0 / 10.0 } ?? 0,
                    color: .orange
                )
            }

            if let zone = analysis.targetExertionZone {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Label("今日目标负荷区间", systemImage: "target")
                            .font(.subheadline.weight(.semibold))
                        Spacer()
                        Text(zone.formattedText())
                            .font(.subheadline.monospacedDigit().bold())
                            .foregroundStyle(recoveryColor(analysis.recoveryStatus))
                    }

                    TargetExertionBarView(
                        zone: zone,
                        actualExertion: analysis.exertionScore,
                        accentColor: recoveryColor(analysis.recoveryStatus)
                    )

                    if let status = analysis.recoveryStatus {
                        Text(status.guidance(language: .chinese))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(14)
                .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 14))
            }
        }
        .padding(18)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18))
    }

    // MARK: - Body Battery & Stress

    private func batteryAndStressRow(analysis: DailyHealthAnalysis) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Image(systemName: "battery.75percent")
                        .foregroundStyle(.teal)
                    Text("身体电量")
                        .font(.subheadline.weight(.semibold))
                }
                Text(analysis.bodyBattery.map { "\($0)%" } ?? "无数据")
                    .font(.title2.bold().monospacedDigit())
                ProgressView(value: Double(analysis.bodyBattery ?? 0), total: 100)
                    .tint(.teal)
                Text("综合恢复、睡眠与前日消耗")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))

            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Image(systemName: "waveform.path.ecg.rectangle")
                        .foregroundStyle(stressColor(analysis.stressLevel))
                    Text("静息压力")
                        .font(.subheadline.weight(.semibold))
                }
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(analysis.stressScore.map { "\($0)" } ?? "无数据")
                        .font(.title2.bold().monospacedDigit())
                    if let level = analysis.stressLevel {
                        Text(level.displayName(language: .chinese))
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(stressColor(level))
                    }
                }
                ProgressView(value: Double(analysis.stressScore ?? 0), total: 100)
                    .tint(stressColor(analysis.stressLevel))
                Text("基于 HRV 与心率基线偏离")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
        }
    }

    // MARK: - Actionable Insights

    private func insightsCard(analysis: DailyHealthAnalysis) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("每日健康洞察", systemImage: "lightbulb.max")
                .font(.headline)

            ForEach(Array(analysis.insights.enumerated()), id: \.offset) { _, insight in
                HStack(alignment: .top, spacing: 10) {
                    Circle()
                        .fill(.green)
                        .frame(width: 6, height: 6)
                        .padding(.top, 7)
                    Text(insight.text(language: .chinese))
                        .font(.subheadline)
                        .foregroundStyle(.primary)
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18))
    }

    // MARK: - Vitals & 60-Day Baseline Comparison

    private func vitalsBaselineCard(health: DailyHealth, analysis: DailyHealthAnalysis) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("核心生理指标与个人基线", systemImage: "heart.text.square")
                    .font(.headline)
                Spacer()
                if analysis.baselineSampleDays > 0 {
                    Text("基线 \(analysis.baselineSampleDays) 天")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                MetricBaselineTile(
                    title: "HRV (SDNN)",
                    value: health.heart.hrvMs.map { String(format: "%.1f ms", $0) } ?? "无数据",
                    deltaText: analysis.hrvDeltaPct.map { String(format: "%+.1f%% vs 基线", $0) },
                    isPositive: (analysis.hrvDeltaPct ?? 0) >= 0
                )

                MetricBaselineTile(
                    title: "静息心率",
                    value: health.heart.restingHeartRateBpm.map { String(format: "%.1f bpm", $0) } ?? "无数据",
                    deltaText: analysis.rhrDeltaBpm.map { String(format: "%+.1f bpm vs 基线", $0) },
                    isPositive: (analysis.rhrDeltaBpm ?? 0) <= 0
                )

                MetricBaselineTile(
                    title: "活动能量",
                    value: health.activity.activeEnergyKcal.map { String(format: "%.0f kcal", $0) } ?? "无数据",
                    deltaText: health.activity.exerciseMinutes.map { String(format: "锻炼 %.0f 分钟", $0) },
                    isPositive: true
                )

                MetricBaselineTile(
                    title: "VO₂ Max",
                    value: health.heart.vo2Max.map { String(format: "%.1f", $0) } ?? "无数据",
                    deltaText: health.heart.vo2Max != nil ? "mL/kg·min" : nil,
                    isPositive: true
                )

                MetricBaselineTile(
                    title: "近 7 日睡眠债",
                    value: formatSleepDebt(analysis.sleepDebtMinutes),
                    deltaText: analysis.sleepEfficiencyPct.map { String(format: "效率 %.1f%%", $0) },
                    isPositive: (analysis.sleepDebtMinutes ?? 0) < 60
                )

                MetricBaselineTile(
                    title: "修复性睡眠",
                    value: analysis.restorativeSleepPct.map { String(format: "%.1f%%", $0) } ?? "无数据",
                    deltaText: restorativeSubtitle(health: health),
                    isPositive: (analysis.restorativeSleepPct ?? 0) >= 35
                )
            }
        }
        .padding(16)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18))
    }

    // MARK: - 7-Day Trend Chart

    private var trendChartCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("近 7 天趋势", systemImage: "chart.xyaxis.line")
                    .font(.headline)
                Spacer()
                Picker("趋势指标", selection: $selectedTrendMetric) {
                    ForEach(TrendMetric.allCases) { metric in
                        Text(metric.rawValue).tag(metric)
                    }
                }
                .pickerStyle(.segmented)
                .frame(maxWidth: 190)
            }

            let points = trendPoints(from: displayedTrend, metric: selectedTrendMetric)
            if points.count >= 2 {
                Chart(points) { point in
                    AreaMark(
                        x: .value("日期", point.shortLabel),
                        y: .value(selectedTrendMetric.rawValue, point.value)
                    )
                    .foregroundStyle(trendColor(selectedTrendMetric).opacity(0.18))
                    .interpolationMethod(.catmullRom)

                    LineMark(
                        x: .value("日期", point.shortLabel),
                        y: .value(selectedTrendMetric.rawValue, point.value)
                    )
                    .foregroundStyle(trendColor(selectedTrendMetric))
                    .lineStyle(StrokeStyle(lineWidth: 2.5))
                    .interpolationMethod(.catmullRom)

                    PointMark(
                        x: .value("日期", point.shortLabel),
                        y: .value(selectedTrendMetric.rawValue, point.value)
                    )
                    .foregroundStyle(trendColor(selectedTrendMetric))
                }
                .chartYScale(domain: selectedTrendMetric == .exertion ? 0...10 : 0...100)
                .frame(height: 170)
            } else {
                Text("每次读取分析或导出日报会自动保存本机趋势快照。累计满 2 天后，这里将展示近 7 天趋势变化。")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 10)
            }
        }
        .padding(16)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18))
    }

    // MARK: - Lifestyle Impact Analysis (Athlytic Journal + Impact)

    private var lifestyleImpactCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("生活方式影响分析", systemImage: "chart.bar.doc.horizontal")
                .font(.headline)

            Text("结合你在「身体感受」页的记录，量化饮酒、咖啡、不适与运动状态对恢复度、睡眠和 HRV 的个人影响。")
                .font(.footnote)
                .foregroundStyle(.secondary)

            ForEach(displayedImpacts) { item in
                HStack(spacing: 12) {
                    Image(systemName: item.factor.systemImage)
                        .font(.title3)
                        .foregroundStyle(.blue)
                        .frame(width: 28)

                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.factor.title(language: .chinese))
                            .font(.subheadline.weight(.semibold))
                        Text("记录 \(item.exposedDays) 天 vs 对照 \(item.controlDays) 天")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    Spacer()

                    if item.hasSufficientData {
                        VStack(alignment: .trailing, spacing: 2) {
                            if let rec = item.recoveryDelta {
                                Text(String(format: "恢复 %+.1f%%", rec))
                                    .font(.caption.bold().monospacedDigit())
                                    .foregroundStyle(rec >= 0 ? .green : .orange)
                            }
                            if let sleep = item.sleepScoreDelta {
                                Text(String(format: "睡眠 %+.1f%%", sleep))
                                    .font(.caption2.monospacedDigit())
                                    .foregroundStyle(.secondary)
                            }
                        }
                    } else {
                        Text("样本积累中")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Color(.tertiarySystemFill), in: Capsule())
                    }
                }
                .padding(.vertical, 4)
            }
        }
        .padding(16)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18))
    }

    // MARK: - Sleep Target Setting

    private var sleepTargetCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Stepper(
                value: $historyStore.sleepTargetHours,
                in: 5.5...10.5,
                step: 0.5
            ) {
                HStack {
                    Label("每日睡眠目标", systemImage: "bed.double")
                        .font(.subheadline.weight(.semibold))
                    Spacer()
                    Text(String(format: "%.1f 小时", historyStore.sleepTargetHours))
                        .font(.subheadline.monospacedDigit())
                        .foregroundStyle(.indigo)
                }
            }

            Text("用于计算睡眠评分与近 7 日睡眠债。调整后重新点击「读取分析」或导出日报生效。")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(16)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18))
    }

    // MARK: - Formatting Helpers

    private func recoveryColor(_ status: RecoveryStatus?) -> Color {
        switch status {
        case .optimal: .green
        case .moderate: .yellow
        case .low: .red
        case nil: .gray
        }
    }

    private func stressColor(_ level: StressLevel?) -> Color {
        switch level {
        case .low: .green
        case .moderate: .blue
        case .elevated: .orange
        case .high: .red
        case nil: .gray
        }
    }

    private func trendColor(_ metric: TrendMetric) -> Color {
        switch metric {
        case .recovery: .green
        case .sleep: .indigo
        case .exertion: .orange
        }
    }

    private func formatSleepDebt(_ minutes: Int?) -> String {
        guard let minutes else { return "无数据" }
        if minutes == 0 { return "无欠睡" }
        let hours = minutes / 60
        let mins = minutes % 60
        if hours > 0 {
            return "\(hours)h \(mins)m"
        }
        return "\(mins)m"
    }

    private func restorativeSubtitle(health: DailyHealth) -> String? {
        var parts: [String] = []
        if let resp = health.heart.respiratoryRateRpm {
            parts.append(String(format: "呼吸 %.1f", resp))
        }
        if let spo2 = health.heart.bloodOxygenPct {
            parts.append(String(format: "血氧 %.1f%%", spo2))
        }
        return parts.isEmpty ? "深睡 + REM" : parts.joined(separator: " · ")
    }

    private struct TrendPoint: Identifiable {
        var id: String
        var shortLabel: String
        var value: Double
    }

    private func trendPoints(from snapshots: [DailyAnalysisSnapshot], metric: TrendMetric) -> [TrendPoint] {
        snapshots.compactMap { snap in
            let value: Double?
            switch metric {
            case .recovery: value = snap.recoveryScore.map(Double.init)
            case .sleep: value = snap.sleepScore.map(Double.init)
            case .exertion: value = snap.exertionScore
            }
            guard let value else { return nil }
            let short = String(snap.dayKey.suffix(5))
            return TrendPoint(id: snap.dayKey, shortLabel: short, value: value)
        }
    }

    private static func sampleTrendSnapshots(endingAt date: Date, calendar: Calendar) -> [DailyAnalysisSnapshot] {
        let samples: [(rec: Int, sleep: Int, ex: Double, hrv: Double)] = [
            (72, 81, 5.8, 57.5),
            (61, 74, 7.6, 53.0),
            (54, 70, 6.9, 50.8),
            (68, 84, 4.2, 58.1),
            (79, 88, 6.1, 62.4),
            (76, 86, 7.1, 60.5),
            (83, 91, 6.4, 65.0)
        ]
        let end = calendar.startOfDay(for: date)
        return samples.enumerated().compactMap { idx, item in
            let offset = idx - (samples.count - 1)
            guard let day = calendar.date(byAdding: .day, value: offset, to: end) else { return nil }
            return DailyAnalysisSnapshot(
                dayKey: HealthDateRange.dayStamp(day, calendar: calendar),
                recoveryScore: item.rec,
                exertionScore: item.ex,
                sleepScore: item.sleep,
                bodyBattery: min(100, item.rec + 2),
                stressScore: max(15, 100 - item.rec),
                hrvMs: item.hrv,
                restingHeartRateBpm: 58,
                sleepTotalSeconds: 26_400,
                updatedAt: day
            )
        }
    }

    private static let sampleLifestyleImpacts: [LifestyleImpactItem] = [
        LifestyleImpactItem(factor: .alcohol, exposedDays: 4, controlDays: 14, recoveryDelta: -12.5, sleepScoreDelta: -8.3, hrvDeltaMs: -7.2),
        LifestyleImpactItem(factor: .highCaffeine, exposedDays: 6, controlDays: 12, recoveryDelta: -4.1, sleepScoreDelta: -5.6, hrvDeltaMs: -2.4),
        LifestyleImpactItem(factor: .discomfort, exposedDays: 3, controlDays: 15, recoveryDelta: -14.2, sleepScoreDelta: -6.0, hrvDeltaMs: -8.9),
        LifestyleImpactItem(factor: .greatWorkout, exposedDays: 8, controlDays: 7, recoveryDelta: +6.4, sleepScoreDelta: +4.8, hrvDeltaMs: +3.5)
    ]
}

private struct RingGaugeView: View {
    let title: String
    let valueText: String
    let subtitle: String
    let progress: Double
    let color: Color

    var body: some View {
        VStack(spacing: 8) {
            ZStack {
                Circle()
                    .stroke(color.opacity(0.18), lineWidth: 9)

                Circle()
                    .trim(from: 0, to: min(max(progress, 0), 1))
                    .stroke(color, style: StrokeStyle(lineWidth: 9, lineCap: .round))
                    .rotationEffect(.degrees(-90))

                VStack(spacing: 1) {
                    Text(valueText)
                        .font(.headline.bold().monospacedDigit())
                    Text(subtitle)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }
                .padding(.horizontal, 6)
            }
            .frame(width: 88, height: 88)

            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.primary)
        }
        .frame(maxWidth: .infinity)
    }
}

private struct TargetExertionBarView: View {
    let zone: TargetExertionZone
    let actualExertion: Double?
    let accentColor: Color

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let minX = CGFloat(min(max(zone.min / 10.0, 0), 1)) * width
            let maxX = CGFloat(min(max(zone.max / 10.0, 0), 1)) * width
            let zoneWidth = max(12, maxX - minX)

            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color.secondary.opacity(0.18))
                    .frame(height: 10)

                Capsule()
                    .fill(accentColor.opacity(0.75))
                    .frame(width: zoneWidth, height: 10)
                    .offset(x: minX)

                if let actual = actualExertion {
                    let dotX = CGFloat(min(max(actual / 10.0, 0), 1)) * width
                    Circle()
                        .fill(.orange)
                        .overlay(Circle().stroke(.white, lineWidth: 2))
                        .frame(width: 14, height: 14)
                        .offset(x: max(0, min(width - 14, dotX - 7)))
                }
            }
        }
        .frame(height: 16)
    }
}

private struct MetricBaselineTile: View {
    let title: String
    let value: String
    let deltaText: String?
    let isPositive: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)

            Text(value)
                .font(.headline.monospacedDigit())
                .lineLimit(1)
                .minimumScaleFactor(0.8)

            if let deltaText {
                Text(deltaText)
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(isPositive ? .green : .orange)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            } else {
                Text(" ")
                    .font(.caption2)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 12))
    }
}
