//
//  ContentView.swift
//  HealthObsidian
//
//  Created by felix on 2026/8/28.
//

import SwiftUI
import UniformTypeIdentifiers

struct ContentView: View {
    @StateObject private var healthKit: HealthKitManager
    @StateObject private var vault: VaultManager
    @StateObject private var exporter: HealthExportManager
    @State private var isFolderImporterPresented = false

    init() {
        let healthKit = HealthKitManager()
        let vault = VaultManager()
        _healthKit = StateObject(wrappedValue: healthKit)
        _vault = StateObject(wrappedValue: vault)
        _exporter = StateObject(
            wrappedValue: HealthExportManager(
                stepProvider: healthKit,
                vault: vault
            )
        )
    }

    private var isOperationInFlight: Bool {
        exporter.state.isBusy || vault.isBusy || healthKit.state.isBusy
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    header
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
            .navigationTitle("Health → Obsidian")
            .fileImporter(
                isPresented: $isFolderImporterPresented,
                allowedContentTypes: [.folder],
                allowsMultipleSelection: false
            ) { result in
                vault.handlePickedFolder(result)
            }
        }
    }

    private var header: some View {
        VStack(spacing: 10) {
            Image(systemName: "heart.text.clipboard")
                .font(.system(size: 44, weight: .medium))
                .foregroundStyle(.red)
                .accessibilityHidden(true)

            Text("把昨日健康数据写成日报")
                .font(.title2.bold())

            Text("读取活动、步行、睡眠、心率、听力和体重，生成当天的 Markdown，并写入已选择的 Obsidian 文件夹。")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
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
                await exporter.exportYesterday()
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
            Label("正式日报文件名是当天日期 yyyy-MM-dd.md。同一天再次导出会覆盖同名文件。", systemImage: "calendar")
            Label("测试文件 HealthObsidian-Test.md 仍可用来排查文件夹权限。", systemImage: "doc.badge.arrow.up")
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
            "导出昨日健康日报"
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
            "尚未导出日报"
        case .requestingAuthorization:
            "正在请求权限"
        case .readingHealth:
            "正在读取昨日健康数据"
        case .writing:
            "正在写入 Obsidian"
        case .succeeded:
            "导出成功"
        case .failed:
            "导出失败"
        }
    }

    private var exportStatusDetail: String {
        switch exporter.state {
        case .idle:
            if let folderMessage = vault.folderUnavailabilityMessage {
                folderMessage
            } else {
                "文件名按今天的日期生成。活动看昨天全天，睡眠看昨晚到今早。"
            }
        case .requestingAuthorization:
            "请在系统页面允许读取活动、睡眠、心率、听力和体重。"
        case .readingHealth:
            "正在从 Apple Health 读取昨日健康数据。某一项没有数据时，其他指标仍会导出。"
        case .writing:
            "正在把健康日报写入已选择的文件夹。"
        case let .succeeded(fileName, exportedAt, warnings):
            if warnings.isEmpty {
                "已写入 \(fileName)。导出时间：\(ChineseDateFormatter.dateTime(exportedAt))"
            } else {
                "已写入 \(fileName)，但有 \(warnings.count) 项指标读取失败。导出时间：\(ChineseDateFormatter.dateTime(exportedAt))"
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
                return "已保存对该文件夹的访问权限。测试文件和正式日报都写到这里。"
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

#Preview {
    ContentView()
}
