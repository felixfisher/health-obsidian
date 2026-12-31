//
//  HealthExportView.swift
//  HealthObsidian
//

import SwiftUI
import UniformTypeIdentifiers

struct HealthExportView: View {
    @ObservedObject var healthKit: HealthKitManager
    @ObservedObject var vault: VaultManager
    @ObservedObject var exporter: HealthExportManager
    @ObservedObject var settingsStore: NoteWriteSettingsStore
    @Binding var reportDate: Date

    @State private var isFolderImporterPresented = false
    @State private var isSettingsPresented = false

    private var calendar: Calendar { .autoupdatingCurrent }

    private var isOperationInFlight: Bool {
        exporter.state.isBusy || vault.isBusy || healthKit.state.isBusy
    }

    private var targetPathPreview: String {
        do {
            return try DailyNotePathResolver.resolve(
                settings: settingsStore.settings,
                date: reportDate,
                calendar: calendar
            ).relativePath
        } catch {
            return error.localizedDescription
        }
    }

    private var reportPathDetail: String {
        "将更新该相对路径中的受管健康区块，不会覆盖整篇笔记。活动看前一个自然日，睡眠看前一晚到当天中午。没有身体感受记录时，健康数据仍会正常导出。"
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    header
                    reportDateCard
                    exportStatusCard
                    exportButton
                    healthStatusCard
                    healthActionButton
                    vaultStatusCard
                    vaultActions
                    notes
                }
                .padding(24)
            }
            .navigationTitle("健康导出")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        isSettingsPresented = true
                    } label: {
                        Image(systemName: "gearshape")
                    }
                    .accessibilityLabel("导出设置")
                    .disabled(isOperationInFlight)
                }
            }
            .sheet(isPresented: $isSettingsPresented) {
                NavigationStack {
                    ExportSettingsView(store: settingsStore)
                }
            }
            .fileImporter(
                isPresented: $isFolderImporterPresented,
                allowedContentTypes: [.folder],
                allowsMultipleSelection: false
            ) { result in
                vault.handlePickedFolder(result)
            }
            .onAppear {
                reportDate = HealthDateRange.clampedReportDate(
                    reportDate,
                    now: .now,
                    calendar: calendar
                )
            }
        }
    }

    private var header: some View {
        VStack(spacing: 10) {
            Image(systemName: "heart.text.clipboard")
                .font(.system(size: 44, weight: .medium))
                .foregroundStyle(.red)
                .accessibilityHidden(true)

            Text("更新 Daily Note 里的健康区块")
                .font(.title2.bold())

            Text("读取所选日期前一天的活动、锻炼、步行、睡眠、心率、HRV、VO₂ Max、听力和体重，生成恢复度/负荷/睡眠分析，连同当天身体感受，只更新 App 自己的受管 YAML 和正文区块。日记、待办和其他属性会保留。")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
    }

    private var reportDateCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            DatePicker(
                "日报日期",
                selection: $reportDate,
                in: ...Date.now,
                displayedComponents: .date
            )
            .datePickerStyle(.compact)
            .onChange(of: reportDate) { _, newValue in
                reportDate = HealthDateRange.clampedReportDate(
                    newValue,
                    now: .now,
                    calendar: calendar
                )
            }

            Text(reportPathDetail)
                .font(.subheadline)
                .foregroundStyle(.secondary)

            Text(targetPathPreview)
                .font(.footnote.monospaced())
                .foregroundStyle(.primary)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18))
    }

    private var exportStatusCard: some View {
        statusCard(
            icon: exportStatusIcon,
            color: exportStatusColor,
            title: exportStatusTitle,
            detail: exportStatusDetail
        )
    }

    private var exportButton: some View {
        Button {
            Task {
                await exporter.exportSelectedDate(reportDate)
            }
        } label: {
            HStack {
                if exporter.state.isBusy {
                    ProgressView()
                        .tint(.white)
                }

                Text(exportButtonTitle)
                    .fontWeight(.semibold)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
        }
        .buttonStyle(.borderedProminent)
        .tint(.red)
        .disabled(isOperationInFlight)
    }

    private var healthStatusCard: some View {
        statusCard(
            icon: healthStatusIcon,
            color: healthStatusColor,
            title: healthStatusTitle,
            detail: healthStatusDetail
        )
    }

    private var healthActionButton: some View {
        Button {
            Task {
                await healthKit.connectAndLoadYesterdaySteps()
            }
        } label: {
            HStack {
                if healthKit.state.isBusy {
                    ProgressView()
                }

                Text(healthButtonTitle)
                    .fontWeight(.semibold)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
        }
        .buttonStyle(.bordered)
        .disabled(isOperationInFlight)
    }

    private var vaultStatusCard: some View {
        statusCard(
            icon: vaultStatusIcon,
            color: vaultStatusColor,
            title: vaultStatusTitle,
            detail: vaultStatusDetail
        )
    }

    private var vaultActions: some View {
        VStack(spacing: 12) {
            Button {
                isFolderImporterPresented = true
            } label: {
                Text(vault.folderName == nil ? "选择 Obsidian 文件夹" : "重新选择文件夹")
                    .fontWeight(.semibold)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
            }
            .buttonStyle(.bordered)
            .disabled(isOperationInFlight)

            Button {
                Task {
                    await vault.writeTestMarkdown()
                }
            } label: {
                HStack {
                    if vault.writeState.isBusy {
                        ProgressView()
                            .tint(.white)
                    }

                    Text(vault.writeState.isBusy ? "正在写入…" : "写入测试 Markdown")
                        .fontWeight(.semibold)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
            }
            .buttonStyle(.borderedProminent)
            .tint(.blue)
            .disabled(isOperationInFlight)
        }
    }

    private var notes: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("健康数据只在本机读取，不会上传。", systemImage: "lock.shield")
            Label("导出只会更新受管健康区块，不会覆盖整篇 Daily Note。同一天再次导出是幂等更新。", systemImage: "square.and.pencil")
            Label("身体感受在另一个页面填写，导出时写入同一天的受管区块。没有记录也可以先导出健康数据。", systemImage: "face.smiling")
            Label("测试文件 HealthObsidian-Test.md 仍可用来排查文件夹权限，它会覆盖同名测试文件。", systemImage: "doc.badge.arrow.up")
        }
        .font(.footnote)
        .foregroundStyle(.secondary)
    }

    private func statusCard(
        icon: String,
        color: Color,
        title: String,
        detail: String
    ) -> some View {
        HStack(spacing: 16) {
            Image(systemName: icon)
                .font(.title2)
                .foregroundStyle(color)
                .frame(width: 36, height: 36)

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.headline)

                Text(detail)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 0)
        }
        .padding(18)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18))
    }

    private var exportButtonTitle: String {
        switch exporter.state {
        case .idle, .succeeded, .failed:
            "更新受管健康区块"
        case .requestingAuthorization:
            "正在请求健康权限…"
        case .readingHealth:
            "正在读取健康数据…"
        case .writing:
            "正在写入日报…"
        }
    }

    private var exportStatusTitle: String {
        switch exporter.state {
        case .idle:
            "尚未更新健康区块"
        case .requestingAuthorization:
            "正在请求权限"
        case .readingHealth:
            "正在读取所选日期健康数据"
        case .writing:
            "正在更新 Obsidian 笔记"
        case .succeeded:
            "已更新受管健康区块"
        case .failed:
            "更新失败"
        }
    }

    private var exportStatusDetail: String {
        switch exporter.state {
        case .idle:
            if let folderMessage = vault.folderUnavailabilityMessage {
                folderMessage
            } else {
                "当前日报日期是 \(ChineseDateFormatter.longDate(reportDate))。将更新受管健康区块，而不是覆盖整篇文件。"
            }
        case .requestingAuthorization:
            "请在系统页面允许读取活动、锻炼、睡眠、心率、HRV、VO₂ Max、呼吸、血氧、听力和体重。"
        case .readingHealth:
            "正在从 Apple Health 读取所选日期的健康数据。某一项没有数据时，其他指标仍会导出。"
        case .writing:
            "正在更新已选择文件夹中的受管健康区块。"
        case let .succeeded(relativePath, exportedAt, warnings):
            if warnings.isEmpty {
                "已更新 \(relativePath)。导出时间：\(ChineseDateFormatter.dateTime(exportedAt))"
            } else {
                "已更新 \(relativePath)，但有 \(warnings.count) 项指标读取失败。导出时间：\(ChineseDateFormatter.dateTime(exportedAt))"
            }
        case let .failed(message):
            message
        }
    }

    private var exportStatusIcon: String {
        switch exporter.state {
        case .idle:
            "square.and.arrow.up"
        case .requestingAuthorization, .readingHealth, .writing:
            "arrow.trianglehead.2.clockwise.rotate.90"
        case .succeeded:
            "checkmark.circle"
        case .failed:
            "exclamationmark.triangle"
        }
    }

    private var exportStatusColor: Color {
        switch exporter.state {
        case .succeeded:
            .green
        case .failed:
            .orange
        default:
            .red
        }
    }

    private var healthStatusTitle: String {
        switch healthKit.state {
        case .idle:
            "尚未连接 Apple Health"
        case .requestingAuthorization:
            "正在请求权限"
        case .loading:
            "正在读取昨日步数"
        case let .loaded(steps, _):
            steps.formatted()
        case .noData:
            "未读取到步数"
        case .unavailable:
            "Apple Health 不可用"
        case .failed:
            "读取失败"
        }
    }

    private var healthStatusDetail: String {
        switch healthKit.state {
        case .idle:
            "也可以先单独读取步数，确认权限和数据是否正常。"
        case .requestingAuthorization:
            "请在系统页面中允许读取步数。"
        case .loading:
            "统计范围为昨日 00:00 至今日 00:00。"
        case let .loaded(_, activityDate):
            "\(ChineseDateFormatter.longDate(activityDate)) 的累计步数"
        case let .noData(activityDate):
            "\(ChineseDateFormatter.longDate(activityDate)) 没有数据，或未允许读取权限。"
        case .unavailable:
            "请在支持 Apple Health 的 iPhone 上运行。"
        case let .failed(message):
            message
        }
    }

    private var healthButtonTitle: String {
        switch healthKit.state {
        case .idle, .unavailable:
            "连接 Apple Health"
        case .requestingAuthorization:
            "正在请求权限…"
        case .loading:
            "正在读取…"
        case .loaded, .noData, .failed:
            "重新读取"
        }
    }

    private var healthStatusIcon: String {
        switch healthKit.state {
        case .idle:
            "heart"
        case .requestingAuthorization, .loading:
            "arrow.trianglehead.2.clockwise.rotate.90"
        case .loaded:
            "figure.walk"
        case .noData:
            "questionmark.circle"
        case .unavailable, .failed:
            "exclamationmark.triangle"
        }
    }

    private var healthStatusColor: Color {
        switch healthKit.state {
        case .loaded:
            .green
        case .unavailable, .failed:
            .orange
        default:
            .red
        }
    }

    private var vaultStatusTitle: String {
        if vault.selectionError != nil {
            return "文件夹不可用"
        }

        switch vault.writeState {
        case .writing:
            return "正在写入测试文件"
        case .succeeded:
            return "测试文件写入成功"
        case .failed:
            return "测试文件写入失败"
        case .idle:
            if let folderName = vault.folderName {
                return folderName
            }
            return "尚未选择文件夹"
        }
    }

    private var vaultStatusDetail: String {
        if let selectionError = vault.selectionError {
            return selectionError
        }

        switch vault.writeState {
        case .idle:
            if vault.folderName != nil {
                return "已保存对该文件夹的访问权限。测试文件写在根目录，正式日报按设置中的相对路径更新受管区块。"
            }
            return "请选择 Obsidian Vault 或其 Health 子文件夹。"
        case .writing:
            return "正在把 HealthObsidian-Test.md 写入已选文件夹。"
        case let .succeeded(fileName, writtenAt):
            return "已写入 \(fileName)。生成时间：\(ChineseDateFormatter.dateTime(writtenAt))"
        case let .failed(message):
            return message
        }
    }

    private var vaultStatusIcon: String {
        if vault.selectionError != nil {
            return "exclamationmark.triangle"
        }

        switch vault.writeState {
        case .idle:
            return vault.folderName == nil ? "folder" : "folder.badge.checkmark"
        case .writing:
            return "square.and.arrow.down"
        case .succeeded:
            return "checkmark.circle"
        case .failed:
            return "exclamationmark.triangle"
        }
    }

    private var vaultStatusColor: Color {
        if vault.selectionError != nil {
            return .orange
        }

        switch vault.writeState {
        case .succeeded:
            return .green
        case .failed:
            return .orange
        default:
            return .blue
        }
    }
}
